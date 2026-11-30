; sample.asm - read the image: block averages and the lighting table.

bits 64
default rel

%include "consts.inc"

extern blocks, out_cols, out_rows, darker, total
extern strength

section .text
global avg_block, build_darker


; avg_block - average color of one rectangle of pixels.
; Takes:    rdi = pixels, esi = img_w, edx = x0, ecx = x1, r8d = y0, r9d = y1
;           (x1 > x0, y1 > y0)
; Gives:    eax = packed average R | G<<8 | B<<16 | A<<24, each channel 0-255
; Clobbers: rax, rcx, rdx, rsi, r8, r9, r10, r11
avg_block:
    push rbx                        ; rbx = pixel cursor
    push r12                        ; r10-r13 = sums of R, G, B, A
    push r13
    push r14                        ; r14 = block width
    push r15                        ; r15 = pixel count
    mov esi, esi
    mov edx, edx
    mov ecx, ecx
    mov r8d, r8d
    mov r9d, r9d

    mov r14, rcx                    ; count = (x1 - x0) * (y1 - y0)
    sub r14, rdx
    mov r15, r9
    sub r15, r8
    imul r15, r14

    xor r10d, r10d
    xor r11d, r11d
    xor r12d, r12d
    xor r13d, r13d

    mov rax, r8                     ; for y in y0..y1-1
.row:
    cmp rax, r9                     ; end is y1
    jae .divide                     ; all rows done avg time
    mov rbx, rax                    ; first pixel of this row: pixels + (y * img_w + x0) * 4
    imul rbx, rsi
    add rbx, rdx
    lea rbx, [rdi + rbx * 4]
    mov rcx, r14                    ; for x in x0..x1-1
.pixel:
    movzx r8d, byte [rbx]           ; add R, G, B, A to their sums
    add r10, r8
    movzx r8d, byte [rbx + 1]
    add r11, r8
    movzx r8d, byte [rbx + 2]
    add r12, r8
    movzx r8d, byte [rbx + 3]
    add r13, r8
    add rbx, BYTES_PER_PIXEL
    dec rcx
    jnz .pixel
    inc rax
    jmp .row

.divide:                            ; each sum / count, packed into one dword
    mov rax, r10                    ; R sum
    xor edx, edx
    div r15                         ; R sum / count
    mov r14d, eax                   ; R
    mov rax, r11
    xor edx, edx
    div r15
    shl eax, 8                      ; struct reg byte val
    or r14d, eax
    mov rax, r12
    xor edx, edx
    div r15
    shl eax, 16
    or r14d, eax
    mov rax, r13
    xor edx, edx
    div r15
    shl eax, 24
    or eax, r14d

    pop r15
    pop r14
    pop r13
    pop r12
    pop rbx
    ret


; build_darker - the relative-lighting table.      (py: build_darker_table)
; Takes:    nothing (reads blocks, out_cols, out_rows)
; Gives:    darker[s] = visible blocks weaker than s, for s = 0..255; total
; Clobbers: rax, rcx, rdx, rsi, rdi
build_darker:
    push rbx                        ; rbx = block cursor
    push r12                        ; r12 = blocks left
    push r13                        ; r13 = current block
    sub rsp, HIST_SIZE * 4          ; hist[256] on the stack

    mov rdi, rsp                    ; hist = all zeros
    xor eax, eax
    mov ecx, HIST_SIZE
    rep stosd                       ; repeats ecx times takes eax and puts dword into mem add at rdi and advances rdi at 4

    mov r12d, [out_cols]            ; for every block
    mov eax, [out_rows]
    imul r12, rax                   ; total count of blocks
    mov rbx, [blocks]               ; ptr to first 
.count:
    test r12, r12
    jz .prefix                      ; 0 blocks left -> move on to prefix sum
    mov r13d, [rbx]                 ; r13d = current block's packed RGBA (4 bytes)
    mov eax, r13d
    shr eax, 24                     ; shift right 24 bits -> eax now holds only Alpha (bits 31..24)
    cmp eax, ALPHA_CUTOFF           ; is Alpha < ALPHA_CUTOFF (too transparent)?
    jb .next                        ; yes -> skip this block, don't count it
    movzx edi, r13b                 ; hist[strength(r, g, b)] += 1  edi = r
    mov esi, r13d                   ; low r13
    shr esi, 8                      ; move right to get G
    movzx esi, sil                  ; clear top esi
    mov edx, r13d                   ; same for B
    shr edx, 16
    movzx edx, dl
    call strength
    inc dword [rsp + rax * 4]       ; rax has index so inc by 1 in hist.
.next:
    add rbx, 4                      ; move ptr to next block
    dec r12                         ; one less block
    jmp .count

.prefix:                            ; darker[s] = running total before s
    lea rdi, [darker]
    xor eax, eax                    ; running
    xor ecx, ecx                    ; s
.p:
    mov [rdi + rcx * 4], eax
    add eax, [rsp + rcx * 4]
    inc ecx
    cmp ecx, HIST_SIZE
    jb .p
    mov [total], eax

    add rsp, HIST_SIZE * 4
    pop r13
    pop r12
    pop rbx
    ret
