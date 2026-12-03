; ============================================================
; ASMIMG v2 — Filter
; Transformacoes puras de uma celula IMAGE_CELL (7 bytes).
; Nao altera a entrada nem acessa I/O.
; ============================================================

%include "include/constants.inc"

default rel

%macro CHECK_CELL_POINTERS 1
    test rdi, rdi
    jz %1
    test rsi, rsi
    jz %1
%endmacro

%macro COPY_CELL_BYTES 0
    mov eax, [rdi]
    mov [rsi], eax
    mov ax, [rdi + 4]
    mov [rsi + 4], ax
    mov al, [rdi + 6]
    mov [rsi + 6], al
%endmacro

%macro GRAYSCALE_RGB 2
    movzx eax, byte [%1 + 0]
    imul eax, GRAY_RED_WEIGHT
    movzx ecx, byte [%1 + 1]
    imul ecx, GRAY_GREEN_WEIGHT
    add eax, ecx
    movzx ecx, byte [%1 + 2]
    imul ecx, GRAY_BLUE_WEIGHT
    add eax, ecx
    shr eax, GRAY_SHIFT
    mov [%2 + 0], al
    mov [%2 + 1], al
    mov [%2 + 2], al
%endmacro

%macro LEVEL_TO_RGB 1
    test %1, %1
    jz %%level_zero
    imul %1, 40
    add %1, 55
    jmp %%level_done
%%level_zero:
    xor %1, %1
%%level_done:
%endmacro

section .text

global filter_cell
; Entrada: RDI=celula original, RSI=FILTER_ID, RDX=saida.
; Retorno: status da funcao individual ou ASMIMG_ERROR_ARGUMENT.
filter_cell:
    test rdi, rdi
    jz .dispatch_bad_argument
    test rdx, rdx
    jz .dispatch_bad_argument
    cmp esi, FILTER_MIN
    jb .dispatch_bad_argument
    cmp esi, FILTER_MAX
    ja .dispatch_bad_argument

    push rbp
    mov rbp, rsp
    sub rsp, 32
    mov [rbp - 8], rdi
    mov [rbp - 16], esi
    mov [rbp - 24], rdx

    mov rdi, [rbp - 8]
    mov rsi, [rbp - 24]
    mov eax, [rbp - 16]
    cmp eax, FILTER_STANDARD
    je .dispatch_standard
    cmp eax, FILTER_256_COLORS
    je .dispatch_256
    cmp eax, FILTER_GRAYSCALE
    je .dispatch_grayscale
    cmp eax, FILTER_NEGATIVE
    je .dispatch_negative
    ; O intervalo ja foi validado; o unico modo restante e No Color.
    call filter_no_color
    jmp .dispatch_return

.dispatch_standard:
    call filter_standard
    jmp .dispatch_return
.dispatch_256:
    call filter_256
    jmp .dispatch_return
.dispatch_grayscale:
    call filter_grayscale
    jmp .dispatch_return
.dispatch_negative:
    call filter_negative

.dispatch_return:
    leave
    ret

.dispatch_bad_argument:
    mov eax, ASMIMG_ERROR_ARGUMENT
    ret

global filter_standard
; Entrada: RDI=celula de entrada, RSI=celula de saida.
; Retorno: EAX=ASMIMG_SUCCESS ou ASMIMG_ERROR_ARGUMENT.
filter_standard:
    CHECK_CELL_POINTERS .bad_argument
    COPY_CELL_BYTES
    xor eax, eax
    ret
.bad_argument:
    mov eax, ASMIMG_ERROR_ARGUMENT
    ret

global filter_no_color
; No Color preserva os sete bytes; o Buffer omite os codigos ANSI.
filter_no_color:
    CHECK_CELL_POINTERS .bad_argument
    COPY_CELL_BYTES
    xor eax, eax
    ret
.bad_argument:
    mov eax, ASMIMG_ERROR_ARGUMENT
    ret

global filter_grayscale
; Aplica Y=(77R + 150G + 29B)>>8 separadamente a BG e FG.
filter_grayscale:
    CHECK_CELL_POINTERS .bad_argument
    GRAYSCALE_RGB rdi, rsi
    GRAYSCALE_RGB rdi + 3, rsi + 3
    mov al, [rdi + 6]
    mov [rsi + 6], al
    xor eax, eax
    ret
.bad_argument:
    mov eax, ASMIMG_ERROR_ARGUMENT
    ret

global filter_negative
; Inverte individualmente os seis canais RGB e preserva o caractere.
filter_negative:
    CHECK_CELL_POINTERS .bad_argument
    mov al, 255
    sub al, [rdi + 0]
    mov [rsi + 0], al
    mov al, 255
    sub al, [rdi + 1]
    mov [rsi + 1], al
    mov al, 255
    sub al, [rdi + 2]
    mov [rsi + 2], al
    mov al, 255
    sub al, [rdi + 3]
    mov [rsi + 3], al
    mov al, 255
    sub al, [rdi + 4]
    mov [rsi + 4], al
    mov al, 255
    sub al, [rdi + 5]
    mov [rsi + 5], al
    mov al, [rdi + 6]
    mov [rsi + 6], al
    xor eax, eax
    ret
