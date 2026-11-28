; syscalls.inc - Linux x86-64 syscall numbers used by termpaint.
;
; How to make a syscall:
;   rax = syscall number (SYS_* below)
;   args go in rdi, rsi, rdx, r10, r8, r9   (4th arg is r10, NOT rcx)
;   `syscall`
;   result comes back in rax; a negative value is -errno (an error)
; The syscall instruction destroys rcx and r11; every other register survives.

%ifndef SYSCALLS_INC
%define SYSCALLS_INC

; --- files 
SYS_READ        equ 0       ; read(fd, buf, count)            -> bytes read
SYS_WRITE       equ 1       ; write(fd, buf, count)           -> bytes written
SYS_OPEN        equ 2       ; open(path, flags, mode)         -> fd
SYS_CLOSE       equ 3       ; close(fd)                       -> 0
SYS_FSTAT       equ 5       ; fstat(fd, &stat)                -> 0, fills struct stat

; --- memory 
SYS_MMAP        equ 9       ; mmap(addr, len, prot, flags, fd, offset) -> pointer
SYS_MUNMAP      equ 11      ; munmap(addr, len)               -> 0

; --- terminal 
SYS_POLL        equ 7       ; poll(&pollfd, nfds, timeout_ms) -> ready count, 0 = timeout
SYS_IOCTL       equ 16      ; ioctl(fd, request, &arg)        -> 0

; --- process 
SYS_EXIT        equ 60      ; exit(status)                    -> never returns

%endif
