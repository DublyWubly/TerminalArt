; color.asm - pure math on one color: registers in, registers out.

bits 64
default rel

section .text
global strength, boost


; strength - the strongest channel of a color.
; Takes:    edi = r, esi = g, edx = b  (each 0-255)
; Gives:    eax = max(r, g, b)
; Clobbers: eax
strength:
    mov eax, edi
    cmp esi, eax
    cmova eax, esi                  ; g bigger? take g
    cmp edx, eax
    cmova eax, edx                  ; b bigger? take b
    ret


; boost - brighten dark colors, keeping their hue.
; gain = 510 - max(r, g, b); each channel = channel * gain / 255
; Takes:    edi = r, esi = g, edx = b  (each 0-255)
; Gives:    eax = packed boosted color: R | G<<8 | B<<16
; Clobbers: rax, rcx, rdx, r8, r9, r10
boost:
    call strength                   ; eax = max (edi, esi, edx untouched)
    mov ecx, 510
    sub ecx, eax                    ; ecx = gain
    mov r8d, edx                    ; keep b: div overwrites edx
    mov r9d, 255

    mov eax, edi                    ; R = r * gain / 255
    imul eax, ecx
    xor edx, edx
    div r9d
    mov r10d, eax

    mov eax, esi                    ; G = g * gain / 255
    imul eax, ecx
    xor edx, edx
    div r9d
    shl eax, 8
    or r10d, eax

    mov eax, r8d                    ; B = b * gain / 255
    imul eax, ecx
    xor edx, edx
    div r9d
    shl eax, 16
    or eax, r10d
    ret
