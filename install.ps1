# Install the complete vimp runtime and expose a vimp command on Windows.

[CmdletBinding()]
param(
    [string]$InstallDir = $(
        if ($env:VIMP_INSTALL_DIR) { $env:VIMP_INSTALL_DIR }
        elseif ($env:LOCALAPPDATA) { Join-Path $env:LOCALAPPDATA "vimp" }
        else { Join-Path $HOME "AppData\Local\vimp" }
    ),

    [string]$BinDir = $(if ($env:VIMP_BIN_DIR) { $env:VIMP_BIN_DIR } else { Join-Path $HOME "bin" }),

    [string]$Ref = $(if ($env:VIMP_REF) { $env:VIMP_REF } else { "main" }),

    [switch]$Help
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

function Show-Usage {
    @"
Usage: install.ps1 [-InstallDir DIR] [-BinDir DIR] [-Ref REF]

Options:
  -InstallDir DIR  Runtime destination (default: `%LOCALAPPDATA`%\vimp)
  -BinDir DIR      Command destination (default: `$HOME\bin)
  -Ref REF         GitHub branch or tag to download (default: main)
  -Help            Show this help

VIMP_INSTALL_DIR, VIMP_BIN_DIR, and VIMP_REF provide the same settings.
"@
}

if ($Help) {
    Show-Usage
    exit 0
}
if ([string]::IsNullOrWhiteSpace($HOME)) {
    throw "vimp installer: HOME is not set"
}
if (-not [System.IO.Path]::IsPathRooted($InstallDir)) {
    throw "vimp installer: -InstallDir must be an absolute path"
}
if (-not [System.IO.Path]::IsPathRooted($BinDir)) {
    throw "vimp installer: -BinDir must be an absolute path"
}
if ([string]::IsNullOrWhiteSpace($Ref) -or $Ref.StartsWith("/") -or
        $Ref.Contains("..") -or $Ref -notmatch '^[A-Za-z0-9._/-]+$') {
    throw "vimp installer: invalid -Ref value"
}

$launcher = Join-Path $BinDir "vimp.cmd"
if (Test-Path -LiteralPath $launcher) {
    $firstLine = Get-Content -LiteralPath $launcher -TotalCount 1
    if ($firstLine -ne ":: Installed by vimp") {
        throw "vimp installer: refusing to replace existing file: $launcher"
    }
}

$sourceDir = $null
if ($PSScriptRoot -and
        (Test-Path -LiteralPath (Join-Path $PSScriptRoot "plugin\vimp.vim") -PathType Leaf) -and
        (Test-Path -LiteralPath (Join-Path $PSScriptRoot "bin\vimp.ps1") -PathType Leaf)) {
    $sourceDir = $PSScriptRoot
}

$tempDir = Join-Path ([System.IO.Path]::GetTempPath()) ("vimp-install-" + [guid]::NewGuid().ToString("N"))
$staging = Join-Path $tempDir "runtime"
$backup = Join-Path $tempDir "previous"
New-Item -ItemType Directory -Path $staging -Force | Out-Null

try {
    if ($sourceDir) {
        Get-ChildItem -LiteralPath $sourceDir -Force |
            Where-Object { $_.Name -ne ".git" } |
            Copy-Item -Destination $staging -Recurse -Force
    }
    else {
        $archive = Join-Path $tempDir "vimp.zip"
        $expanded = Join-Path $tempDir "expanded"
        $kind = if ($Ref.StartsWith("v")) { "tags" } else { "heads" }
        $url = "https://github.com/GZJ/vimp/archive/refs/$kind/$Ref.zip"
        Invoke-WebRequest -UseBasicParsing -Uri $url -OutFile $archive
        Expand-Archive -LiteralPath $archive -DestinationPath $expanded -Force
        $archiveRoot = Get-ChildItem -LiteralPath $expanded -Directory | Select-Object -First 1
        if (-not $archiveRoot) {
            throw "vimp installer: downloaded archive is empty"
        }
        Get-ChildItem -LiteralPath $archiveRoot.FullName -Force |
            Copy-Item -Destination $staging -Recurse -Force
    }

    if (-not (Test-Path -LiteralPath (Join-Path $staging "bin\vimp.ps1") -PathType Leaf) -or
            -not (Test-Path -LiteralPath (Join-Path $staging "plugin\vimp.vim") -PathType Leaf)) {
        throw "vimp installer: downloaded runtime is incomplete"
    }

    New-Item -ItemType Directory -Path (Split-Path -Parent $InstallDir), $BinDir -Force | Out-Null
    if (Test-Path -LiteralPath $InstallDir) {
        Move-Item -LiteralPath $InstallDir -Destination $backup
    }

    try {
        Move-Item -LiteralPath $staging -Destination $InstallDir
        $runtimeLauncher = Join-Path $InstallDir "bin\vimp.ps1"
        @(
            ":: Installed by vimp",
            "@echo off",
            "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$runtimeLauncher`" %*",
            "exit /b %ERRORLEVEL%"
        ) | Set-Content -LiteralPath $launcher -Encoding Ascii
    }
    catch {
        if (Test-Path -LiteralPath $InstallDir) {
            Move-Item -LiteralPath $InstallDir -Destination (Join-Path $tempDir "failed")
        }
        if (Test-Path -LiteralPath $backup) {
            Move-Item -LiteralPath $backup -Destination $InstallDir
        }
        throw
    }

    Write-Host "Installed vimp runtime: $InstallDir"
    Write-Host "Installed vimp command: $launcher"
    $pathEntries = $env:PATH -split [System.IO.Path]::PathSeparator
    if ($BinDir -notin $pathEntries) {
        Write-Host "Add $BinDir to PATH before running vimp."
    }
}
finally {
    if (Test-Path -LiteralPath $tempDir) {
        Remove-Item -LiteralPath $tempDir -Recurse -Force
    }
}
