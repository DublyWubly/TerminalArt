# TermPaint NASM Guide

How the NASM port is organized, so every file follows the same rules.

## Calling Convention
When routine A calls routine B, both must agree on where arguments go and which registers B may destroy. TermPaint uses the standard **System V AMD64** convention (the same one Linux and C use), so there's only one set of rules to learn.

| Purpose | Registers |
|---|---|
| Arguments 1–6 | `rdi`, `rsi`, `rdx`, `rcx`, `r8`, `r9` |
| Return value | `rax` (second value, if needed: `rdx`) |
| Callee-saved: B must preserve these (push before use, pop before `ret`) | `rbx`, `rbp`, `r12`–`r15` |
| Caller-saved: B may destroy these freely | `rax`, `rcx`, `rdx`, `rsi`, `rdi`, `r8`–`r11` |

Syscalls use a slightly different order: the 4th argument goes in `r10` instead of `rcx`. See `include/syscalls.inc`.

## Where Things Live
- **Shared state:** big, long-lived values (image size, pixel pointer, terminal size, grid size, the blocks array, the output buffer) live in `state.asm` as labeled `.bss` variables marked `global`. Any file can `extern` and read them.
- **Leaf routines:** small routines (`strength`, `boost`, `itoa`, `avg_block`) take register arguments and touch no globals. These get tested and debugged the most, and keeping them pure makes them predictable.
- **Constants:** `include/consts.inc` (format, rendering and Linux values) and `include/syscalls.inc` (syscall numbers). Use the names, never bare numbers.

## Routine Headers
The Python uses "Takes / Gives" comments. The NASM keeps the same format plus one line Python never needed: **Clobbers**, the registers the routine destroys. Every routine gets this header:

```nasm
; strength - the strongest channel of a color.
; Takes:    edi = r, esi = g, edx = b  (each 0-255)
; Gives:    eax = max(r, g, b)
; Clobbers: eax
```

## Test Images
images contains some images i chose to test on make sure everything looks good.
Tested on: local Fedora laptop, 285 × 65 terminal.
