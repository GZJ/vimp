" Built-in VLC backend.

function! vimp#player#vlc#spec() abort
  let spec = {
        \ 'display_name': 'VLC',
        \ 'executables': has('win32') ? ['vlc.exe', 'cvlc.exe'] : ['cvlc', 'vlc'],
        \ 'command': function('vimp#player#vlc#command'),
        \}
  if has('unix')
    let spec.toggle_pause = function('vimp#player#posix#toggle_pause')
  endif
  return spec
endfunction

function! vimp#player#vlc#command(executable, file, options) abort
  let command = [
        \ a:executable,
        \ '--intf', 'dummy',
        \ '--no-video',
        \ '--no-one-instance',
        \ '--play-and-exit',
        \ '--quiet',
        \]
  call extend(command, a:options)
  call add(command, a:file)
  return command
endfunction
