
; ============================================================
; ASMIMG v2
; structures.inc
;
; Definicoes das estruturas de dados do projeto.
; NASM x86-64 / Linux
;
; Este arquivo define layouts, mas NAO aloca memoria.
; A alocacao sera feita nos modulos responsaveis.
; ============================================================


; ============================================================
; IMAGE_CONTEXT
;
; Armazena os metadados e os limites dos dados da imagem.
;
; data  : ponteiro para o primeiro byte dos pixels.
; end   : ponteiro para o byte imediatamente apos a imagem.
; width : largura da imagem (1-255).
; height: altura da imagem (1-255).
;
; O campo Mode do arquivo nao e armazenado, pois e reservado.
; ============================================================

struc IMAGE_CONTEXT

    .data:
        resq 1              ; +0  - inicio dos dados

    .end:
        resq 1              ; +8  - fim dos dados (exclusive)

    .width:
        resb 1              ; +16 - largura

    .height:
        resb 1              ; +17 - altura

    .padding:
        resb 6              ; +18 - alinhamento para 8 bytes

endstruc


; ============================================================
; IMAGE_CELL
;
; Representa uma celula do arquivo ASMIMG.
;
; Cada celula ocupa exatamente 7 bytes.
; Os canais RGB possuem valores de 0 a 255.
; Character contem um byte ASCII.
; ============================================================

struc IMAGE_CELL

    .bg_r:
        resb 1              ; +0

    .bg_g:
        resb 1              ; +1

    .bg_b:
        resb 1              ; +2

    .fg_r:
        resb 1              ; +3

    .fg_g:
        resb 1              ; +4

    .fg_b:
        resb 1              ; +5

    .character:
        resb 1              ; +6

endstruc


; ============================================================
; TERMINAL_CONTEXT
;
; Armazena as informacoes obtidas do terminal.
;
; columns : quantidade de colunas.
; rows    : quantidade de linhas.
; truecolor: 1 se o suporte for identificado, 0 caso contrario.
; ============================================================

struc TERMINAL_CONTEXT

    .columns:
        resw 1              ; +0

    .rows:
        resw 1              ; +2

    .truecolor:
        resb 1              ; +4

    .padding:
        resb 3              ; +5 - alinhamento para 8 bytes

endstruc


; ============================================================
; BUFFER_CONTEXT
;
; Armazena o estado do Buffer Maker.
;
; base          : inicio do buffer de saida.
; ptr           : posicao atual de escrita.
; capacity      : capacidade total em bytes.
; current_bg    : ultima cor de background emitida.
; current_fg    : ultima cor de foreground emitida.
; colors_enabled: 1 para cores, 0 para No Color.
;
; current_bg e current_fg utilizam RGB empacotado:
; 0x00RRGGBB
;
; Valor 0xFFFFFFFF representa cache invalido.
; ============================================================

struc BUFFER_CONTEXT

    .base:
        resq 1              ; +0  - inicio do buffer

    .ptr:
        resq 1              ; +8  - ponteiro de escrita

    .capacity:
        resq 1              ; +16 - capacidade total

    .current_bg:
        resd 1              ; +24 - background em cache

    .current_fg:
        resd 1              ; +28 - foreground em cache

    .colors_enabled:
        resb 1              ; +32 - cores habilitadas?

    .padding:
        resb 7              ; +33 - alinhamento para 8 bytes

endstruc


; ============================================================
; FILTER_CELL
;
; Estrutura temporaria utilizada pelo Filter.
;
; Mantem o mesmo layout de IMAGE_CELL.
; O Filter recebe uma celula original e escreve o resultado
; nesta estrutura, sem modificar a imagem original.
; ============================================================

struc FILTER_CELL

    .bg_r:
        resb 1

    .bg_g:
        resb 1

    .bg_b:
        resb 1

    .fg_r:
        resb 1

    .fg_g:
        resb 1

    .fg_b:
        resb 1

    .character:
        resb 1

endstruc
