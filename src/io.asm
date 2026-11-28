; io.asm - small input/output helpers used by every other file.
;
; sys.exit("message"), int("123"), f"{value}" and growing lists/strings.
bits 64
default rel

%include "syscalls.inc"
%include "consts.inc"

section .text
global write_all, read_all, exit_with, print_err, alloc, atoi, itoa


; write_all - write a whole buffer to a file descriptor.
; Takes:    edi = fd, rsi = buffer, rdx = length in bytes
; Gives:    rax = 0 on success, negative errno on failure
; Clobbers: rax, rcx, rdx, rsi, r11
write_all:
.loop:
    test rdx, rdx                   ; nothing left -> done
    jz .ok
    mov eax, SYS_WRITE              ; write may send fewer bytes than asked,
    syscall                         ; so keep going until everything is out
    cmp rax, -EINTR
    je .loop                        ; interrupted by a signal: just retry
    test rax, rax
    js .fail                        ; negative: a real error
    jz .eio                         ; wrote nothing: give up instead of looping forever
    add rsi, rax                    ; skip what was written
    sub rdx, rax
    jmp .loop
.ok:
    xor eax, eax
    ret
.eio:
    mov rax, -EIO
.fail:
    ret


; read_all - one read, retried if a signal interrupts it.
; Takes:    edi = fd, rsi = buffer, rdx = max bytes
; Gives:    rax = bytes read (0 = end of input), negative errno on failure
; Clobbers: rax, rcx, r11
read_all:
    mov eax, SYS_READ
    syscall
    cmp rax, -EINTR
    je read_all
    ret


; exit_with - end the program.
; Takes:    edi = exit status
; Gives:    never returns
; Clobbers: -
exit_with:
    mov eax, SYS_EXIT
    syscall


; print_err - write a message to stderr.
; Takes:    rdi = message, rsi = length
; Gives:    rax = 0 on success, negative errno on failure
; Clobbers: rax, rcx, rdx, rsi, rdi, r11
print_err:
    mov rdx, rsi
    mov rsi, rdi
    mov edi, STDERR
    jmp write_all                   ; write_all's ret returns to our caller


; alloc - get a block of zeroed, writable memory.
; Takes:    rdi = size in bytes (> 0)
; Gives:    rax = pointer, or a value >= -4095 (unsigned) on failure
; Clobbers: rax, rcx, rdx, rsi, rdi, r8, r9, r10, r11
alloc:
    mov rsi, rdi                    ; mmap(NULL, size, read|write, private|anonymous, -1, 0)
    xor edi, edi
    mov edx, PROT_READ | PROT_WRITE
    mov r10d, MAP_PRIVATE | MAP_ANONYMOUS
    mov r8, -1
    xor r9d, r9d
    mov eax, SYS_MMAP
    syscall
    ret


; atoi - read a decimal number from text.
; Takes:    rdi = pointer to the first digit, rsi = end of the text (exclusive)
; Gives:    rax = the number, rdx = pointer to the first non-digit,
;           rcx = how many digits were read (0 = there was no number)
; Clobbers: rax, rcx, rdx, r8
atoi:
    xor eax, eax                    ; value
    xor ecx, ecx                    ; digit count
    mov rdx, rdi                    ; cursor
.next:
    cmp rdx, rsi                    ; stop at the end of the text
    jae .done
    movzx r8d, byte [rdx]
    sub r8d, '0'                    ; '0'..'9' -> 0..9; anything else -> > 9 (unsigned)
    cmp r8d, 9
    ja .done
    imul rax, rax, 10               ; value = value * 10 + digit
    add rax, r8
    inc rdx
    inc rcx
    jmp .next
.done:
    ret


; itoa - write a number 0-255 as decimal text, no leading zeros.
; Takes:    rdi = where to write, esi = value 0-255
; Gives:    rax = pointer just after the last digit written
; Clobbers: rax, rcx, rdx, r8
itoa:
    mov eax, esi
    mov ecx, 10
    cmp eax, 100
    jb .two_digits

    xor edx, edx                    ; three digits: hundreds, tens, ones
    mov r8d, 100
    div r8d                         ; eax = hundreds, edx = rest (0-99)
    add al, '0'
    mov [rdi], al
    mov eax, edx
    xor edx, edx
    div ecx                         ; eax = tens, edx = ones
    add al, '0'
    mov [rdi + 1], al
    add dl, '0'
    mov [rdi + 2], dl
    lea rax, [rdi + 3]
    ret

.two_digits:
    cmp eax, 10
    jb .one_digit
    xor edx, edx
    div ecx                         ; eax = tens, edx = ones
    add al, '0'
    mov [rdi], al
    add dl, '0'
    mov [rdi + 1], dl
    lea rax, [rdi + 2]
    ret

.one_digit:
    add al, '0'
    mov [rdi], al
    lea rax, [rdi + 1]
    ret
