; grid.asm - how many characters wide and tall the art should be.
;
; A pure leaf routine: registers in, registers out, no globals.
bits 64
default rel

section .text
global cell_grid


; cell_grid - biggest art size that fits and keeps the image's shape.  (py: compute_cell_grid)
; Takes:    edi = img_w, esi = img_h, edx = cols, ecx = rows (>= 1),
;           r8d = char_w, r9d = char_h  (all > 0)
; Gives:    eax = out_cols, edx = out_rows
; Clobbers: rax, rcx, rdx, rdi, rsi, r8, r9, r10, r11
; Note:     mul gives a 128-bit result in rdx:rax and div divides all of it,
;           so the products can't overflow - same as Python's big ints.
cell_grid:
    mov edi, edi                    ; make sure the upper 32 bits are zero
    mov esi, esi
    mov r8d, r8d
    mov r9d, r9d
    mov r10d, edx                   ; r10 = cols
    mov r11d, ecx                   ; r11 = rows = out_rows for now

    ; out_cols = rows * img_w * char_h / (img_h * char_w)
    mov rax, r11                    ; rax = rows
    imul rax, rdi                   ; rax = rows * img_w
    mul r9                          ; rdx:rax = rows * img_w * char_h   (128-bit)
    mov rcx, rsi                    ; rcx = img_h
    imul rcx, r8                    ; rcx = img_h * char_w
    div rcx                         ; rax = numerator / denominator   (= out_cols)
    cmp rax, r10
    jbe .clamp                      ; fits: keep out_rows = rows

    ; too wide: out_cols = cols, out_rows = cols * img_h * char_w / (img_w * char_h)
    mov rax, r10                    ; rax = cols
    imul rax, rsi                   ; rax = cols * img_h
    mul r8                          ; rdx:rax = cols * img_h * char_w
    mov rcx, rdi                    ; rcx = img_w
    imul rcx, r9                    ; rcx = img_w * char_h
    div rcx                         ; rax = out_rows
    mov r11, rax                    ; r11 = out_rows
    mov rax, r10                    ; rax = out_cols = cols

.clamp:
    cmp rax, rdi                    ; out_cols vs img_w
    cmova rax, rdi                  ; if out_cols > img_w: out_cols = img_w   (min)
    test rax, rax
    jnz .cols_ok                    ; nonzero: fine
    mov eax, 1                      ; zero: make it 1                         (max)
.cols_ok:
    cmp r11, rsi                    ; same for out_rows = max(1, min(out_rows, img_h))
    cmova r11, rsi
    test r11, r11
    jnz .rows_ok
    mov r11d, 1
.rows_ok:
    mov rdx, r11                    ; return register move rows into it
    ret
