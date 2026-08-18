" Built-in ffplay backend. ffplay does not expose portable stdin pause control.

function! vimp#player#ffplay#spec() abort
  let spec = {
        \ 'display_name': 'ffplay',
        \ 'executables': has('win32') ? ['ffplay.exe', 'ffplay'] : ['ffplay'],
        \ 'command': function('vimp#player#ffplay#command'),
        \}
  if has('unix')
    let spec.toggle_pause = function('vimp#player#posix#toggle_pause')
  endif
  return spec
endfunction

function! vimp#player#ffplay#command(executable, file, options) abort
  let command = [
        \ a:executable,
        \ '-nodisp',
        \ '-autoexit',
        \ '-hide_banner',
        \ '-loglevel', 'error',
        \]
  call extend(command, a:options)
  call add(command, a:file)
  return command
endfunction
