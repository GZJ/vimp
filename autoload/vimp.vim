" Core functions for the vimp terminal media player.

let s:defaults = {
      \ 'patterns': ['*.mp3', '*.flac', '*.wav', '*.ogg', '*.m4a', '*.wma', '*.aac', '*.opus'],
      \ 'verbose': 0,
      \}

let s:state = {
      \ 'job': v:null,
      \ 'pid': 0,
      \ 'current_file': '',
      \ 'playing': 0,
      \ 'paused': 0,
      \ 'buffer': -1,
      \ 'player': '',
      \ 'player_choice': '',
      \ 'last_error': '',
      \}

let s:cursorline_restore = ''
let s:cursorline_styled = 0
let s:laststatus_restore = -1
let s:ui_buffer = -1

function! s:config(key) abort
  return get(g:, 'vimp_' . a:key, s:defaults[a:key])
endfunction

function! s:log(message) abort
  if s:config('verbose')
    echom '[vimp] ' . a:message
  endif
endfunction

function! s:error(message) abort
  echohl ErrorMsg
  echom '[vimp] ' . a:message
  echohl None
endfunction

function! s:warn(message) abort
  echohl WarningMsg
  echom '[vimp] ' . a:message
  echohl None
endfunction

function! s:is_vimp_buffer() abort
  return exists('b:vimp_buf') && b:vimp_buf
endfunction

function! s:reset_playback() abort
  if !empty(s:state.player)
    try
      call vimp#player#cleanup(s:state.player, s:state.job)
    catch
      call s:log('Player cleanup failed: ' . v:exception)
    endtry
  endif
  let s:state.job = v:null
  let s:state.pid = 0
  let s:state.current_file = ''
  let s:state.playing = 0
  let s:state.paused = 0
  let s:state.player = ''
  let s:state.last_error = ''
  silent! redrawstatus!
endfunction

function! s:requested_player() abort
  if !empty(s:state.player_choice)
    return s:state.player_choice
  endif
  if exists('g:vimp_player')
    return g:vimp_player
  endif
  if exists('$VIMP_PLAYER') && !empty($VIMP_PLAYER)
    return $VIMP_PLAYER
  endif
  return 'auto'
endfunction

function! s:patterns(request) abort
  if type(a:request) == type([])
    let requested = copy(a:request)
  elseif type(a:request) == type('')
    let requested = empty(a:request) ? [] : [a:request]
  else
    throw '[vimp] Patterns must be a List of strings'
  endif

  if empty(requested)
    let patterns = s:config('patterns')
    if type(patterns) != type([])
      throw '[vimp] g:vimp_patterns must be a List'
    endif
    return copy(patterns)
  endif
  return requested
endfunction

function! vimp#selected_file() abort
  if !s:is_vimp_buffer()
    return ''
  endif
  let files = get(b:, 'vimp_files', [])
  let index = line('.') - 1
  if index < 0 || index >= len(files)
    return ''
  endif
  return files[index]
endfunction

function! s:center_text(text) abort
  let available = max([winwidth(0) - 1, 1])
  let padding = max([(available - strdisplaywidth(a:text)) / 2, 0])
  return repeat(' ', padding) . a:text
endfunction

function! s:matrix_lines(files) abort
  if empty(a:files)
    return [s:center_text('[vimp] No media files found. Press r to refresh, ? for help, q to quit.')]
  endif
  return map(copy(a:files), 's:center_text(v:val)')
endfunction

function! s:highlight_definition(name) abort
  let definition = execute('silent highlight ' . a:name)
  let definition = substitute(definition, '\n\s*Last set from\_.\+$', '', '')
  let definition = substitute(definition, '^\_s\+\|\_s\+$', '', 'g')
  return substitute(definition, '\n\s*', ' ', 'g')
endfunction

function! s:highlight_command(definition, target) abort
  if a:definition =~# '\<links to\>'
    let link = matchstr(a:definition, 'links to\s\+\zs\S\+')
    return 'highlight! link ' . a:target . ' ' . link
  endif
  if a:definition =~# '\<cleared\>\s*$'
    return 'highlight clear ' . a:target
  endif
  let attributes = substitute(a:definition, '^\S\+\s\+xxx\s*', '', '')
  return empty(attributes) ? 'highlight clear ' . a:target : 'highlight ' . a:target . ' ' . attributes
