; tpr.asm - load and check a .tpr file.
;
; Instead of reading the whole file, the NASM maps it with mmap, so pixels
; points straight at the pixel bytes inside the file.
bits 64
default rel

%include "syscalls.inc"
%include "consts.inc"

extern img_w, img_h, pixels, map_ptr, map_size

section .text
global load_tpr


; load_tpr - open a .tpr, check it, and map its pixels into memory.
; Takes:    rdi = path (zero-terminated string, from argv)
; Gives:    rax = 0 on success, negative errno on failure;
;           fills img_w, img_h, pixels, map_ptr, map_size
; Clobbers: rax, rcx, rdx, rsi, rdi, r8, r9, r10, r11
load_tpr:
    push rbx                        ; rbx = fd
    push r12                        ; r12 = file size
    sub rsp, STAT_SIZE + 8          ; struct stat on the stack (+8 keeps rsp 16-aligned)

    mov eax, SYS_OPEN               ; fd = open(path, O_RDONLY)
    mov esi, O_RDONLY
    xor edx, edx                    ; mode flag ignored since not new file
    syscall
    test rax, rax
    js .ret
    mov rbx, rax                    ; rax contains the fd 

    mov edi, ebx                    ; fstat(fd, &stat) -> file size
    mov rsi, rsp                    ; buffer where metadata info stored
    mov eax, SYS_FSTAT
    syscall
    test rax, rax                   ; returns 0 if succesful 
    js .close_fail
    mov r12, [rsp + STAT_ST_SIZE]   ; reads the size of file
    cmp r12, TPR_HEADER_SIZE        ; "file too small to be a .tpr" file smaller then header
    jb .close_bad

    xor edi, edi                    ; mmap(NULL, size, PROT_READ, MAP_PRIVATE, fd, 0) 0 is kernel picks
    mov rsi, r12                    ; file size
    mov edx, PROT_READ              ; read only
    mov r10d, MAP_PRIVATE           ; private copy changes not written back 
    mov r8, rbx                     ; fd
    xor r9d, r9d                    ; starts from byte 0 (start of file)
    mov eax, SYS_MMAP
    syscall
    cmp rax, -4095                  ; -4095..-1 = error
    jae .close_fail
    mov [map_ptr], rax              ; rax gets returned pointer
    mov [map_size], r12

    mov edi, ebx                    ; fd the mapping stays valid after close
    mov eax, SYS_CLOSE
    syscall

    mov rax, [map_ptr]
    cmp dword [rax], TPR_MAGIC      ; not a .tpr file (bad magic)
    jne .unmap_bad
    mov ecx, [rax + TPR_OFF_WIDTH]  ; width goes to ecx height to edx 
    mov edx, [rax + TPR_OFF_HEIGHT]
    test ecx, ecx                   ; 0 x anything can't be drawn dont want 0 h/w
    jz .unmap_bad
    test edx, edx
    jz .unmap_bad
    mov [img_w], ecx                ; assigns the globals
    mov [img_h], edx

    ; size must be exactly 12 + w * h * 4 
    ; checked as (size - 12) / 4 == w * h, so nothing can overflow
    imul rcx, rdx                   ; rcx = w * h rdx has the height from before (edx) and rcx width
    mov rdx, r12                    ; put the size in rdx
    sub rdx, TPR_HEADER_SIZE        ; sub by 12 (only holds pixel data byte count (size))
    test rdx, BYTES_PER_PIXEL - 1   ; so bpx = 4 so check if size-head is a multiple of 4. In binary multiple of 4 has 2 lowest as 0 so and with 3 makes entire thing 0 11.
    jnz .unmap_bad
    shr rdx, 2                      ; same as div by 2 (shift right 2 bits so 2^2 is 4)
    cmp rcx, rdx                    ; rcx has w*h (in pixels) so compare with total pixel count (rdx)
    jne .unmap_bad

    add rax, TPR_HEADER_SIZE        ; pixels start right after the header
    mov [pixels], rax               ; offset for first pixel start
    xor eax, eax                    ; 0 in rax for success
    jmp .ret

.close_bad:
    mov rax, -EINVAL
.close_fail:
    mov r12, rax                    ; keep the error code across close
    mov edi, ebx
    mov eax, SYS_CLOSE
    syscall
    mov rax, r12
    jmp .ret

.unmap_bad:
    mov rdi, [map_ptr]
    mov rsi, [map_size]
    mov eax, SYS_MUNMAP
    syscall
    mov rax, -EINVAL

.ret:
    add rsp, STAT_SIZE + 8
    pop r12
    pop rbx
    ret
