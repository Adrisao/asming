
; ============================================================
; ASMIMG v2
; constants.inc
;
; Constantes globais do projeto.
; NASM x86-64 / Linux
;
; Este arquivo nao aloca memoria.
; Contem somente definicoes de constantes.
; ============================================================


; ============================================================
; 1. FORMATO DO ARQUIVO
; ============================================================

%define ASMIMG_HEADER_SIZE          3

%define ASMIMG_HEADER_WIDTH         0
%define ASMIMG_HEADER_HEIGHT        1
%define ASMIMG_HEADER_MODE          2

%define ASMIMG_CELL_SIZE            7

; O executavel asming aceita imagens com sufixo .asmg.
%define ASMG_EXTENSION_LENGTH       5

; Offsets dos campos de uma celula

%define CELL_BG_R                   0
%define CELL_BG_G                   1
%define CELL_BG_B                   2
%define CELL_FG_R                   3
%define CELL_FG_G                   4
%define CELL_FG_B                   5
%define CELL_CHARACTER              6

; Dimensoes permitidas

%define IMAGE_MIN_WIDTH             1
%define IMAGE_MAX_WIDTH             255

%define IMAGE_MIN_HEIGHT            1
%define IMAGE_MAX_HEIGHT            255

; Capacidade maxima da imagem

%define MAX_IMAGE_DATA_SIZE         (255 * 255 * ASMIMG_CELL_SIZE)
%define MAX_IMAGE_FILE_SIZE         (ASMIMG_HEADER_SIZE + MAX_IMAGE_DATA_SIZE)

; Resultado:
; MAX_IMAGE_DATA_SIZE = 455175
; MAX_IMAGE_FILE_SIZE = 455178


; ============================================================
; 2. FILTROS
; ============================================================

%define FILTER_STANDARD             0
%define FILTER_256_COLORS           1
%define FILTER_GRAYSCALE            2
%define FILTER_NEGATIVE             3
%define FILTER_NO_COLOR             4

%define FILTER_MIN                  FILTER_STANDARD
%define FILTER_MAX                  FILTER_NO_COLOR

; Modo inicial

%define FILTER_DEFAULT              FILTER_STANDARD


; ============================================================
; 3. RGB
; ============================================================

%define RGB_CHANNEL_MIN             0
%define RGB_CHANNEL_MAX             255

; Representacao RGB empacotada:
; 0x00RRGGBB

%define RGB_RED_SHIFT               16
%define RGB_GREEN_SHIFT             8
%define RGB_BLUE_SHIFT              0

; Valor utilizado para invalidar o cache de cores

%define RGB_CACHE_INVALID           0xFFFFFFFF


; ============================================================
; 4. PALETA 256 COLORS
; ============================================================

%define PALETTE_256_MIN_INDEX       16
%define PALETTE_256_MAX_INDEX       255

%define PALETTE_CUBE_START          16
%define PALETTE_CUBE_END            231

%define PALETTE_GRAY_START          232
%define PALETTE_GRAY_END            255

%define PALETTE_CUBE_LEVELS         6
%define PALETTE_GRAY_LEVELS         24

%define PALETTE_GRAY_BASE           8
%define PALETTE_GRAY_STEP           10

; Niveis RGB do cubo:
; 0, 95, 135, 175, 215, 255
;
; Os valores individuais serao definidos em uma tabela
; no modulo Filter ou em seu arquivo de dados.


; ============================================================
; 5. GRAYSCALE
; ============================================================

%define GRAY_RED_WEIGHT             77
%define GRAY_GREEN_WEIGHT           150
%define GRAY_BLUE_WEIGHT            29

%define GRAY_SHIFT                  8


; ============================================================
; 6. CARACTERES
; ============================================================

%define ASCII_PRINTABLE_MIN         0x20
%define ASCII_PRINTABLE_MAX         0x7E

%define ASCII_SPACE                 0x20
%define ASCII_NEWLINE               0x0A

%define ASCII_ZERO                  0x30
%define ASCII_NINE                  0x39

%define INPUT_CHAR_STANDARD         '0'
%define INPUT_CHAR_256              '1'
%define INPUT_CHAR_GRAYSCALE        '2'
%define INPUT_CHAR_NEGATIVE         '3'
%define INPUT_CHAR_NO_COLOR         '4'