endfunction

function! s:ensure_matrix_highlights() abort
  if s:highlight_definition('VimpMatrixText') =~# '\<cleared\>\s*$'
    highlight VimpMatrixText ctermfg=10 guifg=#00ff00
  endif
  if s:highlight_definition('VimpCursorLine') =~# '\<cleared\>\s*$'
    highlight VimpCursorLine cterm=bold ctermfg=0 ctermbg=10 gui=bold guifg=#000000 guibg=#00ff00
  endif
  if s:highlight_definition('VimpStatusLine') =~# '\<cleared\>\s*$'
    highlight VimpStatusLine cterm=bold ctermfg=0 ctermbg=10 gui=bold guifg=#000000 guibg=#00ff00
  endif
endfunction

function! vimp#activate_ui() abort
  if !s:is_vimp_buffer() || s:cursorline_styled
    return
  endif
  call s:ensure_matrix_highlights()
  let s:ui_buffer = bufnr('%')
  let s:laststatus_restore = &laststatus
  let s:cursorline_restore = s:highlight_command(s:highlight_definition('CursorLine'), 'CursorLine')
  let &laststatus = 2
  execute s:highlight_command(s:highlight_definition('VimpCursorLine'), 'CursorLine')
  let s:cursorline_styled = 1
endfunction

function! vimp#deactivate_ui(...) abort
  if !s:cursorline_styled || (a:0 && a:1 != s:ui_buffer)
    return
  endif
  try
    execute s:cursorline_restore
  finally
    if s:laststatus_restore >= 0
      let &laststatus = s:laststatus_restore
    endif
    let s:cursorline_restore = ''
    let s:cursorline_styled = 0
    let s:laststatus_restore = -1
    let s:ui_buffer = -1
  endtry
endfunction

function! vimp#refresh_ui_highlights() abort
  if !s:cursorline_styled || bufnr('%') != s:ui_buffer
    return
  endif
  let s:cursorline_restore = s:highlight_command(s:highlight_definition('CursorLine'), 'CursorLine')
  call s:ensure_matrix_highlights()
  execute s:highlight_command(s:highlight_definition('VimpCursorLine'), 'CursorLine')
endfunction

function! vimp#setup_buffer() abort
  setlocal buftype=nofile
  setlocal bufhidden=wipe
  setlocal nobuflisted
  setlocal noswapfile
  setlocal nowrap
  setlocal nonumber
  setlocal norelativenumber
  setlocal cursorline
  if exists('+cursorlineopt')
    setlocal cursorlineopt=line
  endif
  setlocal nocursorcolumn
  setlocal foldcolumn=0
  if exists('+signcolumn')
    setlocal signcolumn=no
  endif
  setlocal nomodifiable
  setlocal nomodified
  setlocal filetype=vimp

  highlight default VimpMatrixText ctermfg=10 guifg=#00ff00
  highlight default VimpCursorLine cterm=bold ctermfg=0 ctermbg=10 gui=bold guifg=#000000 guibg=#00ff00
  highlight default VimpStatusLine cterm=bold ctermfg=0 ctermbg=10 gui=bold guifg=#000000 guibg=#00ff00
  syntax clear
  syntax match VimpMatrixText /.\+/

  let b:vimp_buf = 1
  let s:state.buffer = bufnr('%')

  nnoremap <silent> <buffer> <CR>    :call vimp#play()<CR>
  nnoremap <silent> <buffer> q       :call vimp#quit()<CR>
  nnoremap <silent> <buffer> <Space> :call vimp#toggle()<CR>
  nnoremap <silent> <buffer> s       :call vimp#stop()<CR>
  nnoremap <silent> <buffer> J       :call vimp#next()<CR>
  nnoremap <silent> <buffer> K       :call vimp#prev()<CR>
  nnoremap <silent> <buffer> r       :call vimp#refresh()<CR>
  nnoremap <silent> <buffer> ?       :call vimp#show_help()<CR>

  let &l:statusline = '%#VimpStatusLine#%{vimp#status#get()}'
  call vimp#activate_ui()

  augroup vimp_buffer
    autocmd! * <buffer>
    autocmd BufEnter <buffer> call vimp#activate_ui()
    autocmd BufLeave <buffer> call vimp#deactivate_ui(str2nr(expand('<abuf>')))
    autocmd BufWipeout <buffer> call vimp#on_buffer_wipeout(str2nr(expand('<abuf>')))
  augroup END
