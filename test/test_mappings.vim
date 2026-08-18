let s:root = fnamemodify(expand('<sfile>'), ':p:h:h')
execute 'set runtimepath^=' . fnameescape(s:root)
let mapleader = ','
nnoremap ,vm :let g:vimp_existing_mapping = 1<CR>
runtime plugin/vimp.vim

call assert_match('vimp_existing_mapping', maparg(',vm', 'n'))
call assert_equal('<Plug>(vimp-play)', maparg(',vp', 'n'))
call assert_equal('<Plug>(vimp-stop)', maparg(',vs', 'n'))
call assert_equal('<Plug>(vimp-toggle)', maparg(',vt', 'n'))

if !empty(v:errors)
  cquit
endif
qa!
