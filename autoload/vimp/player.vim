" Player registry and backend selection for vimp.

let s:players = {}
let s:builtins_loaded = 0

function! vimp#player#register(name, spec) abort
  if type(a:name) != type('') || a:name !~# '^[a-z][a-z0-9_-]*$'
    throw '[vimp] Player names must match ^[a-z][a-z0-9_-]*$'
  endif
  if type(a:spec) != type({})
    throw '[vimp] Player specification for ' . a:name . ' must be a Dictionary'
  endif
  if !has_key(a:spec, 'executables') || type(a:spec.executables) != type([]) || empty(a:spec.executables)
    throw '[vimp] Player ' . a:name . ' must define a non-empty executables List'
  endif
  if !has_key(a:spec, 'command') || type(a:spec.command) != type(function('tr'))
    throw '[vimp] Player ' . a:name . ' must define a command Funcref'
  endif
  if has_key(a:spec, 'toggle_pause') && type(a:spec.toggle_pause) != type(function('tr'))
    throw '[vimp] Player ' . a:name . ' toggle_pause must be a Funcref'
  endif
  if has_key(a:spec, 'cleanup') && type(a:spec.cleanup) != type(function('tr'))
    throw '[vimp] Player ' . a:name . ' cleanup must be a Funcref'
  endif

  let spec = copy(a:spec)
  let spec.name = a:name
  let spec.display_name = get(spec, 'display_name', a:name)
  let s:players[a:name] = spec
  return 1
endfunction

function! vimp#player#ensure_builtins() abort
  if s:builtins_loaded
    return
  endif
  let s:builtins_loaded = 1

  if !has_key(s:players, 'mpv')
    call vimp#player#register('mpv', vimp#player#mpv#spec())
  endif
  if !has_key(s:players, 'vlc')
    call vimp#player#register('vlc', vimp#player#vlc#spec())
  endif
  if !has_key(s:players, 'ffplay')
    call vimp#player#register('ffplay', vimp#player#ffplay#spec())
  endif
endfunction

function! vimp#player#names() abort
  call vimp#player#ensure_builtins()
  return sort(keys(s:players))
endfunction

function! s:configured_executable(name) abort
  let configured = get(g:, 'vimp_player_executables', {})
  if type(configured) == type({}) && has_key(configured, a:name)
    return configured[a:name]
  endif

  " Backwards compatibility with the original single-player configuration.
  if a:name ==# 'mpv' && exists('g:vimp_mpv_binary')
    return g:vimp_mpv_binary
  endif
  return ''
endfunction

function! vimp#player#executable(name) abort
  call vimp#player#ensure_builtins()
  if !has_key(s:players, a:name)
    return ''
  endif

  let configured = s:configured_executable(a:name)
  if type(configured) == type('') && !empty(configured)
    return executable(configured) ? configured : ''
  endif

  for candidate in s:players[a:name].executables
    if type(candidate) == type('') && executable(candidate)
      return candidate
    endif
  endfor
  return ''
endfunction

function! vimp#player#is_available(name) abort
  return !empty(vimp#player#executable(a:name))
endfunction

function! vimp#player#available() abort
  let available = []
  for name in vimp#player#names()
    if vimp#player#is_available(name)
      call add(available, name)
    endif
  endfor
  return available
endfunction

function! s:default_choice() abort
  if exists('g:vimp_player')
    return g:vimp_player
  endif
  if exists('$VIMP_PLAYER') && !empty($VIMP_PLAYER)
    return $VIMP_PLAYER
  endif
  return 'auto'
endfunction

function! vimp#player#resolve(...) abort
  call vimp#player#ensure_builtins()
  let requested = a:0 && !empty(a:1) ? a:1 : s:default_choice()

  if requested ==# 'auto'
    let order = get(g:, 'vimp_player_order', ['mpv', 'vlc', 'ffplay'])
    if type(order) != type([])
      throw '[vimp] g:vimp_player_order must be a List'
    endif

    let candidates = copy(order)
    for name in vimp#player#names()
      if index(candidates, name) < 0
        call add(candidates, name)
      endif
    endfor
    for name in candidates
      if has_key(s:players, name) && vimp#player#is_available(name)
        return name
      endif
    endfor
    throw '[vimp] No supported player found. Install mpv, VLC, or ffplay, or register a custom player.'
  endif

  if !has_key(s:players, requested)
    throw '[vimp] Unknown player: ' . requested
  endif
  if !vimp#player#is_available(requested)
    throw '[vimp] Player is not executable: ' . requested
  endif
  return requested
endfunction

function! s:options(name) abort
  let configured = get(g:, 'vimp_player_options', {})
  if type(configured) != type({})
    throw '[vimp] g:vimp_player_options must be a Dictionary'
  endif
  let options = get(configured, a:name, [])
  if type(options) != type([])
    throw '[vimp] Options for player ' . a:name . ' must be a List'
  endif
  let result = copy(options)

  " Accept the original mpv setting while encouraging the safer List form.
  if a:name ==# 'mpv' && exists('g:vimp_mpv_flags')
    if type(g:vimp_mpv_flags) == type([])
      call extend(result, g:vimp_mpv_flags)
    elseif type(g:vimp_mpv_flags) == type('')
      call extend(result, split(g:vimp_mpv_flags))
    endif
  endif
  return result
endfunction

function! vimp#player#command(name, file) abort
  let executable = vimp#player#executable(a:name)
  if empty(executable)
    throw '[vimp] Player is not executable: ' . a:name
  endif
  let command = call(s:players[a:name].command, [executable, a:file, s:options(a:name)])
  if type(command) != type([]) || empty(command)
    throw '[vimp] Player ' . a:name . ' returned an invalid command'
  endif
  return command
endfunction

function! vimp#player#supports_pause(name) abort
  call vimp#player#ensure_builtins()
  return has_key(s:players, a:name) && has_key(s:players[a:name], 'toggle_pause')
endfunction

function! vimp#player#toggle_pause(name, job, paused) abort
  if !vimp#player#supports_pause(a:name)
    return 0
  endif
  return call(s:players[a:name].toggle_pause, [a:job, a:paused]) ? 1 : 0
endfunction

function! vimp#player#cleanup(name, job) abort
  call vimp#player#ensure_builtins()
  if has_key(s:players, a:name) && has_key(s:players[a:name], 'cleanup')
    call call(s:players[a:name].cleanup, [a:job])
  endif
endfunction

function! vimp#player#info() abort
  let result = []
  for name in vimp#player#names()
    call add(result, {
          \ 'name': name,
          \ 'display_name': s:players[name].display_name,
          \ 'available': vimp#player#is_available(name),
          \ 'executable': vimp#player#executable(name),
          \ 'pause': vimp#player#supports_pause(name),
          \})
  endfor
  return result
endfunction

function! vimp#player#complete(lead, command_line, cursor_position) abort
  let choices = ['auto'] + vimp#player#names()
  return filter(choices, 'stridx(v:val, a:lead) == 0')
endfunction
