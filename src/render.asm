; render.asm - build the whole picture: the two passes.
;
; Python equivalent: render in src/prototype/termpaint.py.
bits 64
default rel

%include "consts.inc"

extern pixels, img_w, img_h, out_cols, out_rows, blocks, out_buf
extern alloc, avg_block, build_darker, emit_block

section .data
line_end:   db 27, "[0m", 10            ; reset color + newline (LINE_END_BYTES)

section .text
global render


; render - turn the image into the finished text in out_buf.  (py: render)
; Takes:    nothing (reads pixels, img_w, img_h, out_cols, out_rows)
; Gives:    rax = number of bytes in out_buf, or negative if memory ran out
; Clobbers: rax, rcx, rdx, rsi, rdi, r8, r9, r10, r11
render:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    push r15
    sub rsp, 8                      ; keep rsp 16-aligned for calls

    ; memory: blocks = out_cols * out_rows dwords,
    ;         out_buf = every block at its longest + every line ending
    mov eax, [out_cols]
    mov ecx, [out_rows]
    imul rax, rcx
    mov r15, rax                    ; r15 = number of blocks
    lea rdi, [r15 * 4]
    call alloc
    cmp rax, -4095
    jae .fail
    mov [blocks], rax
    imul rdi, r15, BLOCK_MAX_BYTES
    mov ecx, [out_rows]
    imul rcx, rcx, LINE_END_BYTES
    add rdi, rcx
    call alloc
    cmp rax, -4095
    jae .fail
    mov [out_buf], rax

    ; pass 1: average every block       (py: blocks.append(average_block(...)))
    mov r12, [blocks]               ; r12 = where the next block goes
    xor r13d, r13d                  ; r13 = row
.p1_row:
    cmp r13d, [out_rows]
    jae .p1_done
    mov eax, r13d                   ; y0 = row * h / out_rows
    mov ecx, [img_h]
    imul rax, rcx
    xor edx, edx
    mov ecx, [out_rows]
    div rcx
    mov rbx, rax
    lea eax, [r13 + 1]              ; y1 = (row + 1) * h / out_rows
    mov ecx, [img_h]
    imul rax, rcx
    xor edx, edx
    mov ecx, [out_rows]
    div rcx
    mov rbp, rax
    xor r14d, r14d                  ; r14 = col
.p1_col:
    cmp r14d, [out_cols]
    jae .p1_next_row
    mov eax, r14d                   ; x0 = col * w / out_cols
    mov ecx, [img_w]
    imul rax, rcx
    xor edx, edx
    mov ecx, [out_cols]
    div rcx
    mov r15, rax
    lea eax, [r14 + 1]              ; x1 = (col + 1) * w / out_cols
    mov ecx, [img_w]
    imul rax, rcx
    xor edx, edx
    mov ecx, [out_cols]
    div rcx
    mov rcx, rax                    ; avg_block(pixels, w, x0, x1, y0, y1)
    mov rdx, r15
    mov rdi, [pixels]
    mov esi, [img_w]
    mov r8, rbx
    mov r9, rbp
    call avg_block
    mov [r12], eax
    add r12, 4
    inc r14d
    jmp .p1_col
.p1_next_row:
    inc r13d
    jmp .p1_row

.p1_done:
    call build_darker

    ; pass 2: every block's text, a line ending after each row  (py: out += ...)
    mov r12, [blocks]
    mov rbx, [out_buf]              ; rbx = write cursor
    xor r13d, r13d
.p2_row:
    cmp r13d, [out_rows]
    jae .p2_done
    xor r14d, r14d
.p2_col:
    cmp r14d, [out_cols]
    jae .p2_line_end
    mov rdi, rbx
    mov esi, [r12]
    call emit_block
    mov rbx, rax
    add r12, 4
    inc r14d
    jmp .p2_col
.p2_line_end:
    mov rdi, rbx
    lea rsi, [line_end]
    mov ecx, LINE_END_BYTES
    rep movsb
    mov rbx, rdi
    inc r13d
    jmp .p2_row

.p2_done:
    mov rax, rbx                    ; length = cursor - out_buf
    sub rax, [out_buf]
    jmp .out
.fail:
    mov rax, -1
.out:
    add rsp, 8
    pop r15
    pop r14
    pop r13
    pop r12
    pop rbp
    pop rbx
    ret