.bad_argument:
    mov eax, ASMIMG_ERROR_ARGUMENT
    ret

global filter_256
; Quantiza BG e FG separadamente para o candidato xterm 16..255 mais
; proximo. Usa distancia RGB euclidiana ao quadrado; empate preserva o
; primeiro indice percorrido (o menor indice da paleta).
filter_256:
    CHECK_CELL_POINTERS .bad_argument
    push rbp
    mov rbp, rsp
    sub rsp, 32
    mov [rbp - 8], rdi
    mov [rbp - 16], rsi

    mov rdi, [rbp - 8]
    movzx edi, byte [rdi + 0]
    mov rsi, [rbp - 8]
    movzx esi, byte [rsi + 1]
    mov rdx, [rbp - 8]
    movzx edx, byte [rdx + 2]
    call filter_256_nearest_rgb
    mov [rbp - 24], eax
    mov rsi, [rbp - 16]
    mov eax, [rbp - 24]
    shr eax, 16
    mov [rsi + 0], al
    mov eax, [rbp - 24]
    shr eax, 8
    mov [rsi + 1], al
    mov eax, [rbp - 24]
    mov [rsi + 2], al

    mov rdi, [rbp - 8]
    movzx edi, byte [rdi + 3]
    mov rsi, [rbp - 8]
    movzx esi, byte [rsi + 4]
    mov rdx, [rbp - 8]
    movzx edx, byte [rdx + 5]
    call filter_256_nearest_rgb
    mov [rbp - 24], eax
    mov rsi, [rbp - 16]
    mov eax, [rbp - 24]
    shr eax, 16
    mov [rsi + 3], al
    mov eax, [rbp - 24]
    shr eax, 8
    mov [rsi + 4], al
    mov eax, [rbp - 24]
    mov [rsi + 5], al

    mov rdi, [rbp - 8]
    mov rsi, [rbp - 16]
    mov al, [rdi + 6]
    mov [rsi + 6], al
    xor eax, eax
    leave
    ret

.bad_argument:
    mov eax, ASMIMG_ERROR_ARGUMENT
    ret

; Privada: entrada RDI=R, RSI=G, RDX=B; retorno EAX=0x00RRGGBB.
; Percorre indices crescentes; atualizar apenas para distancia menor
; garante o desempate pelo menor indice.
filter_256_nearest_rgb:
    push rbp
    mov rbp, rsp
    sub rsp, 64
    mov [rbp - 4], edi             ; RGB original
    mov [rbp - 8], esi
    mov [rbp - 12], edx
    mov dword [rbp - 16], 0xFFFFFFFF ; menor distancia encontrada
    mov dword [rbp - 20], 0          ; RGB resultado empacotado
    mov dword [rbp - 24], PALETTE_256_MIN_INDEX

.candidate_loop:
    mov eax, [rbp - 24]
    cmp eax, PALETTE_256_MAX_INDEX + 1
    jae .candidate_done
    cmp eax, PALETTE_GRAY_START
    jae .gray_candidate

    ; Indice do cubo: 16 + 36*Rlevel + 6*Glevel + Blevel.
    sub eax, PALETTE_CUBE_START
    xor edx, edx
    mov ecx, 36
    div ecx
    mov [rbp - 40], edx           ; resto para G/B
    LEVEL_TO_RGB eax
    mov [rbp - 28], eax           ; candidato R

    mov eax, [rbp - 40]
    xor edx, edx
    mov ecx, 6
    div ecx
    mov [rbp - 40], edx           ; Blevel
    LEVEL_TO_RGB eax
    mov [rbp - 32], eax           ; candidato G
    mov eax, [rbp - 40]
    LEVEL_TO_RGB eax
    mov [rbp - 36], eax           ; candidato B
    jmp .measure_distance

.gray_candidate:
    sub eax, PALETTE_GRAY_START
    imul eax, PALETTE_GRAY_STEP
    add eax, PALETTE_GRAY_BASE
    mov [rbp - 28], eax
    mov [rbp - 32], eax
    mov [rbp - 36], eax

.measure_distance:
    ; Soma dos quadrados (Rentrada-Rcand)^2 + ...; maximo 195075.
    mov eax, [rbp - 28]
    sub eax, [rbp - 4]
    cdq
    xor eax, edx
    sub eax, edx
    imul eax, eax
    mov ecx, eax

    mov eax, [rbp - 32]
    sub eax, [rbp - 8]
    cdq
    xor eax, edx
    sub eax, edx
    imul eax, eax
    add ecx, eax

    mov eax, [rbp - 36]
    sub eax, [rbp - 12]
    cdq
    xor eax, edx
    sub eax, edx
    imul eax, eax
    add ecx, eax

    cmp ecx, [rbp - 16]
    jae .next_candidate
    mov [rbp - 16], ecx
    mov eax, [rbp - 28]
    shl eax, 16
    mov edx, [rbp - 32]
    shl edx, 8
    or eax, edx
    or eax, [rbp - 36]
    mov [rbp - 20], eax

.next_candidate:
    inc dword [rbp - 24]
    jmp .candidate_loop

.candidate_done:
    mov eax, [rbp - 20]
    leave
    ret
