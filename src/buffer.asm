; ============================================================
; ASMIMG v2 — Buffer Maker
; Monta sequencias ANSI e caracteres em armazenamento estatico.
; Este modulo nao escreve diretamente no terminal.
; ============================================================

%include "include/constants.inc"
%include "include/structures.inc"

default rel

section .bss
alignb 8
buffer_context:
    resb BUFFER_CONTEXT_size

alignb 8
buffer_storage:
    resb BUFFER_CAPACITY

section .rodata
buffer_ansi_reset:
    db 0x1B, '[', '0', 'm'

section .text
global buffer_begin_frame
global buffer_reset
global buffer_make
global buffer_end_line
global buffer_end_frame
global buffer_get_view

; buffer_begin_frame(colors_enabled) -> EAX
buffer_begin_frame:
    cmp rdi, BUFFER_COLORS_DISABLED
    je .mode_valid
    cmp rdi, BUFFER_COLORS_ENABLED
    jne .argument_error
.mode_valid:
    lea rax, [rel buffer_storage]
    mov [rel buffer_context + BUFFER_CONTEXT.base], rax
    mov [rel buffer_context + BUFFER_CONTEXT.ptr], rax
    mov qword [rel buffer_context + BUFFER_CONTEXT.capacity], BUFFER_CAPACITY
    mov dword [rel buffer_context + BUFFER_CONTEXT.current_bg], RGB_CACHE_INVALID
    mov dword [rel buffer_context + BUFFER_CONTEXT.current_fg], RGB_CACHE_INVALID
    mov [rel buffer_context + BUFFER_CONTEXT.colors_enabled], dil
    xor eax, eax
    ret
.argument_error:
    mov eax, ASMIMG_ERROR_ARGUMENT
    ret

; buffer_reset() -> EAX; preserva o cache de cores do frame.
buffer_reset:
    mov rax, [rel buffer_context + BUFFER_CONTEXT.base]
    test rax, rax
    jz .reset_error
    mov [rel buffer_context + BUFFER_CONTEXT.ptr], rax
    xor eax, eax
    ret
.reset_error:
    mov eax, ASMIMG_ERROR_ARGUMENT
    ret

; buffer_make(cell*) -> EAX
buffer_make:
    test rdi, rdi
    jz .make_argument_error
    cmp qword [rel buffer_context + BUFFER_CONTEXT.base], 0
    je .make_argument_error

    push rbp
    mov rbp, rsp
    sub rsp, 64
    mov [rbp - 8], rdi               ; celula
    mov qword [rbp - 32], 1          ; bytes necessarios (caractere)
    mov dword [rbp - 36], 0          ; BG mudou?
    mov dword [rbp - 40], 0          ; FG mudou?
    movzx eax, byte [rel buffer_context + BUFFER_CONTEXT.colors_enabled]
    mov [rbp - 44], eax

    test eax, eax
    jz .check_cell_capacity

    ; Empacota background em 0x00RRGGBB.
    mov rdi, [rbp - 8]
    movzx eax, byte [rdi + 0]
    shl eax, 16
    movzx ecx, byte [rdi + 1]
    shl ecx, 8
    or eax, ecx
    movzx ecx, byte [rdi + 2]
    or eax, ecx
    mov [rbp - 16], eax

    cmp eax, [rel buffer_context + BUFFER_CONTEXT.current_bg]
    je .check_foreground
    mov dword [rbp - 36], 1
    mov edi, eax
    call buffer_color_sequence_length
    add [rbp - 32], rax

.check_foreground:
    ; Empacota foreground em 0x00RRGGBB.
    mov rdi, [rbp - 8]
    movzx eax, byte [rdi + 3]
    shl eax, 16
    movzx ecx, byte [rdi + 4]
    shl ecx, 8
    or eax, ecx
    movzx ecx, byte [rdi + 5]
    or eax, ecx
    mov [rbp - 20], eax

    cmp eax, [rel buffer_context + BUFFER_CONTEXT.current_fg]
    je .check_cell_capacity
    mov dword [rbp - 40], 1
    mov edi, eax
    call buffer_color_sequence_length
    add [rbp - 32], rax

.check_cell_capacity:
    mov rdi, [rbp - 32]
    call buffer_check_space
    test eax, eax
    jnz .make_return

    cmp dword [rbp - 36], 0
    je .write_foreground
    mov edi, [rbp - 16]
    mov esi, 48
    call buffer_write_color
    test eax, eax
    jnz .make_return
    mov eax, [rbp - 16]
    mov [rel buffer_context + BUFFER_CONTEXT.current_bg], eax

