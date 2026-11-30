; main.asm - program entry: read argv, run the pipeline, print, exit.

bits 64
default rel

%include "syscalls.inc"
%include "consts.inc"

extern load_tpr, term_size, stdout_is_tty, query_cell, cell_grid, render
extern write_all, print_err, exit_with
extern img_w, img_h, cols, rows, xpix, ypix, char_w, char_h
extern out_cols, out_rows, out_buf

section .data
usage_msg:  db "usage: termpaint <file.tpr>", 10
usage_len   equ $ - usage_msg
load_msg:   db "error: could not load the .tpr file (missing, or not a valid .tpr)", 10
load_len    equ $ - load_msg
mem_msg:    db "error: out of memory", 10
mem_len     equ $ - mem_msg
tip_msg:    db "Tip: zoom out (Ctrl+-) and run again for more detail.", 10
tip_len     equ $ - tip_msg

section .text
global _start


; _start - the whole program.                      
; Takes:    [rsp] = argc, [rsp + 16] = argv[1] (the .tpr path)
; Gives:    the art on stdout, the zoom tip on stderr if the terminal is small;
;           exit 0, or exit 1 with a message on bad usage / a bad file
_start:
    cmp qword [rsp], 2              ; need a file name
    jb .usage
    mov rdi, [rsp + 16]
    call load_tpr
    test rax, rax
    js .load_error

    call term_size

    ; character shape
    mov dword [char_w], DEFAULT_CHAR_W
    mov dword [char_h], DEFAULT_CHAR_H
    mov eax, [xpix]                 ; 1. ioctl reported pixels: use them
    cmp eax, [cols]
    jb .no_pixels
    mov eax, [ypix]
    cmp eax, [rows]
    jb .no_pixels
    mov eax, [xpix]
    xor edx, edx
    div dword [cols]
    mov [char_w], eax
    mov eax, [ypix]
    xor edx, edx
    div dword [rows]
    mov [char_h], eax
    jmp .shape_done
.no_pixels:
    call stdout_is_tty              ; 2. else, on a terminal, ask with ESC[16t
    test eax, eax
    jz .shape_done
    call query_cell
    test eax, eax
    jz .shape_done
    test edx, edx
    jz .shape_done
    mov [char_w], eax
    mov [char_h], edx
.shape_done:                        ; 3. else keep 1 x 2

    ; rows for the art (signed: can drop to 0 or -1 on a tiny terminal)
    mov ecx, [rows]
    dec ecx                         ; one row for the shell prompt
    xor r12d, r12d                  ; r12 = small terminal?
    cmp dword [cols], TIP_COLS
    jb .small
    cmp ecx, TIP_ROWS
    jl .small
    jmp .sized
.small:
    mov r12d, 1
    dec ecx                         ; one more row for the tip
.sized:
    cmp ecx, 1                      
    jge .rows_ok
    mov ecx, 1
.rows_ok:
    mov edi, [img_w]                ; cell_grid(img_w, img_h, cols, rows, char_w, char_h)
    mov esi, [img_h]
    mov edx, [cols]
    mov r8d, [char_w]
    mov r9d, [char_h]
    call cell_grid
    mov [out_cols], eax
    mov [out_rows], edx

    call render                     ; rax = length of the picture
    test rax, rax
    js .mem_error
    mov rdx, rax                    ; one write for the whole picture
    mov rsi, [out_buf]
    mov edi, STDOUT
    call write_all

    test r12d, r12d
    jz .exit_ok
    lea rdi, [tip_msg]
    mov esi, tip_len
    call print_err
.exit_ok:
    xor edi, edi
    call exit_with

.usage:
    lea rdi, [usage_msg]
    mov esi, usage_len
    jmp .fail
.load_error:
    lea rdi, [load_msg]
    mov esi, load_len
    jmp .fail
.mem_error:
    lea rdi, [mem_msg]
    mov esi, mem_len
.fail:
    call print_err
    mov edi, 1
    call exit_with
