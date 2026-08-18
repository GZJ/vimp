" Portable pause/resume support for Unix player processes.

function! vimp#player#posix#toggle_pause(job, paused) abort
  if !has('unix') || job_status(a:job) !=# 'run'
    return 0
  endif
  let pid = get(job_info(a:job), 'process', 0)
  if pid <= 0
    return 0
  endif
  let signal = a:paused ? 'CONT' : 'STOP'
  call system('kill -' . signal . ' ' . pid)
  return v:shell_error == 0
endfunction