.write_foreground:
    cmp dword [rbp - 40], 0
    je .write_character
    mov edi, [rbp - 20]
    mov esi, 38
    call buffer_write_color
    test eax, eax
    jnz .make_return
    mov eax, [rbp - 20]
    mov [rel buffer_context + BUFFER_CONTEXT.current_fg], eax

.write_character:
    mov rdi, [rbp - 8]
    movzx edi, byte [rdi + CELL_CHARACTER]
    call buffer_write_byte

.make_return:
    leave
    ret

.make_argument_error:
    mov eax, ASMIMG_ERROR_ARGUMENT
    ret

; buffer_end_line() -> EAX
buffer_end_line:
    mov edi, ASCII_NEWLINE
    jmp buffer_write_byte

; buffer_end_frame() -> EAX
buffer_end_frame:
    cmp qword [rel buffer_context + BUFFER_CONTEXT.base], 0
    je .frame_argument_error
    cmp byte [rel buffer_context + BUFFER_CONTEXT.colors_enabled], BUFFER_COLORS_ENABLED
    jne .frame_success
    lea rdi, [rel buffer_ansi_reset]
    mov esi, BUFFER_RESET_SIZE
    jmp buffer_write_str
.frame_success:
    xor eax, eax
    ret
.frame_argument_error:
    mov eax, ASMIMG_ERROR_ARGUMENT
    ret

; buffer_get_view(&base, &length) -> EAX
buffer_get_view:
    test rdi, rdi
    jz .view_argument_error
    test rsi, rsi
    jz .view_argument_error
    mov rax, [rel buffer_context + BUFFER_CONTEXT.base]
    test rax, rax
    jz .view_argument_error
    mov [rdi], rax
    mov rdx, [rel buffer_context + BUFFER_CONTEXT.ptr]
    sub rdx, rax
    mov [rsi], rdx
    xor eax, eax
    ret
.view_argument_error:
    mov eax, ASMIMG_ERROR_ARGUMENT
    ret

; ------------------------------------------------------------
; Helpers privados
; ------------------------------------------------------------

; buffer_write_byte(byte) -> EAX
buffer_write_byte:
    cmp qword [rel buffer_context + BUFFER_CONTEXT.base], 0
    je .byte_argument_error
    mov rax, [rel buffer_context + BUFFER_CONTEXT.ptr]
    mov rcx, [rel buffer_context + BUFFER_CONTEXT.base]
    cmp rax, rcx
    jb .byte_capacity_error
    sub rax, rcx
    cmp rax, [rel buffer_context + BUFFER_CONTEXT.capacity]
    jae .byte_capacity_error
    mov rdx, [rel buffer_context + BUFFER_CONTEXT.ptr]
    mov [rdx], dil
    inc rdx
    mov [rel buffer_context + BUFFER_CONTEXT.ptr], rdx
    xor eax, eax
    ret
.byte_argument_error:
    mov eax, ASMIMG_ERROR_ARGUMENT
    ret
.byte_capacity_error:
    mov eax, ASMIMG_ERROR_CAPACITY
    ret

; buffer_write_str(ptr, length) -> EAX; append atomico.
buffer_write_str:
    push rbp
    mov rbp, rsp
    sub rsp, 16
    mov [rbp - 8], rdi
    mov [rbp - 16], rsi
    test rsi, rsi
    jz .string_success
    test rdi, rdi
    jz .string_argument_error
    mov rdi, rsi
    call buffer_check_space
    test eax, eax
    jnz .string_return
    mov rdi, [rel buffer_context + BUFFER_CONTEXT.ptr]
    mov rsi, [rbp - 8]
    mov rcx, [rbp - 16]
    cld
    rep movsb
    mov [rel buffer_context + BUFFER_CONTEXT.ptr], rdi
.string_success:
    xor eax, eax
    jmp .string_return
.string_argument_error:
    mov eax, ASMIMG_ERROR_ARGUMENT
.string_return:
    leave
    ret

; buffer_check_space(required) -> EAX
buffer_check_space:
    mov rax, [rel buffer_context + BUFFER_CONTEXT.base]
    test rax, rax
    jz .space_argument_error
    mov rdx, [rel buffer_context + BUFFER_CONTEXT.ptr]
    cmp rdx, rax
    jb .space_capacity_error
    sub rdx, rax
    mov rcx, [rel buffer_context + BUFFER_CONTEXT.capacity]
    cmp rdx, rcx
    ja .space_capacity_error
    sub rcx, rdx
    cmp rdi, rcx
    ja .space_capacity_error
    xor eax, eax
    ret