endfunction

function! vimp#list(...) abort
  let request = a:0 ? a:1 : []

  try
    let patterns = s:patterns(request)
  catch
    call s:error(substitute(v:exception, '^\[vimp\] ', '', ''))
    let patterns = []
  endtry
  let b:vimp_patterns = copy(patterns)
  let b:vimp_pattern = join(patterns, ' ')

  let files = []
  let seen = {}
  let max_files = get(g:, 'vimp_max_files', 10000)
  for pattern in patterns
    if type(pattern) != type('') || empty(pattern)
      continue
    endif
    for file in glob(pattern, 0, 1)
      if !has_key(seen, file) && filereadable(fnamemodify(file, ':p'))
        let seen[file] = 1
        call add(files, file)
        if max_files > 0 && len(files) >= max_files
          break
        endif
      endif
    endfor
    if max_files > 0 && len(files) >= max_files
      echom '[vimp] Reached g:vimp_max_files (' . max_files . '); refine the pattern or increase the limit'
      break
    endif
  endfor
  call sort(files)
  let b:vimp_files = copy(files)

  setlocal modifiable
  silent %delete _
  call setline(1, s:matrix_lines(files))
  call vimp#setup_buffer()
  call s:log('Listed ' . len(files) . ' file(s)')
  return files
endfunction

function! vimp#refresh() abort
  if !s:is_vimp_buffer()
    call s:error('VimpRefresh must be used in a vimp buffer')
    return
  endif
  let patterns = get(b:, 'vimp_patterns', [])
  call vimp#list(patterns)
endfunction

function! vimp#play() abort
  let file = vimp#selected_file()
  if empty(file)
    if !s:is_vimp_buffer()
      call s:error('Open a vimp buffer before starting playback')
    endif
    return
  endif

  let fullpath = fnamemodify(file, ':p')
  if !filereadable(fullpath)
    call s:error('File is not readable: ' . file)
    return
  endif

  call vimp#stop()

  try
    let player = vimp#player#resolve(s:requested_player())
    let command = vimp#player#command(player, fullpath)
  catch
    call s:error(substitute(v:exception, '^\[vimp\] ', '', ''))
    return
  endtry

  call s:log('Starting ' . player . ': ' . string(command))
  let options = {
        \ 'cwd': getcwd(),
        \ 'in_io': 'pipe',
        \ 'in_mode': 'raw',
        \ 'out_cb': function('s:on_stdout'),
        \ 'out_mode': 'nl',
        \ 'err_cb': function('s:on_stderr'),
        \ 'err_mode': 'nl',
        \ 'exit_cb': function('s:on_exit'),
        \ 'stoponexit': 'term',
        \}
  let job = job_start(command, options)

  if job_status(job) ==# 'fail'
    call s:error('Failed to start player: ' . player)
    return
  endif

  let info = job_info(job)
  let s:state.job = job
  let s:state.pid = get(info, 'process', 0)
  let s:state.current_file = file
  let s:state.playing = 1
  let s:state.paused = 0
  let s:state.player = player
  let s:state.last_error = ''
  silent! redrawstatus!
  call s:log('Playing ' . file . ' with ' . player . ' (PID ' . s:state.pid . ')')
endfunction

function! vimp#stop() abort
  let job = s:state.job
  call s:reset_playback()

  if job isnot v:null && job_status(job) ==# 'run'
    call job_stop(job, 'kill')
    call s:log('Stopped active player job')
  endif
endfunction

function! vimp#toggle() abort
  if !s:state.playing || s:state.job is v:null || job_status(s:state.job) !=# 'run'
    if s:state.playing
      call s:reset_playback()
    endif
    call vimp#play()
    return
  endif

  if !vimp#player#supports_pause(s:state.player)
    call s:warn(s:state.player . ' does not support pause control; use s to stop playback')
    return
  endif

  try
    if !vimp#player#toggle_pause(s:state.player, s:state.job, s:state.paused)
      call s:warn('Unable to toggle pause for ' . s:state.player)
      return
    endif
  catch
    call s:warn('Unable to toggle pause for ' . s:state.player . ': ' . v:exception)
    return
  endtry

  let s:state.paused = !s:state.paused
  silent! redrawstatus!
