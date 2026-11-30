; emit.asm - write one block's text: a color code and a symbol.
bits 64
default rel

%include "consts.inc"

extern darker, total
extern strength, boost, itoa

section .data
ramp:       db ".:-=+*#%@"              ; symbols, weakest to strongest
color_pre:  db 27, "[38;2;"             ; start of a 24-bit color code
color_pre_len equ $ - color_pre

section .text
global emit_block


; emit_block - one block -> its text in the output.
; Takes:    rdi = write cursor, esi = packed block color R | G<<8 | B<<16 | A<<24
; Gives:    rax = cursor after what was written:
;           ' ' if see-through, else ESC[38;2;R;G;Bm + symbol (boosted color)
; Clobbers: rax, rcx, rdx, rsi, rdi, r8, r9, r10
emit_block:
    mov eax, esi
    shr eax, 24
    cmp eax, ALPHA_CUTOFF
    jae .visible
    mov byte [rdi], ' '             ; background: plain space
    lea rax, [rdi + 1]
    ret

.visible:
    push rbx                        ; rbx = cursor
    push r12                        ; r12 = packed block, later the symbol
    push r13                        ; r13 = packed boosted color
    mov rbx, rdi
    mov r12d, esi

    movzx edi, r12b                 ; boosted color
    mov esi, r12d
    shr esi, 8
    movzx esi, sil
    mov edx, r12d
    shr edx, 16
    movzx edx, dl
    call boost
    mov r13d, eax

    movzx edi, r12b                 ; idx = darker[strength] * RAMP_LEN / total
    mov esi, r12d
    shr esi, 8
    movzx esi, sil
    mov edx, r12d
    shr edx, 16
    movzx edx, dl
    call strength
    lea rcx, [darker]
    mov eax, [rcx + rax * 4]
    imul rax, rax, RAMP_LEN
    mov ecx, [total]                ; > 0: this block itself is visible
    xor edx, edx
    div rcx
    lea rcx, [ramp]
    movzx r12d, byte [rcx + rax]    ; r12 = the symbol

    mov rdi, rbx                    ; ESC[38;2;
    lea rsi, [color_pre]
    mov ecx, color_pre_len
    rep movsb

    movzx esi, r13b                 ; R;
    call itoa
    mov byte [rax], ';'
    lea rdi, [rax + 1]
    mov esi, r13d                   ; G;
    shr esi, 8
    movzx esi, sil
    call itoa
    mov byte [rax], ';'
    lea rdi, [rax + 1]
    mov esi, r13d                   ; B
    shr esi, 16
    movzx esi, sil
    call itoa
    mov byte [rax], 'm'             ; m + symbol
    mov [rax + 1], r12b
    add rax, 2

    pop r13
    pop r12
    pop rbx
    ret
