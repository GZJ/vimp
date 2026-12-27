let s:root = fnamemodify(expand('<sfile>'), ':p:h:h')
execute 'set runtimepath^=' . fnameescape(s:root)
let g:vimp_no_mappings = 1
runtime plugin/vimp.vim

function! VimpTestCommand(executable, file, options) abort
  let g:vimp_test_file = a:file
  let g:vimp_test_options = copy(a:options)
  return [a:executable]
endfunction

function! VimpTestSlowCommand(executable, file, options) abort
  return [a:executable, '-c', 'sleep 5']
endfunction

function! VimpTestExitCommand(executable, file, options) abort
  return [a:executable, '-c', 'sleep 0.1']
endfunction

function! VimpTestToggle(job, paused) abort
  let g:vimp_test_toggle_count += 1
  return job_status(a:job) ==# 'run'
endfunction

call assert_equal(2, exists(':Vimp'))
call assert_equal(2, exists(':VimpPlayer'))
call assert_true(index(vimp#player#names(), 'mpv') >= 0)
call assert_true(index(vimp#player#names(), 'vlc') >= 0)
call assert_true(index(vimp#player#names(), 'ffplay') >= 0)
let s:media_path = '/tmp/media file.mp3'
let s:mpv_command = vimp#player#mpv#command('mpv', s:media_path, ['--volume=20'])
call assert_equal('mpv', s:mpv_command[0])
call assert_equal('--volume=20', s:mpv_command[-2])
call assert_equal(s:media_path, s:mpv_command[-1])
let s:vlc_command = vimp#player#vlc#command('vlc', s:media_path, [])
call assert_true(index(s:vlc_command, '--no-one-instance') >= 0)
call assert_equal(s:media_path, s:vlc_command[-1])
let s:ffplay_command = vimp#player#ffplay#command('ffplay', s:media_path, [])
call assert_true(index(s:ffplay_command, '-nodisp') >= 0)
call assert_true(index(s:ffplay_command, '-autoexit') >= 0)
call assert_equal(s:media_path, s:ffplay_command[-1])

call vimp#player#register('test', {
      \ 'display_name': 'Test player',
      \ 'executables': ['/bin/true'],
      \ 'command': function('VimpTestCommand'),
      \})
call vimp#player#register('testpause', {
      \ 'display_name': 'Pause test player',
      \ 'executables': ['sh'],
      \ 'command': function('VimpTestSlowCommand'),
      \ 'toggle_pause': function('VimpTestToggle'),
      \})
call vimp#player#register('testexit', {
      \ 'display_name': 'Exit test player',
      \ 'executables': ['sh'],
      \ 'command': function('VimpTestExitCommand'),
      \})

