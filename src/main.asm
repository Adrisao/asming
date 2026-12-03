; ============================================================
; ASMIMG v2 — Main
; NASM x86-64 / Linux, sem libc
;
; O Main e dono dos contextos globais do programa, da entrada
; do usuario e do estado do ciclo interativo.
; ============================================================

%include "include/constants.inc"
%include "include/structures.inc"

default rel

section .bss
alignb 8

; Contextos compartilhados com Image Loader e verificacao de terminal.
global main_image_context
main_image_context:
    resb IMAGE_CONTEXT_size

global main_terminal_context
main_terminal_context:
    resb TERMINAL_CONTEXT_size

; Estado persistente do ciclo principal.
global main_active_filter
main_active_filter:
    resb 1

global main_exit_code
main_exit_code:
    resd 1

global main_terminal_dirty
main_terminal_dirty:
    resb 1

global main_terminal_failure_kind
main_terminal_failure_kind:
    resb 1

alignb 8
main_environment:
    resq 1

main_winsize:
    resb 8

main_terminal_required_columns:
    resw 1
main_terminal_required_rows:
    resw 1

; Estado da leitura e validacao do comando atual.
global main_input_buffer
main_input_buffer:
    resb INPUT_BUFFER_SIZE

alignb 8
global main_input_length
main_input_length:
    resq 1

global main_input_filter
main_input_filter:
    resb 1

global main_input_action
main_input_action:
    resb 1

section .rodata
main_help_text:
    db "asming - visualizador de imagens ASMIMG v2", 10
    db "Uso:", 10
    db "  asming -h", 10
    db "  asming arquivo.asmg", 10
    db 10
    db "O arquivo deve ter cabecalho de 3 bytes e exatamente", 10
    db "3 + largura * altura * 7 bytes.", 10
    db "Filtros: 0 Standard, 1 256 Colors, 2 Grayscale,", 10
    db "3 Negative, 4 No Color; Q encerra.", 10
main_help_text_end:

main_usage_error:
    db "Uso: asming -h | asming arquivo.asmg", 10
main_usage_error_end:

main_extension_error:
    db "Erro: o arquivo deve ter extensao .asmg.", 10
main_extension_error_end:

main_file_error:
    db "Erro: nao foi possivel abrir ou ler o arquivo.", 10
main_file_error_end:

main_capacity_error:
    db "Erro: o arquivo excede a capacidade maxima de imagem.", 10
main_capacity_error_end:

main_invalid_image_error:
    db "Erro: arquivo .asmg invalido ou tamanho inconsistente.", 10
main_invalid_image_error_end:

main_prompt:
    db "Filtro [0-4/Q]: "
main_prompt_end:

main_invalid_input_text:
    db "Entrada invalida. Digite 0-4 ou Q.", 10
main_invalid_input_text_end:

main_long_input_text:
    db "Linha longa demais; digite apenas um comando.", 10
main_long_input_text_end:

main_input_error_text:
    db "Erro ao ler a entrada do terminal.", 10
main_input_error_text_end:

main_terminal_io_error_text:
    db "Erro: nao foi possivel consultar as dimensoes do terminal.", 10
main_terminal_io_error_text_end:

main_terminal_size_error_prefix:
    db "Erro: terminal minimo "
main_terminal_size_error_prefix_end:
main_terminal_size_error_middle:
    db " colunas x "
main_terminal_size_error_middle_end:
main_terminal_size_error_suffix:
    db " linhas (imagem e prompt).", 10
main_terminal_size_error_suffix_end:

main_terminal_color_error_text:
    db "Erro: True Color nao identificado. Use COLORTERM=truecolor/24bit ou TERM com truecolor/-direct.", 10
main_terminal_color_error_text_end:

main_clear_sequence:
    db 0x1B, '[', '2', 'J', 0x1B, '[', 'H'
main_clear_sequence_end:

main_reset_sequence:
    db 0x1B, '[', '0', 'm'

main_colorterm_truecolor:
    db "COLORTERM=truecolor", 0
main_colorterm_24bit:
    db "COLORTERM=24bit", 0
