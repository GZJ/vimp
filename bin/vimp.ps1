# Launch vimp with an isolated Vim configuration on Windows.

[CmdletBinding()]
param(
    [Parameter(Position = 0)]
    [string]$Path = ".",

    [string]$Player = $(if ($env:VIMP_PLAYER) { $env:VIMP_PLAYER } else { "auto" }),

    [string]$VimBinary = $(if ($env:VIMP_VIM_BINARY) { $env:VIMP_VIM_BINARY } else { "vim" })
)

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$pluginDir = (Resolve-Path -LiteralPath (Join-Path $scriptDir "..")).Path

if (-not (Get-Command -Name $VimBinary -ErrorAction SilentlyContinue)) {
    Write-Error "Vim executable not found: $VimBinary"
    exit 127
}

$previousPluginDir = $env:VIMP_PLUGIN_DIR
$previousStartDir = $env:VIMP_START_DIR
$previousPatterns = $env:VIMP_START_PATTERNS
$previousPlayer = $env:VIMP_PLAYER

try {
    $env:VIMP_PLUGIN_DIR = $pluginDir
    $env:VIMP_PLAYER = $Player

    $vimArgs = @(
        "--clean",
        "--cmd", 'execute "set runtimepath^=" . fnameescape($VIMP_PLUGIN_DIR)',
        "-c", "runtime plugin/vimp.vim"
    )

    if (Test-Path -LiteralPath $Path -PathType Container) {
        $env:VIMP_START_DIR = (Resolve-Path -LiteralPath $Path).Path
        $vimArgs += "-c", 'execute "cd " . fnameescape($VIMP_START_DIR)'
        $vimArgs += "-c", "Vimp"
    }
    else {
        $env:VIMP_START_PATTERNS = $Path
        $vimArgs += "-c", 'call vimp#open([$VIMP_START_PATTERNS])'
    }

    & $VimBinary @vimArgs
    $exitCode = $LASTEXITCODE
}
finally {
    $env:VIMP_PLUGIN_DIR = $previousPluginDir
    $env:VIMP_START_DIR = $previousStartDir
    $env:VIMP_START_PATTERNS = $previousPatterns
    $env:VIMP_PLAYER = $previousPlayer
}

exit $exitCode