%define INPUT_CHAR_QUIT_UPPER       'Q'
%define INPUT_CHAR_QUIT_LOWER       'q'

%define INPUT_ACTION_FILTER         0
%define INPUT_ACTION_QUIT           1


; ============================================================
; 7. BUFFER
; ============================================================

%define BUFFER_MAX_CELL_BYTES       39

; 255 celulas * 39 bytes
%define BUFFER_MAX_LINE_DATA        (255 * BUFFER_MAX_CELL_BYTES)

; Espaco para newline
%define BUFFER_NEWLINE_SIZE         1

; ESC[0m possui 4 bytes
%define BUFFER_RESET_SIZE           4

; Capacidade total:
; linha maxima + newline + reset ANSI

%define BUFFER_CAPACITY             (BUFFER_MAX_LINE_DATA + BUFFER_NEWLINE_SIZE + BUFFER_RESET_SIZE)

; Resultado: 9950 bytes

; Sequencias ANSI de cores possuem no maximo 19 bytes
%define ANSI_MAX_COLOR_SEQUENCE     19


; ============================================================
; 8. CACHE DE CORES
; ============================================================

%define BUFFER_COLORS_DISABLED      0
%define BUFFER_COLORS_ENABLED       1

; Estado inicial do cache

%define BUFFER_CACHE_INVALID        RGB_CACHE_INVALID


; ============================================================
; 9. SEQUENCIAS ANSI
; ============================================================

; Reset de atributos
%define ANSI_RESET                  0x1B, '[', '0', 'm'

; Limpar tela
%define ANSI_CLEAR_SCREEN           0x1B, '[', '2', 'J'

; Posicionar cursor no inicio
%define ANSI_CURSOR_HOME            0x1B, '[', 'H'

; Background True Color
; ESC[48;2;R;G;Bm

; Foreground True Color
; ESC[38;2;R;G;Bm


; ============================================================
; 10. TERMINAL
; ============================================================

; ioctl

%define TIOCGWINSZ                  0x5413

; Indicadores de True Color
; A verificacao sera realizada pelo modulo responsavel.
; COLORTERM e TERM sao variaveis de ambiente.


; ============================================================
; 11. ENTRADA DO USUARIO
; ============================================================

%define INPUT_BUFFER_SIZE           16

%define INPUT_MAX_COMMAND_LENGTH    1

; Quantidade maxima de bytes que podem ser armazenados
; na entrada, incluindo newline quando presente.


; ============================================================
; 12. FILE DESCRIPTORS
; ============================================================

%define STDIN_FILENO                0
%define STDOUT_FILENO               1
%define STDERR_FILENO               2


; ============================================================
; 13. SYSCALLS LINUX x86-64
; ============================================================

%define SYS_READ                    0
%define SYS_WRITE                   1
%define SYS_OPEN                    2
%define SYS_CLOSE                   3
%define SYS_FSTAT                   5
%define SYS_IOCTL                   16
%define SYS_EXIT                    60


; ============================================================
; 14. FLAGS DE ARQUIVO
; ============================================================

%define O_RDONLY                    0


; ============================================================
; 15. CODIGOS DE ERRO DO ASMIMG
; ============================================================

%define ASMIMG_SUCCESS              0

%define ASMIMG_ERROR_ARGUMENT       1
%define ASMIMG_ERROR_FILE           2
%define ASMIMG_ERROR_INVALID_IMAGE  3
%define ASMIMG_ERROR_CAPACITY       4
%define ASMIMG_ERROR_TERMINAL       5
%define ASMIMG_ERROR_WRITE          6


; ============================================================
; 16. ERROS DE SYSCALL
; ============================================================

%define EINTR                       4
%define EAGAIN                      11

; Retornos negativos das syscalls:
%define SYS_ERROR_EINTR             -EINTR
%define SYS_ERROR_EAGAIN            -EAGAIN


; ============================================================
; 17. ESTADOS DO PROGRAMA
; ============================================================

%define PROGRAM_RUNNING             1
%define PROGRAM_EXITING             0


; ============================================================
; FIM DE constants.inc
; ============================================================
