; consts.inc - constants shared by the termpaint NASM files.

%ifndef CONSTS_INC
%define CONSTS_INC

; --- standard file descriptors
STDIN           equ 0
STDOUT          equ 1
STDERR          equ 2

; --- .tpr file format
; [0] 4-byte magic "TPR2"  [4] u32 width  [8] u32 height  [12] pixels, RGBA
TPR_MAGIC       equ 'TPR2'  ; as one little-endian dword: 0x32525054
TPR_OFF_WIDTH   equ 4       ; u32 width in pixels
TPR_OFF_HEIGHT  equ 8       ; u32 height in pixels
TPR_HEADER_SIZE equ 12      ; pixel data starts here
BYTES_PER_PIXEL equ 4       ; R, G, B, A -> one pixel loads as one dword

; --- rendering
RAMP_LEN        equ 9       ; length of the symbol ramp ".:-=+*#%@" (lives in .data)
ALPHA_CUTOFF    equ 128     ; block alpha below this -> background, print a space
HIST_SIZE       equ 256     ; one counter per strength value 0-255
TIP_COLS        equ 120     ; terminal narrower than this -> show the zoom tip
TIP_ROWS        equ 40      ; terminal shorter than this  -> show the zoom tip

; --- fallbacks
DEFAULT_COLS    equ 80      ; terminal size when ioctl fails (output piped)
DEFAULT_ROWS    equ 24
DEFAULT_CHAR_W  equ 1       ; character shape when the pixel size is unknown:
DEFAULT_CHAR_H  equ 2       ;   assume 2x taller than wide

; --- terminal size: ioctl(fd, TIOCGWINSZ, &winsize)
TIOCGWINSZ      equ 0x5413
WS_ROW          equ 0       ; struct winsize: four u16 values
WS_COL          equ 2
WS_XPIXEL       equ 4       ; width in pixels  (0 if the terminal doesn't say)
WS_YPIXEL       equ 6       ; height in pixels (0 if the terminal doesn't say)
WINSIZE_SIZE    equ 8

; --- ESC[16t query: terminal settings + poll
TCGETS          equ 0x5401  ; ioctl: read terminal settings into struct termios
TCSETS          equ 0x5402  ; ioctl: apply terminal settings now
TERMIOS_LFLAG   equ 12      ; offset of c_lflag (u32) in struct termios
TERMIOS_SIZE    equ 36      ; kernel struct termios: 4 x u32, c_line, c_cc[19]
ICANON          equ 2       ; c_lflag bit: line mode (wait for Enter) -> clear it
ECHO            equ 8       ; c_lflag bit: echo typed bytes           -> clear it
POLLIN          equ 1       ; pollfd.events: data is ready to read
POLL_TIMEOUT_MS equ 100     ; (py) give up on the reply after 100 ms of silence
QUERY_REPLY_MAX equ 32      ; (py) longest reply we read

; --- open() flags
O_RDONLY        equ 0       ; open the .tpr for reading
O_RDWR          equ 2       ; open /dev/tty to write the query and read the reply
O_NOCTTY        equ 256     ; don't make /dev/tty our controlling terminal

; --- fstat + mmap: map the .tpr into memory
STAT_SIZE       equ 144     ; sizeof(struct stat)
STAT_ST_SIZE    equ 48      ; offset of st_size (u64 file size) in struct stat
PROT_READ       equ 1       ; mapped memory is read-only
MAP_PRIVATE     equ 2       ; private mapping, never written back

; --- extra values the full program needs
PROT_WRITE      equ 2       ; mapped memory is writable (blocks, out_buf)
MAP_ANONYMOUS   equ 0x20    ; memory not backed by a file (mmap as malloc)
EINTR           equ 4       ; errno: syscall interrupted by a signal -> retry
EIO             equ 5       ; errno: I/O error
EINVAL          equ 22      ; errno: invalid argument (bad .tpr file)
BLOCK_MAX_BYTES equ 20      ; longest text for one block: ESC[38;2;255;255;255m + symbol = 20
LINE_END_BYTES  equ 5       ; ESC[0m + newline

%endif