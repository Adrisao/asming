; ============================================================
; ASMIMG v2 — Controller
; Percorre a imagem e coordena Filter, Buffer e Printer.
; ============================================================

%include "include/constants.inc"
%include "include/structures.inc"

default rel

section .text
extern filter_cell
extern buffer_begin_frame
extern buffer_make
extern buffer_end_line
extern buffer_end_frame
extern buffer_get_view
extern buffer_reset
extern printer_write

global controller_render

; controller_render(IMAGE_CONTEXT*, filter_id) -> EAX
controller_render:
    test rdi, rdi
    jz .argument_error
    cmp esi, FILTER_MIN
    jb .argument_error
    cmp esi, FILTER_MAX
    ja .argument_error

    push rbp
    mov rbp, rsp
    sub rsp, 96
    mov [rbp - 8], rdi               ; contexto da imagem
    mov [rbp - 16], esi              ; filtro atual

    ; Validar dimensoes e intervalo de dados antes de percorrer.
    mov rax, [rdi + IMAGE_CONTEXT.data]
    mov rdx, [rdi + IMAGE_CONTEXT.end]
    test rax, rax
    jz .invalid_image
    cmp rdx, rax
    jbe .invalid_image
    mov [rbp - 24], rax              ; ponteiro de leitura
    mov [rbp - 32], rdx              ; fim exclusivo

    movzx eax, byte [rdi + IMAGE_CONTEXT.width]
    test eax, eax
    jz .invalid_image
    mov [rbp - 40], eax              ; largura
    movzx ecx, byte [rdi + IMAGE_CONTEXT.height]
    test ecx, ecx
    jz .invalid_image

    ; Verifica que data/end descrevem exatamente width*height celulas.
    imul rax, rcx
    imul rax, ASMIMG_CELL_SIZE
    mov rdx, [rbp - 32]
    sub rdx, [rbp - 24]
    cmp rdx, rax
    jne .invalid_image

    mov dword [rbp - 44], 0          ; celulas processadas nesta linha
    cmp dword [rbp - 16], FILTER_NO_COLOR
    je .begin_no_color
    mov edi, BUFFER_COLORS_ENABLED
    jmp .begin_frame
.begin_no_color:
    mov edi, BUFFER_COLORS_DISABLED
.begin_frame:
    call buffer_begin_frame
    test eax, eax
    jnz .return

.cell_loop:
    mov rax, [rbp - 24]
    cmp rax, [rbp - 32]
    jae .invalid_image

    ; Copia os sete campos por offsets fixos; nao percorre com subloop.
    movzx ecx, byte [rax + CELL_BG_R]
    mov [rbp - 64], cl
    movzx ecx, byte [rax + CELL_BG_G]
    mov [rbp - 63], cl
    movzx ecx, byte [rax + CELL_BG_B]
    mov [rbp - 62], cl
    movzx ecx, byte [rax + CELL_FG_R]
    mov [rbp - 61], cl
    movzx ecx, byte [rax + CELL_FG_G]
    mov [rbp - 60], cl
    movzx ecx, byte [rax + CELL_FG_B]
    mov [rbp - 59], cl
    movzx ecx, byte [rax + CELL_CHARACTER]
    mov [rbp - 58], cl

    lea rdi, [rbp - 64]
    mov esi, [rbp - 16]
    lea rdx, [rbp - 80]
    call filter_cell
    test eax, eax
    jnz .return

    ; Sanitiza somente a copia transformada, preservando o arquivo.
    movzx eax, byte [rbp - 80 + CELL_CHARACTER]
    cmp eax, ASCII_PRINTABLE_MIN
    jb .replace_character
    cmp eax, ASCII_PRINTABLE_MAX
    jbe .make_cell
.replace_character:
    mov byte [rbp - 80 + CELL_CHARACTER], ASCII_SPACE

.make_cell:
    lea rdi, [rbp - 80]
    call buffer_make
    test eax, eax
    jnz .return

    add qword [rbp - 24], ASMIMG_CELL_SIZE
    inc dword [rbp - 44]
    mov eax, [rbp - 44]
    cmp eax, [rbp - 40]
    jne .cell_loop

    ; Linha completa: sempre acrescenta LF.
    call buffer_end_line
    test eax, eax
    jnz .return
    mov dword [rbp - 44], 0

    mov rax, [rbp - 24]
    cmp rax, [rbp - 32]
    je .last_line
    ja .invalid_image

    ; Linhas intermediarias sao impressas e o buffer e reutilizado.
    lea rdi, [rbp - 88]
    lea rsi, [rbp - 96]
    call buffer_get_view
    test eax, eax
    jnz .return
    mov rdi, [rbp - 88]
    mov rsi, [rbp - 96]
    call printer_write
    test eax, eax
    jnz .return
    call buffer_reset
    test eax, eax
    jnz .return
    jmp .cell_loop

.last_line:
    call buffer_end_frame
    test eax, eax
    jnz .return
    lea rdi, [rbp - 88]
    lea rsi, [rbp - 96]
    call buffer_get_view
    test eax, eax
    jnz .return
    mov rdi, [rbp - 88]
    mov rsi, [rbp - 96]
    call printer_write
    jmp .return

.invalid_image:
    mov eax, ASMIMG_ERROR_INVALID_IMAGE
.return:
    leave
    ret

.argument_error:
    mov eax, ASMIMG_ERROR_ARGUMENT
    ret
