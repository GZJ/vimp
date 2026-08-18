" Statusline provider for vimp buffers.

function! s:truncate(text, width) abort
  if a:width <= 3
    return strcharpart(a:text, 0, max([a:width, 0]))
  endif
  if strdisplaywidth(a:text) <= a:width
    return a:text
  endif

  let result = ''
  for index in range(strchars(a:text))
    let candidate = result . strcharpart(a:text, index, 1)
    if strdisplaywidth(candidate . '...') > a:width
      break
    endif
    let result = candidate
  endfor
  return result . '...'
endfunction

function! vimp#status#get() abort
  if !exists('b:vimp_buf') || !b:vimp_buf
    return ''
  endif

  let file = vimp#selected_file()
  if empty(file)
    let file = 'no selection'
  endif

  let icon = vimp#is_paused() ? '⏸' : (vimp#is_playing() ? '▶' : ' ')
  let player = vimp#current_player()
  let prefix = printf(' vimp [%s] %s ', player, icon)
  let width = max([winwidth(0) - strdisplaywidth(prefix) - 1, 1])
  return prefix . s:truncate(file, width) . ' '
endfunction