main_term_prefix:
    db "TERM=", 0
main_truecolor_word:
    db "truecolor", 0
main_direct_word:
    db "-direct", 0

main_generic_error:
    db "Erro: falha ao processar a imagem.", 10
main_generic_error_end:

section .text

extern main_run
extern image_load
extern printer_write
extern controller_render

global _start
_start:
    ; O programa aceita exatamente uma opcao/operando: argc inclui argv[0].
    cmp qword [rsp], 2
    jne .invalid_arguments

    ; envp comeca depois de argc, argv[0..argc-1] e seu terminador NUL.
    mov rax, [rsp]
    lea rdx, [rsp + rax*8 + 16]
    mov [rel main_environment], rdx

    mov rdi, [rsp + 16]

    ; _start nao tem caller. Alinhar a stack para a chamada ABI.
    and rsp, -16
    call main_run

    ; main_run retorna um codigo ASMIMG em EAX.
    mov edi, eax
    mov eax, SYS_EXIT
    syscall
    ud2

.invalid_arguments:
    and rsp, -16
    call main_print_usage_error
    mov edi, ASMIMG_ERROR_ARGUMENT
    mov eax, SYS_EXIT
    syscall
    ud2

; main_run recebe o unico argumento, que pode ser -h ou um caminho .asmg.
global main_run
main_run:
    push rbp
    mov rbp, rsp
    sub rsp, 32
    mov [rbp - 8], rdi
    mov dword [rbp - 16], ASMIMG_SUCCESS

    ; Ajuda e reconhecida somente como argumento completo "-h".
    cmp byte [rdi], '-'
    jne .check_extension
    cmp byte [rdi + 1], 'h'
    jne .check_extension
    cmp byte [rdi + 2], 0
    jne .check_extension
    lea rdi, [rel main_help_text]
    mov esi, main_help_text_end - main_help_text
    call printer_write
    mov [rbp - 16], eax
    jmp .shutdown

.check_extension:
    mov rdi, [rbp - 8]
    call main_validate_extension
    test eax, eax
    jnz .extension_error

    mov rdi, [rbp - 8]
    lea rsi, [rel main_image_context]
    call image_load
    test eax, eax
    jnz .report_load_error

    lea rdi, [rel main_image_context]
    lea rsi, [rel main_terminal_context]
    call main_check_terminal
    test eax, eax
    jnz .terminal_error

    mov byte [rel main_active_filter], FILTER_DEFAULT
    mov byte [rel main_terminal_dirty], 0

.render_loop:
    call main_clear_screen
    test eax, eax
    jnz .set_error_and_shutdown

    cmp byte [rel main_active_filter], FILTER_NO_COLOR
    je .render_no_color
    mov byte [rel main_terminal_dirty], 1
    jmp .render
.render_no_color:
    mov byte [rel main_terminal_dirty], 0
