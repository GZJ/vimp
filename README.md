# vimp

[![CI](https://github.com/GZJ/vimp/actions/workflows/ci.yml/badge.svg)](https://github.com/GZJ/vimp/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

> A small, keyboard-driven terminal audio browser for Vim with pluggable
> player backends.

vimp lists audio files in a Vim buffer, starts playback as a Vim job, and
keeps navigation and player state in the statusline. It ships with mpv, VLC,
and ffplay adapters, while exposing a registry for third-party players.
When opened with `:Vimp`, temporary statusline and cursor-row styling is
restored on exit, so the surrounding Vim session keeps its UI configuration.

## Features

- Exact Vim-style navigation with no shell-based filename parsing
- Centered Matrix-green browser with a high-contrast active row
- Automatic player discovery, explicit selection, and runtime switching
- Built-in mpv, VLC/cvlc, and ffplay backends
- Public API for registering custom backends
- Pause/resume where the selected backend and platform support it
- Safe handling of spaces and Unicode in paths
- Linux, macOS, and Windows launchers
- Headless Vim regression tests and synthetic test audio

## Requirements

- Vim 8.0 or newer, compiled with `+job` and `+channel`
- At least one supported player, or a custom registered backend

| Backend | Executable candidates | Unix pause | Windows pause |
| --- | --- | --- | --- |
| mpv | `mpv` / `mpv.exe` | Yes, POSIX process control | No |
| VLC | `cvlc`, `vlc` / `vlc.exe` | Yes, POSIX process control | No |
| ffplay | `ffplay` / `ffplay.exe` | Yes, POSIX process control | No |

Playback still works when pause is unavailable. vimp reports the unsupported
operation instead of turning pause into stop.

## Installation

### Terminal command

Install the complete runtime for the current user and expose `vimp` in
`~/.local/bin`, with no root access required:

```bash
curl -fsSL https://raw.githubusercontent.com/GZJ/vimp/main/install.sh | bash
```

Make sure `~/.local/bin` is in `PATH`, then run `vimp ~/Music`. The installer
places the runtime under `${XDG_DATA_HOME:-$HOME/.local/share}/vimp`; customize
the locations with `VIMP_INSTALL_DIR` and `VIMP_BIN_DIR`.

To inspect the installer before running it:

```bash
curl -fsSLO https://raw.githubusercontent.com/GZJ/vimp/main/install.sh
less install.sh
bash install.sh
```

From an existing checkout, `./install.sh` installs the local source without
downloading it again. The launcher is a symlink because vimp requires its
`autoload/`, `plugin/`, and `doc/` runtime files; copying only `bin/vimp` is
not a complete installation.

On Windows PowerShell, install the runtime under `%LOCALAPPDATA%\vimp` and
create `$HOME\bin\vimp.cmd` with:

```powershell
irm https://raw.githubusercontent.com/GZJ/vimp/main/install.ps1 | iex
```

Add `$HOME\bin` to `PATH` if needed. To review the script first:

```powershell
irm https://raw.githubusercontent.com/GZJ/vimp/main/install.ps1 -OutFile install.ps1
Get-Content .\install.ps1
.\install.ps1
```

Use `-InstallDir`, `-BinDir`, and `-Ref` when running the downloaded script to
override its defaults. Running `./install.ps1` from a checkout installs the
local source without downloading it again.

### Vim plugin

The terminal installation above does not add `:Vimp` to an existing Vim
configuration. For that workflow, install vimp as a regular plugin.

With vim-plug:

```vim
Plug 'GZJ/vimp'
```

With Vim packages:

```bash
git clone https://github.com/GZJ/vimp.git \
  ~/.vim/pack/plugins/start/vimp
vim -u NONE -c 'helptags ~/.vim/pack/plugins/start/vimp/doc' -c 'quit'
```

On Windows, clone into `%USERPROFILE%\vimfiles\pack\plugins\start\vimp`.

## Usage

Inside Vim:

```vim
:Vimp
:Vimp *.flac
:Vimp *.mp3 *.ogg
:Vimp **/*.mp3
```

From a terminal:

```bash
./bin/vimp
./bin/vimp ~/Music
./bin/vimp --player ffplay '*.mp3'
VIMP_PLAYER=vlc ./bin/vimp ~/Music
```

Windows PowerShell:

```powershell
.\bin\vimp.ps1 -Path "$HOME\Music" -Player vlc
```

The launchers use `vim --clean` and add this checkout to `runtimepath`. Set
`VIMP_VIM_BINARY` when the Vim executable has a different name or path.

## Keys

| Key | Action |
| --- | --- |
| `Enter` | Play the selected file |
| `Space` | Pause or resume when supported; play when stopped |
| `s` | Stop |
| `j` / `k` | Move the cursor |
| `J` / `K` | Play next / previous, wrapping at the ends |
| `r` | Refresh with the current pattern |
| `?` | Show the key summary |
| `q` | Stop and close vimp |

## Commands

| Command | Purpose |
| --- | --- |
| `:Vimp [patterns]` | Open the browser with optional Vim glob patterns |
| `:VimpPlay` | Play the selected entry |
| `:VimpToggle` | Pause/resume, or play when stopped |
| `:VimpStop` | Stop playback |
| `:VimpNext` / `:VimpPrev` | Play the next / previous entry |
| `:VimpRefresh` | Refresh without losing the active pattern |
| `:VimpPlayers` | Show registered players, availability, and pause support |
| `:VimpPlayer [name]` | Show or select `auto`, `mpv`, `vlc`, or `ffplay` |
| `:VimpVersion` | Show the installed vimp version |

Run `:help vimp` for the full Vim documentation.

## Configuration

Configure vimp before `plugin/vimp.vim` is sourced:

```vim
" Select a backend, or keep 'auto' (the default).
let g:vimp_player = 'mpv'
let g:vimp_player_order = ['mpv', 'vlc', 'ffplay']

" Executable paths are strings; options are Lists to preserve argument bounds.
let g:vimp_player_executables = {
      \ 'mpv': '/opt/media players/mpv',
      \ 'vlc': 'cvlc',
      \}
let g:vimp_player_options = {
      \ 'mpv': ['--volume=70'],
      \ 'vlc': ['--no-repeat'],
      \}

let g:vimp_patterns = ['*.mp3', '*.flac', '*.wav', '*.ogg', '*.opus']
" Stop after this many unique file matches. Set to 0 for no limit.
let g:vimp_max_files = 10000
let g:vimp_verbose = 0
let g:vimp_no_mappings = 1
```

The browser uses `VimpMatrixText`, `VimpCursorLine`, and `VimpStatusLine`
highlight groups. Define any of them in your vimrc before vimp loads to
customize the colors while retaining the centered layout.

For compatibility with the first prototype, `g:vimp_mpv_binary` and
`g:vimp_mpv_flags` are still read. New configurations should use the typed
dictionaries above; List options correctly preserve spaces in arguments.

If global mappings are enabled, the defaults are `<Leader>vm` (open),
`<Leader>vp` (play), `<Leader>vs` (stop), and `<Leader>vt` (toggle). They are
only installed when the corresponding `<Plug>` mapping is not already used.
Existing leader mappings are never overwritten.

## Writing a player backend

A backend declares executable candidates and a command builder. The builder
must return a Vim List so paths never pass through a shell:

```vim
function! MyPlayerCommand(executable, file, options) abort
  return [a:executable, '--audio-only'] + a:options + [a:file]
endfunction

function! MyPlayerToggle(job, paused) abort
  " Send the player's pause/resume command here. Return non-zero on success.
  call ch_sendraw(job_getchannel(a:job), "pause\n")
  return 1
endfunction

call vimp#player#register('myplayer', {
      \ 'display_name': 'My Player',
      \ 'executables': ['myplayer', 'myplayer.exe'],
      \ 'command': function('MyPlayerCommand'),
      \ 'toggle_pause': function('MyPlayerToggle'),
      \})

let g:vimp_player = 'myplayer'
```

`toggle_pause` is optional and receives the Vim Job plus the current paused
state. An optional `cleanup(job)` callback may release backend resources.
Place custom registration after your plugin manager has added vimp to
`runtimepath`, or in an `after/plugin` file.

## Testing

To try the interactive demo with the bundled synthetic tones:

```bash
./test/demo.sh
./test/demo.sh --player ffplay
```

On Windows, run `./bin/vimp.ps1 -Path ./testdata -Player ffplay` from
PowerShell. Press `?` for all demo keys or `q` to stop playback and quit.

Run the non-interactive regression suite locally or in CI:

```bash
./test/run.sh
```

The suite checks player registration, file discovery, filtering, refresh,
empty directories, navigation wrapping, paths with spaces, pause state, job
exit cleanup, line endings, launcher syntax, and the MP3 fixtures. The three
files under `testdata/` are short low-volume synthetic tones, not third-party
music.


## License

vimp is released under the [MIT License](LICENSE).