endfunction

function! vimp#next() abort
  if !s:is_vimp_buffer()
    call s:error('VimpNext must be used in a vimp buffer')
    return
  endif
  if line('.') >= line('$')
    normal! gg
  else
    normal! j
  endif
  call vimp#play()
endfunction

function! vimp#prev() abort
  if !s:is_vimp_buffer()
    call s:error('VimpPrev must be used in a vimp buffer')
    return
  endif
  if line('.') <= 1
    normal! G
  else
    normal! k
  endif
  call vimp#play()
endfunction

function! vimp#quit() abort
  call vimp#stop()
  if s:is_vimp_buffer()
    bdelete!
  else
    quit
  endif
endfunction

function! vimp#on_buffer_wipeout(buffer) abort
  call vimp#deactivate_ui(a:buffer)
  if a:buffer == s:state.buffer
    call vimp#stop()
    let s:state.buffer = -1
  endif
endfunction

function! vimp#is_playing() abort
  return s:state.playing
endfunction

function! vimp#is_paused() abort
  return s:state.paused
endfunction

function! vimp#current_file() abort
  return s:state.current_file
endfunction

function! vimp#current_player() abort
  if !empty(s:state.player)
    return s:state.player
  endif
  try
    return vimp#player#resolve(s:requested_player())
  catch
    return s:requested_player()
  endtry
endfunction

function! vimp#pid() abort
  return s:state.pid
endfunction

function! vimp#select_player(...) abort
  let requested = a:0 ? a:1 : ''
  if empty(requested)
    try
      let resolved = vimp#player#resolve(s:requested_player())
      echo '[vimp] Player: ' . s:requested_player() . ' (resolved to ' . resolved . ')'
    catch
      call s:error(substitute(v:exception, '^\[vimp\] ', '', ''))
    endtry
    return
  endif

  try
    let resolved = vimp#player#resolve(requested)
  catch
    call s:error(substitute(v:exception, '^\[vimp\] ', '', ''))
    return
  endtry

  call vimp#stop()
  let s:state.player_choice = requested
  echo '[vimp] Player selected: ' . requested . (requested ==# resolved ? '' : ' (' . resolved . ')')
endfunction

function! vimp#show_players() abort
  let requested = s:requested_player()
  try
    let resolved = vimp#player#resolve(requested)
  catch
    let resolved = ''
  endtry
  let resolution = requested ==# resolved || empty(resolved) ? '' : ', resolved: ' . resolved
  echo '[vimp] Registered players (selected: ' . requested . resolution . '):'
  for info in vimp#player#info()
    let marker = info.name ==# resolved ? '*' : ' '
    let status = info.available ? info.executable : 'not found'
    let pause = info.pause ? 'pause: yes' : 'pause: no'
    echo printf('  %s %-8s %-12s %s', marker, info.name, status, pause)
  endfor
endfunction

function! vimp#show_help() abort
  echo '[vimp] <CR>=play  <Space>=pause  s=stop  j/k=move  J/K=play next/previous  r=refresh  ?=help  q=quit'
endfunction

function! s:on_stdout(channel, message) abort
  if !empty(a:message)
    call s:log('[' . (empty(s:state.player) ? 'player' : s:state.player) . '] ' . a:message)
  endif
endfunction

function! s:on_stderr(channel, message) abort
  if !empty(a:message)
    let s:state.last_error = a:message
    call s:log('[' . (empty(s:state.player) ? 'player' : s:state.player) . '] ' . a:message)
  endif
endfunction

function! s:on_exit(job, exit_code) abort
  if s:state.job is a:job
    let player = s:state.player
    let last_error = s:state.last_error
    call s:log('Player exited with code ' . a:exit_code)
    call s:reset_playback()
    if a:exit_code != 0
      let detail = empty(last_error) ? '' : ': ' . last_error
      call s:warn(player . ' exited with code ' . a:exit_code . detail)
    endif
  endif
endfunction

function! vimp#open(...) abort
  let patterns = a:0 == 1 && type(a:1) == type([]) ? copy(a:1) : copy(a:000)
  silent keepalt hide enew
  call vimp#list(patterns)
endfunction