call assert_true(vimp#player#is_available('test'))
call assert_equal('test', vimp#player#resolve('test'))
let s:exception = ''
try
  call vimp#player#resolve('missing')
catch
  let s:exception = v:exception
endtry
call assert_match('Unknown player', s:exception)
let s:exception = ''
try
  call vimp#player#register('Bad Name', {})
catch
  let s:exception = v:exception
endtry
call assert_match('Player names', s:exception)

let g:vimp_player_order = ['test', 'mpv', 'vlc', 'ffplay']
call assert_equal('test', vimp#player#resolve('auto'))
let g:vimp_player_options = {'test': ['--flag', 'value with spaces']}
call vimp#select_player('test')

highlight CursorLine cterm=underline ctermbg=4 guibg=#0000ff
set laststatus=1
enew
call setline(1, 'unsaved user buffer')
call assert_equal(1, &modified)
call vimp#open(['*.file-that-does-not-exist'])
call assert_equal(1, exists('b:vimp_buf'))
call assert_equal(1, &l:cursorline)
call assert_match('ctermbg=10', execute('silent highlight CursorLine'))
call vimp#quit()
call assert_match('cterm=underline', execute('silent highlight CursorLine'))
call assert_match('ctermbg=4', execute('silent highlight CursorLine'))
call assert_match('guibg=#0000ff', execute('silent highlight CursorLine'))
call assert_equal(1, &laststatus)
call assert_equal('unsaved user buffer', getline(1))
call assert_equal(1, &modified)

call vimp#open(['*.file-that-does-not-exist'])
highlight CursorLine ctermbg=5 guibg=#ff00ff
doautocmd ColorScheme vimp-test-theme
call assert_match('ctermbg=10', execute('silent highlight CursorLine'))
call vimp#quit()
call assert_match('ctermbg=5', execute('silent highlight CursorLine'))
call assert_match('guibg=#ff00ff', execute('silent highlight CursorLine'))
call assert_equal(1, &laststatus)

execute 'cd ' . fnameescape(s:root . '/testdata')
Vimp
call assert_equal(3, line('$'))
call assert_equal(['sine-440hz.mp3', 'stereo-440-660hz.mp3', 'tone with spaces.mp3'], b:vimp_files)
call assert_equal('sine-440hz.mp3', substitute(getline(1), '^\s*', '', ''))
call assert_equal('stereo-440-660hz.mp3', substitute(getline(2), '^\s*', '', ''))
call assert_equal('tone with spaces.mp3', substitute(getline(3), '^\s*', '', ''))
call assert_true(getline(1) =~# '^\s\+sine-440hz.mp3$')
call assert_equal('sine-440hz.mp3', vimp#selected_file())
call assert_equal(1, &l:cursorline)
call assert_equal('line', &l:cursorlineopt)
call assert_match('ctermbg=10', execute('silent highlight CursorLine'))
call assert_equal(0, &l:modifiable)
call assert_equal(2, &laststatus)
call assert_equal(1, exists('b:vimp_buf'))

call cursor(3, 1)
call vimp#play()
call assert_equal(fnamemodify('tone with spaces.mp3', ':p'), g:vimp_test_file)
call assert_equal(['--flag', 'value with spaces'], g:vimp_test_options)
sleep 200m
call assert_equal(0, vimp#is_playing())
call assert_equal('', vimp#current_file())

execute 'Vimp sine*.mp3'
call assert_equal(1, line('$'))
call assert_equal('sine-440hz.mp3', vimp#selected_file())
call vimp#refresh()
call assert_equal(1, line('$'))
call assert_equal('sine*.mp3', b:vimp_pattern)

execute 'Vimp *.mp3 sine*.mp3'
call assert_equal(3, line('$'))

let g:vimp_max_files = 2
execute 'Vimp sine*.mp3 sine*.mp3 *.mp3'
call assert_equal(2, len(b:vimp_files))
call assert_notequal(b:vimp_files[0], b:vimp_files[1])
let g:vimp_max_files = 0
call vimp#refresh()
call assert_equal(3, len(b:vimp_files))
unlet g:vimp_max_files

execute 'Vimp tone\ with\ spaces.mp3'
call assert_equal(1, line('$'))
call assert_equal('tone with spaces.mp3', vimp#selected_file())

execute 'Vimp *.wav'
call assert_match('^\s*\[vimp\] No media files found', getline(1))
call assert_equal('', vimp#selected_file())
call assert_equal(1, exists('b:vimp_buf'))
call assert_equal(0, &l:modifiable)
call assert_notequal('', maparg('q', 'n'))
call assert_notequal('', maparg('r', 'n'))
call vimp#refresh()
call assert_match('^\s*\[vimp\] No media files found', getline(1))

Vimp
call cursor(1, 1)
call vimp#next()
call assert_equal(2, line('.'))
call vimp#next()
call assert_equal(3, line('.'))
call vimp#next()
call assert_equal(1, line('.'))
call vimp#prev()
call assert_equal(3, line('.'))
call vimp#stop()

let g:vimp_test_toggle_count = 0
call vimp#select_player('testpause')
Vimp
call cursor(1, 1)
call vimp#play()
sleep 100m
call assert_equal(1, vimp#is_playing())
call vimp#toggle()
call assert_equal(1, vimp#is_paused())
call vimp#toggle()
call assert_equal(0, vimp#is_paused())
call assert_equal(2, g:vimp_test_toggle_count)
call vimp#stop()
sleep 100m
call assert_equal(0, vimp#is_playing())

call vimp#select_player('testexit')
call vimp#play()
sleep 400m
call assert_equal(0, vimp#is_playing())
call assert_equal('', vimp#current_file())
call assert_equal(0, vimp#pid())

call vimp#stop()
if !empty(v:errors)
  for error in v:errors
    echom error
  endfor
  cquit
endif
qa!
