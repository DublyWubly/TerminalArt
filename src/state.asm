; state.asm - shared variables used across the termpaint NASM files.

%include "consts.inc" ; we need this for darker instead of hardcoding

section .bss

; --- the image (filled by load_tpr in tpr.asm) 
global img_w, img_h, pixels, map_ptr, map_size
img_w:      resd 1                  ; image width in pixels
img_h:      resd 1                  ; image height in pixels
pixels:     resq 1                  ; pointer to the first pixel = map_ptr + TPR_HEADER_SIZE
map_ptr:    resq 1                  ; start of the mmap'd .tpr file
map_size:   resq 1                  ; size of the mmap'd .tpr file in bytes

; --- the terminal (filled by term_size / query_cell in term.asm) 
global cols, rows, xpix, ypix, char_w, char_h
cols:       resd 1                  ; terminal width in characters
rows:       resd 1                  ; terminal height in characters
xpix:       resd 1                  ; terminal width in pixels, 0 if unknown
ypix:       resd 1                  ; terminal height in pixels, 0 if unknown
char_w:     resd 1                  ; one character's width  (pixels, or 1)
char_h:     resd 1                  ; one character's height (pixels, or 2)

; --- the grid (filled by cell_grid in grid.asm) 
global out_cols, out_rows
out_cols:   resd 1                  ; art width in characters
out_rows:   resd 1                  ; art height in characters

; --- rendering (filled by render.asm / sample.asm) 
global blocks, darker, total, out_buf
blocks:     resq 1                  ; pointer: one packed color per block,
                                    ;   R | G<<8 | B<<16 | A<<24 
darker:     resd HIST_SIZE          ; darker[s] = visible blocks weaker than s
total:      resd 1                  ; number of visible blocks
out_buf:    resq 1                  ; pointer: the finished picture text
