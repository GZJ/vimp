" Entry point for the vimp media player plugin.

if exists('g:loaded_vimp')
  finish
endif
let g:loaded_vimp = 1
let g:vimp_version = '0.1.0'

if v:version < 800 || !has('job') || !has('channel')
  echohl ErrorMsg
  echom '[vimp] Vim 8.0+ with +job and +channel is required.'
  echohl None
  finish
endif

call vimp#player#ensure_builtins()
if empty(vimp#player#available())
  echohl WarningMsg
  echom '[vimp] No supported player found. Browsing works, but playback requires mpv, VLC, ffplay, or a custom backend.'
  echohl None
endif

command! -bar -nargs=* Vimp call vimp#open(<f-args>)
command! -bar -nargs=0 VimpPlay call vimp#play()
command! -bar -nargs=0 VimpStop call vimp#stop()
command! -bar -nargs=0 VimpToggle call vimp#toggle()
command! -bar -nargs=0 VimpNext call vimp#next()
command! -bar -nargs=0 VimpPrev call vimp#prev()
command! -bar -nargs=0 VimpRefresh call vimp#refresh()
command! -bar -nargs=0 VimpHelp call vimp#show_help()
command! -bar -nargs=0 VimpPlayers call vimp#show_players()
command! -bar -nargs=? -complete=customlist,vimp#player#complete VimpPlayer call vimp#select_player(<q-args>)
command! -bar -nargs=0 VimpVersion echo 'vimp ' . g:vimp_version

nnoremap <silent> <Plug>(vimp-open) :Vimp<CR>
nnoremap <silent> <Plug>(vimp-play) :VimpPlay<CR>
nnoremap <silent> <Plug>(vimp-stop) :VimpStop<CR>
nnoremap <silent> <Plug>(vimp-toggle) :VimpToggle<CR>

function! s:leader_mapping_is_free(suffix) abort
  let leader = get(g:, 'mapleader', '\\')
  return empty(maparg(leader . a:suffix, 'n'))
endfunction

if !get(g:, 'vimp_no_mappings', 0)
  if s:leader_mapping_is_free('vm') && !hasmapto('<Plug>(vimp-open)', 'n')
    nmap <silent> <Leader>vm <Plug>(vimp-open)
  endif
  if s:leader_mapping_is_free('vp') && !hasmapto('<Plug>(vimp-play)', 'n')
    nmap <silent> <Leader>vp <Plug>(vimp-play)
  endif
  if s:leader_mapping_is_free('vs') && !hasmapto('<Plug>(vimp-stop)', 'n')
    nmap <silent> <Leader>vs <Plug>(vimp-stop)
  endif
  if s:leader_mapping_is_free('vt') && !hasmapto('<Plug>(vimp-toggle)', 'n')
    nmap <silent> <Leader>vt <Plug>(vimp-toggle)
  endif
endif

augroup vimp_lifecycle
  autocmd!
  autocmd ColorScheme * call vimp#refresh_ui_highlights()
  autocmd VimLeavePre * call vimp#stop()
augroup END