.space_argument_error:
    mov eax, ASMIMG_ERROR_ARGUMENT
    ret
.space_capacity_error:
    mov eax, ASMIMG_ERROR_CAPACITY
    ret

; buffer_color_sequence_length(rgb) -> EAX; 10 + decimal digit counts.
buffer_color_sequence_length:
    xor r8d, r8d
    mov eax, edi
    shr eax, 16
    and eax, 0xFF
    cmp eax, 10
    jb .length_green
    inc r8d
    cmp eax, 100
    jb .length_green
    inc r8d
.length_green:
    mov eax, edi
    shr eax, 8
    and eax, 0xFF
    cmp eax, 10
    jb .length_blue
    inc r8d
    cmp eax, 100
    jb .length_blue
    inc r8d
.length_blue:
    mov eax, edi
    and eax, 0xFF
    cmp eax, 10
    jb .length_done
    inc r8d
    cmp eax, 100
    jb .length_done
    inc r8d
.length_done:
    lea eax, [r8d + 10]
    ret

; byte_to_ascii(value, destination) -> EAX=digit count.
; Precondicao interna: value esta entre 0 e 255.
byte_to_ascii:
    mov eax, edi
    cmp eax, 100
    jae .three_digits
    cmp eax, 10
    jae .two_digits
    add al, ASCII_ZERO
    mov [rsi], al
    mov eax, 1
    ret
.two_digits:
    xor edx, edx
    mov ecx, 10
    div ecx
    add al, ASCII_ZERO
    mov [rsi], al
    mov eax, edx
    add al, ASCII_ZERO
    mov [rsi + 1], al
    mov eax, 2
    ret
.three_digits:
    xor edx, edx
    mov ecx, 100
    div ecx
    add al, ASCII_ZERO
    mov [rsi], al
    mov eax, edx
    xor edx, edx
    mov ecx, 10
    div ecx
    add al, ASCII_ZERO
    mov [rsi + 1], al
    mov eax, edx
    add al, ASCII_ZERO
    mov [rsi + 2], al
    mov eax, 3
    ret

; buffer_write_color(rgb, prefix) -> EAX; prefix 48=BG, 38=FG.
buffer_write_color:
    push rbp
    mov rbp, rsp
    sub rsp, 64
    mov [rbp - 4], edi
    mov [rbp - 8], esi
    mov qword [rbp - 56], 0

    lea rax, [rbp - 48]
    mov byte [rax + 0], 0x1B
    mov byte [rax + 1], '['
    cmp dword [rbp - 8], 48
    jne .foreground_prefix
    mov byte [rax + 2], '4'
    mov byte [rax + 3], '8'
    jmp .prefix_done
.foreground_prefix:
    mov byte [rax + 2], '3'
    mov byte [rax + 3], '8'
.prefix_done:
    mov byte [rax + 4], ';'
    mov byte [rax + 5], '2'
    mov byte [rax + 6], ';'
    mov qword [rbp - 56], 7

    ; R
    mov eax, [rbp - 4]
    shr eax, 16
    and eax, 0xFF
    mov edi, eax
    lea rsi, [rbp - 48]
    add rsi, [rbp - 56]
    call byte_to_ascii
    add [rbp - 56], rax

    ; ;G
    lea rax, [rbp - 48]
    add rax, [rbp - 56]
    mov byte [rax], ';'
    inc qword [rbp - 56]
    mov eax, [rbp - 4]
    shr eax, 8
    and eax, 0xFF
    mov edi, eax
    lea rsi, [rbp - 48]
    add rsi, [rbp - 56]
    call byte_to_ascii
    add [rbp - 56], rax

    ; ;B
    lea rax, [rbp - 48]
    add rax, [rbp - 56]
    mov byte [rax], ';'
    inc qword [rbp - 56]
    mov eax, [rbp - 4]
    and eax, 0xFF
    mov edi, eax
    lea rsi, [rbp - 48]
    add rsi, [rbp - 56]
    call byte_to_ascii
    add [rbp - 56], rax

    lea rax, [rbp - 48]
    add rax, [rbp - 56]
    mov byte [rax], 'm'
    inc qword [rbp - 56]

    lea rdi, [rbp - 48]
    mov rsi, [rbp - 56]
    call buffer_write_str
    leave
    ret