.render:
    lea rdi, [rel main_image_context]
    movzx esi, byte [rel main_active_filter]
    call controller_render
    test eax, eax
    jnz .set_error_and_shutdown
    ; Controller terminou o frame colorido com ESC[0m.
    mov byte [rel main_terminal_dirty], 0

.read_prompt:
    lea rdi, [rel main_prompt]
    mov esi, main_prompt_end - main_prompt
    call printer_write
    test eax, eax
    jnz .set_error_and_shutdown

    lea rdi, [rel main_input_buffer]
    mov esi, INPUT_BUFFER_SIZE
    lea rdx, [rel main_input_length]
    call main_read_input
    cmp eax, 0
    je .validate_input
    cmp eax, 1
    je .normal_shutdown
    cmp eax, 3
    je .input_too_long

    lea rdi, [rel main_input_error_text]
    mov esi, main_input_error_text_end - main_input_error_text
    call printer_write
    mov dword [rbp - 16], ASMIMG_ERROR_TERMINAL
    jmp .shutdown

.input_too_long:
    lea rdi, [rel main_long_input_text]
    mov esi, main_long_input_text_end - main_long_input_text
    call printer_write
    test eax, eax
    jnz .set_error_and_shutdown
    jmp .read_prompt

.validate_input:
    lea rdi, [rel main_input_buffer]
    mov rsi, [rel main_input_length]
    lea rdx, [rel main_input_filter]
    lea rcx, [rel main_input_action]
    call main_validate_input
    test eax, eax
    jnz .invalid_input
    cmp byte [rel main_input_action], INPUT_ACTION_QUIT
    je .normal_shutdown
    mov al, [rel main_input_filter]
    mov [rel main_active_filter], al
    jmp .render_loop

.invalid_input:
    lea rdi, [rel main_invalid_input_text]
    mov esi, main_invalid_input_text_end - main_invalid_input_text
    call printer_write
    test eax, eax
    jnz .set_error_and_shutdown
    jmp .read_prompt

.normal_shutdown:
    mov dword [rbp - 16], ASMIMG_SUCCESS
    jmp .shutdown

.terminal_error:
    mov [rbp - 16], eax
    call main_print_terminal_error
    jmp .shutdown

.extension_error:
    lea rdi, [rel main_extension_error]
    mov esi, main_extension_error_end - main_extension_error
    call printer_write
    mov dword [rbp - 16], ASMIMG_ERROR_ARGUMENT
    jmp .shutdown

.report_load_error:
    mov [rbp - 16], eax
    cmp eax, ASMIMG_ERROR_INVALID_IMAGE
    je .invalid_image_error
    cmp eax, ASMIMG_ERROR_FILE
    je .file_error
    cmp eax, ASMIMG_ERROR_CAPACITY
    je .capacity_error
    lea rdi, [rel main_generic_error]
    mov esi, main_generic_error_end - main_generic_error
    call printer_write
    jmp .shutdown

.invalid_image_error:
    lea rdi, [rel main_invalid_image_error]
    mov esi, main_invalid_image_error_end - main_invalid_image_error
    call printer_write
    jmp .shutdown
.file_error:
    lea rdi, [rel main_file_error]
    mov esi, main_file_error_end - main_file_error
    call printer_write
    jmp .shutdown
.capacity_error:
    lea rdi, [rel main_capacity_error]
    mov esi, main_capacity_error_end - main_capacity_error
    call printer_write
    jmp .shutdown

.set_error_and_shutdown:
    mov [rbp - 16], eax
.shutdown:
    mov edi, [rbp - 16]
    call main_shutdown
    leave
    ret

; Valida o sufixo .asmg sem modificar a string recebida.
; Retorno: EAX=0 se valido, 1 caso contrario.
main_validate_extension:
    xor ecx, ecx
.scan:
    mov al, [rdi + rcx]
    test al, al
    jz .check_suffix
    inc rcx
    jmp .scan

.check_suffix:
    cmp rcx, ASMG_EXTENSION_LENGTH
    jb .invalid
    sub rcx, ASMG_EXTENSION_LENGTH
    cmp byte [rdi + rcx], '.'
    jne .invalid
    cmp byte [rdi + rcx + 1], 'a'
    jne .invalid
    cmp byte [rdi + rcx + 2], 's'
    jne .invalid
    cmp byte [rdi + rcx + 3], 'm'
    jne .invalid
    cmp byte [rdi + rcx + 4], 'g'
    jne .invalid
    xor eax, eax
    ret
.invalid:
    mov eax, 1
    ret

main_print_usage_error:
    lea rdi, [rel main_usage_error]
    mov esi, main_usage_error_end - main_usage_error
    jmp printer_write

global main_check_terminal
; main_check_terminal(image_context*, terminal_context*) -> EAX
main_check_terminal:
    mov byte [rel main_terminal_failure_kind], 1
    test rdi, rdi
    jz .terminal_error
    test rsi, rsi
    jz .terminal_error
    push rbp
    mov rbp, rsp
    sub rsp, 32
    mov [rbp - 8], rdi
    mov [rbp - 16], rsi

.query_winsize:
    ; struct winsize: rows no offset 0, columns no offset 2.
    mov eax, SYS_IOCTL
    mov edi, STDOUT_FILENO
    mov esi, TIOCGWINSZ
    lea rdx, [rel main_winsize]
    syscall
    test rax, rax
    jns .winsize_received
    cmp rax, SYS_ERROR_EINTR
    je .query_winsize
    jmp .terminal_error_frame
.winsize_received:

    movzx eax, word [rel main_winsize + 2]
    test eax, eax
    jz .terminal_error_frame
    mov rdx, [rbp - 16]
    mov [rdx + TERMINAL_CONTEXT.columns], ax

    movzx eax, word [rel main_winsize + 0]
    test eax, eax
    jz .terminal_error_frame
    mov [rdx + TERMINAL_CONTEXT.rows], ax

    ; Reservar a linha seguinte a imagem para o prompt de comando.
    mov rdx, [rbp - 8]
    movzx eax, byte [rdx + IMAGE_CONTEXT.width]
    mov rdx, [rbp - 16]
    movzx ecx, word [rdx + TERMINAL_CONTEXT.columns]
    mov r8d, eax
    cmp r8d, main_prompt_end - main_prompt
    jae .required_width_ready
    mov r8d, main_prompt_end - main_prompt
.required_width_ready:
    mov [rel main_terminal_required_columns], r8w

    mov rdx, [rbp - 8]
    movzx eax, byte [rdx + IMAGE_CONTEXT.height]
    inc eax
    mov [rel main_terminal_required_rows], ax
    mov rdx, [rbp - 16]
    movzx ecx, word [rdx + TERMINAL_CONTEXT.rows]
    cmp eax, ecx
    ja .dimensions_error

    movzx eax, word [rel main_terminal_required_columns]
    mov rdx, [rbp - 16]
    movzx ecx, word [rdx + TERMINAL_CONTEXT.columns]
    cmp eax, ecx
    ja .dimensions_error

    call main_detect_truecolor
    test eax, eax
    jz .color_error
    mov rdx, [rbp - 16]
    mov byte [rdx + TERMINAL_CONTEXT.truecolor], 1
    mov byte [rel main_terminal_failure_kind], 0
    xor eax, eax
    leave
    ret

.dimensions_error:
    mov byte [rel main_terminal_failure_kind], 2
    jmp .terminal_error_frame
.color_error:
    mov byte [rel main_terminal_failure_kind], 3
.terminal_error_frame:
    leave
.terminal_error:
    mov eax, ASMIMG_ERROR_TERMINAL
    ret

global main_clear_screen
; main_clear_screen() -> EAX
main_clear_screen:
    lea rdi, [rel main_clear_sequence]
    mov esi, main_clear_sequence_end - main_clear_sequence
    jmp printer_write

global main_read_input
; main_read_input(buffer, capacity, &length) -> 0=line, 1=EOF,
; 2=read error/invalid arguments, 3=line too long.
main_read_input:
    test rdi, rdi
    jz .input_error
    test rdx, rdx
    jz .input_error
    test rsi, rsi
    jz .input_error

    push rbp
    mov rbp, rsp
    sub rsp, 48
    mov [rbp - 8], rdi               ; buffer
    mov [rbp - 16], rsi              ; capacity
    mov [rbp - 24], rdx              ; length output
    mov qword [rbp - 32], 0          ; bytes stored
    mov dword [rbp - 36], 0          ; too long
    mov qword [rdx], 0

.read_character:
    mov eax, SYS_READ
    mov edi, STDIN_FILENO
    lea rsi, [rbp - 40]
    mov edx, 1
    syscall
    test rax, rax
    jg .character_received
    je .input_eof
    cmp rax, SYS_ERROR_EINTR
    je .read_character
    jmp .input_error_frame

.character_received:
    mov al, [rbp - 40]
    cmp al, ASCII_NEWLINE
    je .line_finished
    cmp dword [rbp - 36], 0
    jne .read_character           ; descarta ate LF depois de exceder
    mov rcx, [rbp - 32]
    cmp rcx, [rbp - 16]
    jae .mark_too_long
    mov rdx, [rbp - 8]
    mov [rdx + rcx], al
    inc qword [rbp - 32]
    jmp .read_character

.mark_too_long:
    mov dword [rbp - 36], 1
    jmp .read_character

.line_finished:
    cmp dword [rbp - 36], 0
    jne .input_too_long
    mov rdx, [rbp - 24]
    mov rax, [rbp - 32]
    mov [rdx], rax
    xor eax, eax
    leave
    ret

.input_eof:
    cmp dword [rbp - 36], 0
    jne .input_too_long
    mov eax, 1
    leave
    ret

.input_too_long:
    mov eax, 3
    leave
    ret

.input_error_frame:
    mov eax, 2
    leave
    ret
.input_error:
    mov eax, 2
    ret

global main_validate_input
; main_validate_input(line, length, &filter, &action) -> EAX 0/1.
main_validate_input:
    test rdi, rdi
    jz .invalid_command
    test rdx, rdx
    jz .invalid_command
    test rcx, rcx
    jz .invalid_command
    cmp rsi, 1
    jne .invalid_command

    mov al, [rdi]
    cmp al, INPUT_CHAR_STANDARD
    jb .check_quit
    cmp al, INPUT_CHAR_NO_COLOR
    ja .check_quit
    sub al, ASCII_ZERO
    mov [rdx], al
    mov byte [rcx], INPUT_ACTION_FILTER
    xor eax, eax
    ret

.check_quit:
    cmp al, INPUT_CHAR_QUIT_UPPER
    je .quit_command
    cmp al, INPUT_CHAR_QUIT_LOWER
    jne .invalid_command
.quit_command:
    mov byte [rcx], INPUT_ACTION_QUIT
    mov byte [rdx], FILTER_DEFAULT
    xor eax, eax
    ret
.invalid_command:
    mov eax, 1
    ret

global main_shutdown
; main_shutdown(exit_code) -> EAX; _start encerra com SYS_EXIT.
main_shutdown:
    push rbp
    mov rbp, rsp
    sub rsp, 16
    mov [rbp - 4], edi
    cmp byte [rel main_terminal_dirty], 0
    je .shutdown_status
    lea rdi, [rel main_reset_sequence]
    mov esi, 4
    call printer_write
    mov byte [rel main_terminal_dirty], 0
    test eax, eax
    jz .shutdown_status
    cmp dword [rbp - 4], ASMIMG_SUCCESS
    jne .shutdown_status
    mov dword [rbp - 4], ASMIMG_ERROR_WRITE
.shutdown_status:
    mov eax, [rbp - 4]
    leave
    ret

main_print_terminal_error:
    push rbp
    mov rbp, rsp
    sub rsp, 16
    movzx eax, byte [rel main_terminal_failure_kind]
    cmp eax, 2
    je .print_dimensions
    cmp eax, 3
    je .print_color
    lea rdi, [rel main_terminal_io_error_text]
    mov esi, main_terminal_io_error_text_end - main_terminal_io_error_text
    call printer_write
    jmp .terminal_message_return

.print_color:
    lea rdi, [rel main_terminal_color_error_text]
    mov esi, main_terminal_color_error_text_end - main_terminal_color_error_text
    call printer_write
    jmp .terminal_message_return

.print_dimensions:
    lea rdi, [rel main_terminal_size_error_prefix]
    mov esi, main_terminal_size_error_prefix_end - main_terminal_size_error_prefix
    call printer_write
    test eax, eax
    jnz .terminal_message_return
    movzx edi, word [rel main_terminal_required_columns]
    call main_print_u16
    test eax, eax
    jnz .terminal_message_return
    lea rdi, [rel main_terminal_size_error_middle]
    mov esi, main_terminal_size_error_middle_end - main_terminal_size_error_middle
    call printer_write
    test eax, eax
    jnz .terminal_message_return
    movzx edi, word [rel main_terminal_required_rows]
    call main_print_u16
    test eax, eax
    jnz .terminal_message_return
    lea rdi, [rel main_terminal_size_error_suffix]
    mov esi, main_terminal_size_error_suffix_end - main_terminal_size_error_suffix
    call printer_write

.terminal_message_return:
    leave
    ret

; Imprime unsigned 16-bit em decimal, sem adicionar terminador.
main_print_u16:
    push rbp
    mov rbp, rsp
    sub rsp, 32
    mov [rbp - 8], edi
    lea r9, [rbp - 12]
    mov dword [rbp - 20], 0
.decimal_loop:
    mov eax, [rbp - 8]
    xor edx, edx
    mov ecx, 10
    div ecx
    mov [rbp - 8], eax
    add dl, ASCII_ZERO
    mov [r9], dl
    dec r9
    inc dword [rbp - 20]
    test eax, eax
    jnz .decimal_loop
    inc r9
    mov rdi, r9
    mov esi, [rbp - 20]
    call printer_write
    leave
    ret

; ------------------------------------------------------------
; Heuristica para indicadores de True Color no envp inicial.
; Reconhece COLORTERM=truecolor, COLORTERM=24bit e TERM contendo
; "truecolor" ou "-direct".
; ------------------------------------------------------------
main_detect_truecolor:
    push rbp
    mov rbp, rsp
    sub rsp, 16
    mov rax, [rel main_environment]
    test rax, rax
    jz .no_truecolor
    mov [rbp - 8], rax

.environment_loop:
    mov rax, [rbp - 8]
    mov rdi, [rax]
    test rdi, rdi
    jz .no_truecolor
    lea rsi, [rel main_colorterm_truecolor]
    call main_string_equals
    test eax, eax
    jnz .has_truecolor

    mov rax, [rbp - 8]
    mov rdi, [rax]
    lea rsi, [rel main_colorterm_24bit]
    call main_string_equals
    test eax, eax
    jnz .has_truecolor

    mov rax, [rbp - 8]
    mov rdi, [rax]
    lea rsi, [rel main_term_prefix]
    call main_string_starts_with
    test eax, eax
    jz .next_environment

    mov rax, [rbp - 8]
    mov rdi, [rax]
    add rdi, 5
    lea rsi, [rel main_truecolor_word]
    call main_string_contains
    test eax, eax
    jnz .has_truecolor
    mov rax, [rbp - 8]
    mov rdi, [rax]
    add rdi, 5
    lea rsi, [rel main_direct_word]
    call main_string_contains
    test eax, eax
    jnz .has_truecolor

.next_environment:
    add qword [rbp - 8], 8
    mov rax, [rbp - 8]
    cmp qword [rax], 0
    jz .no_truecolor
    jmp .environment_loop

.has_truecolor:
    mov eax, 1
    leave
    ret
.no_truecolor:
    xor eax, eax
    leave
    ret

main_string_equals:
    test rdi, rdi
    jz .string_false
    test rsi, rsi
    jz .string_false
.equals_loop:
    mov al, [rdi]
    cmp al, [rsi]
    jne .string_false
    test al, al
    jz .string_true
    inc rdi
    inc rsi
    jmp .equals_loop
.string_true:
    mov eax, 1
    ret
.string_false:
    xor eax, eax
    ret

main_string_starts_with:
    test rdi, rdi
    jz .prefix_false
    test rsi, rsi
    jz .prefix_false
.prefix_loop:
    mov al, [rsi]
    test al, al
    jz .prefix_true
    cmp [rdi], al
    jne .prefix_false
    test byte [rdi], 0xFF
    jz .prefix_false
    inc rdi
    inc rsi
    jmp .prefix_loop
.prefix_true:
    mov eax, 1
    ret
.prefix_false:
    xor eax, eax
    ret

main_string_contains:
    test rdi, rdi
    jz .contains_false
    test rsi, rsi
    jz .contains_false
    mov r8, rdi
.candidate_loop:
    cmp byte [r8], 0
    je .contains_false
    mov r9, rsi
    mov r10, r8
.substring_loop:
    mov al, [r9]
    test al, al
    jz .contains_true
    cmp [r10], al
    jne .next_candidate
    inc r9
    inc r10
    jmp .substring_loop
.next_candidate:
    inc r8
    jmp .candidate_loop
.contains_true:
    mov eax, 1
    ret
.contains_false:
    xor eax, eax
    ret
