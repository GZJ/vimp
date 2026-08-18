" Built-in mpv backend.

function! vimp#player#mpv#spec() abort
  let spec = {
        \ 'display_name': 'mpv',
        \ 'executables': has('win32') ? ['mpv.exe', 'mpv'] : ['mpv'],
        \ 'command': function('vimp#player#mpv#command'),
        \}
  if has('unix')
    let spec.toggle_pause = function('vimp#player#posix#toggle_pause')
  endif
  return spec
endfunction

function! vimp#player#mpv#command(executable, file, options) abort
  let command = [
        \ a:executable,
        \ '--no-config',
        \ '--no-video',
        \ '--no-audio-display',
        \ '--force-window=no',
        \ '--really-quiet',
        \]
  call extend(command, a:options)
  call add(command, a:file)
  return command
endfunction
