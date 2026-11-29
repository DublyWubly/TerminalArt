; term.asm - find out the terminal's size and character shape.
bits 64
default rel

%include "syscalls.inc"
%include "consts.inc"

extern cols, rows, xpix, ypix
extern read_all, atoi

section .data
tty_path:   db "/dev/tty", 0
query:      db 27, "[16t"               ; ESC[16t: "how big is one character?"
query_len   equ $ - query
REPLY_START equ 0x3B365B1B              ; the reply's first 4 bytes ESC [ 6 ; as one dword

section .text
global term_size, stdout_is_tty, query_cell


; term_size - terminal size in characters and pixels.
; Takes:    nothing
; Gives:    fills cols, rows, xpix, ypix
;           (DEFAULT_COLS x DEFAULT_ROWS with 0 pixels if stdout isn't a terminal)
; Clobbers: rax, rcx, rdx, rsi, rdi, r11
term_size:
    sub rsp, 16                     ; struct winsize (8 bytes) on the stack
    mov edi, STDOUT                 ; ioctl(1, TIOCGWINSZ, &winsize) "kernel, fill the struct at rsp with the size of the terminal on fd 1."
    mov esi, TIOCGWINSZ
    mov rdx, rsp
    mov eax, SYS_IOCTL
    syscall
    test rax, rax
    jnz .fallback                   ; failed: not a terminal use defaults
    movzx eax, word [rsp + WS_COL]  ; zero exetend to 32bits
    movzx ecx, word [rsp + WS_ROW]
    test eax, eax                   ; (if cols > 0 and rows > 0)
    jz .fallback
    test ecx, ecx
    jz .fallback
    mov [cols], eax                 ; assign it to globals as well as width/height in pixels zero extended
    mov [rows], ecx
    movzx eax, word [rsp + WS_XPIXEL]
    mov [xpix], eax
    movzx eax, word [rsp + WS_YPIXEL]
    mov [ypix], eax
    jmp .done
.fallback:
    mov dword [cols], DEFAULT_COLS
    mov dword [rows], DEFAULT_ROWS
    mov dword [xpix], 0
    mov dword [ypix], 0
.done:
    add rsp, 16
    ret


; stdout_is_tty - is stdout a terminal?
; Takes:    nothing
; Gives:    eax = 1 if it is, 0 if not (piped / redirected)
; Clobbers: rax, rcx, rdx, rsi, rdi, r11
stdout_is_tty:
    sub rsp, 48                     ; struct termios (36 bytes) on the stack
    mov edi, STDOUT                 ; only a terminal answers TCGETS
    mov esi, TCGETS
    mov rdx, rsp
    mov eax, SYS_IOCTL
    syscall
    xor ecx, ecx
    test rax, rax                   ; rets 0 if success
    sete cl                         ; sets lowest byte of rcx to 1 if 0
    add rsp, 48
    mov eax, ecx
    ret


; query_cell - ask the terminal for one character's size in pixels.
; Takes:    nothing
; Gives:    eax = width, edx = height in pixels, or both 0 if there's no answer
; Clobbers: rax, rcx, rdx, rsi, rdi, r8, r9, r10, r11
; Stack:    [rsp + OLD]   saved terminal settings     (restored at the end)
;           [rsp + NEW]   settings with echo + line mode off
;           [rsp + PFD]   struct pollfd { int fd; short events; short revents; }
;           [rsp + REPLY] the terminal's answer (up to 63 bytes)
%define OLD    0
%define NEW    48
%define PFD    96                   ; poll fd
%define REPLY  112
%define FRAME  192
query_cell:
    push rbx                        ; rbx = fd of /dev/tty
    push r12                        ; r12 = reply length, later the height
    push r13                        ; r13 = reply start
    sub rsp, FRAME

    lea rdi, [tty_path]             ; fd = open("/dev/tty", O_RDWR | O_NOCTTY)
    mov esi, O_RDWR | O_NOCTTY
    xor edx, edx
    mov eax, SYS_OPEN
    syscall
    test rax, rax
    js .none                        ; no terminal at all
    mov rbx, rax                    ; rax has the new fd

                                    ; old = current settings
    mov edi, ebx                    ; fd
    mov esi, TCGETS
    lea rdx, [rsp + OLD]
    mov eax, SYS_IOCTL
    syscall
    test rax, rax
    jnz .close_none

    lea rsi, [rsp + OLD]            ; new = old, minus line mode and echo
    lea rdi, [rsp + NEW]
    mov ecx, TERMIOS_SIZE
    rep movsb                       ; copies 1B from add in rsi to add in rdi then adds 1 to both. rep repeats rcx times.
    and dword [rsp + NEW + TERMIOS_LFLAG], ~(ICANON | ECHO) ; not and flag settings so everything else is 1
    mov edi, ebx                    ; fd
    mov esi, TCSETS                 ; write new settings
    lea rdx, [rsp + NEW]
    mov eax, SYS_IOCTL
    syscall

    mov edi, ebx                    ; send the question
    lea rsi, [query]
    mov edx, query_len
    mov eax, SYS_WRITE
    syscall

    xor r12d, r12d                  ; reply length = 0
.wait:                              ; (while not reply.endswith(b"t") and len(reply) < 32)
    test r12, r12
    jz .room
    cmp byte [rsp + REPLY + r12 - 1], 't'
    je .restore
.room:
    cmp r12, QUERY_REPLY_MAX        ; too many bytes something wrong
    jae .restore
    mov [rsp + PFD], ebx            ; pollfd = { fd, POLLIN, 0 } poll takes the 8 byte struct *
    mov word [rsp + PFD + 4], POLLIN
    mov word [rsp + PFD + 6], 0
; poll returns status in rax
; fills revents in the struct
; access struct to get where data is and access data
.poll:
    lea rdi, [rsp + PFD]            ; poll(&pollfd, 1, 100 ms)
    mov esi, 1
    mov edx, POLL_TIMEOUT_MS
    mov eax, SYS_POLL
    syscall                         ; call poll
    cmp rax, -EINTR
    je .poll
    test rax, rax
    jle .restore                    ; 0 = 100 ms of silence: give up
    mov edi, ebx                    ; reply += read(fd, 32)
    lea rsi, [rsp + REPLY + r12]    ; r12 has total number of reply bytes
    mov edx, QUERY_REPLY_MAX        ; read max reply bytes
    call read_all                   ; returns in rax how many bytes read
    test rax, rax
    jle .restore
    add r12, rax                    ; add how many bytes were read
    jmp .wait                       ; check for t always restore

.restore:                           ; always put the terminal back
    mov edi, ebx
    mov esi, TCSETS
    lea rdx, [rsp + OLD]
    mov eax, SYS_IOCTL
    syscall
    mov edi, ebx
    mov eax, SYS_CLOSE
    syscall

    ; parse ESC [ 6 ; <height> ; <width> t
    lea r13, [rsp + REPLY]
    xor ecx, ecx                    ; find the first ESC[6;
.find_start:                        ; r13 = start of the buffer; rcx = position being checked.
    lea rax, [rcx + 4]
    cmp rax, r12                    ; reading past the data we have since r12 would be total l data
    ja .none
    cmp dword [r13 + rcx], REPLY_START
    je .found_start
    inc rcx
    jmp .find_start
.found_start:
    lea rdi, [r13 + rcx + 4]        ; rdi = first byte after ESC[6;
    lea rax, [r13 + r12]            ; rax = end of the reply r13 is start of reply r12 is lenght
    mov rsi, rdi                    ; start
.find_t:                            ; rsi = the next 't' (py: reply.find(b"t", start))
    cmp rsi, rax                    ; addr is >= to end
    jae .none
    cmp byte [rsi], 't'
    je .found_t
    inc rsi
    jmp .find_t
.found_t:
    ; between them must be exactly <digits>;<digits>
    call atoi                       ; height since rdi is start rsi is end but it stops at ; so it reads first value which is height
    test rcx, rcx                   ; rcx is how many digits
    jz .none
    cmp rdx, rsi                    ; rdx is where it stopped it should have stopped before rsi (t)
    jae .none
    cmp byte [rdx], ';'             ; should be at ; where next num after
    jne .none
    mov r12, rax                    ; height in r12
    lea rdi, [rdx + 1]
    call atoi                       ; width
    test rcx, rcx
    jz .none
    cmp rdx, rsi                    ; nothing else may follow
    jne .none
    mov edx, r12d                   ; return width, height
    jmp .out

.close_none:
    mov edi, ebx
    mov eax, SYS_CLOSE
    syscall
.none:
    xor eax, eax
    xor edx, edx
.out:
    add rsp, FRAME
    pop r13
    pop r12
    pop rbx
    ret
