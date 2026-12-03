; ============================================================
; ASMIMG v2 — Image Loader
; Carrega o arquivo completo em memoria estatica e valida seu formato.
; ============================================================

%include "include/constants.inc"

%define LINUX_STAT_SIZE       144
%define LINUX_STAT_MODE       24
%define LINUX_STAT_SIZE_OFF   48
%define LINUX_S_IFMT          0xF000
%define LINUX_S_IFREG         0x8000

default rel

section .bss
alignb 8
global image_file_buffer
image_file_buffer:
    resb MAX_IMAGE_FILE_SIZE

image_stat_buffer:
    resb LINUX_STAT_SIZE

section .text
global image_load
global image_validate

; image_load(path, IMAGE_CONTEXT*) -> EAX
image_load:
    push rbp
    mov rbp, rsp
    sub rsp, 64
    mov [rbp - 32], rsi            ; contexto de saida
    mov qword [rbp - 40], ASMIMG_SUCCESS
    mov qword [rbp - 8], -1        ; fd invalido ate open ter sucesso

    test rdi, rdi
    jz .argument_error
    test rsi, rsi
    jz .argument_error

    ; open(path, O_RDONLY)
    mov eax, SYS_OPEN
    mov esi, O_RDONLY
    xor edx, edx
    syscall
    test rax, rax
    js .file_error
    mov [rbp - 8], rax

    ; fstat(fd, stat)
    mov eax, SYS_FSTAT
    mov rdi, [rbp - 8]
    lea rsi, [rel image_stat_buffer]
    syscall
    test rax, rax
    js .file_error_close

    ; Aceitar somente arquivo regular.
    mov eax, [rel image_stat_buffer + LINUX_STAT_MODE]
    and eax, LINUX_S_IFMT
    cmp eax, LINUX_S_IFREG
    jne .file_error_close

    mov rax, [rel image_stat_buffer + LINUX_STAT_SIZE_OFF]
    test rax, rax
    js .file_error_close
    cmp rax, ASMIMG_HEADER_SIZE
    jb .invalid_image_close
    cmp rax, MAX_IMAGE_FILE_SIZE
    ja .capacity_error_close
    mov [rbp - 16], rax            ; tamanho informado pelo fstat
    mov qword [rbp - 24], 0        ; bytes lidos

.read_loop:
    mov rax, [rbp - 24]
    cmp rax, [rbp - 16]
    jae .check_growth

    mov rdx, [rbp - 16]
    sub rdx, rax
    lea rsi, [rel image_file_buffer]
    add rsi, rax
    mov eax, SYS_READ
    mov rdi, [rbp - 8]
    syscall

    test rax, rax
    jg .read_advance
    je .file_error_close
    cmp rax, SYS_ERROR_EINTR
    je .read_loop
    jmp .file_error_close

.read_advance:
    add [rbp - 24], rax
    jmp .read_loop

    ; Confirma que o arquivo nao cresceu depois do fstat.
.check_growth:
    mov eax, SYS_READ
    mov rdi, [rbp - 8]
    lea rsi, [rbp - 48]
    mov edx, 1
    syscall
    test rax, rax
    jg .invalid_image_close
    je .close_then_validate
    cmp rax, SYS_ERROR_EINTR
    je .check_growth
    jmp .file_error_close

.close_then_validate:
    mov eax, SYS_CLOSE
    mov rdi, [rbp - 8]
    syscall
    mov qword [rbp - 8], -1
    test rax, rax
    js .file_error

    lea rdi, [rel image_file_buffer]
    mov rsi, [rbp - 16]
    mov rdx, [rbp - 32]
    call image_validate
    leave
    ret

.invalid_image_close:
    mov qword [rbp - 40], ASMIMG_ERROR_INVALID_IMAGE
    jmp .close_and_return

.capacity_error_close:
    mov qword [rbp - 40], ASMIMG_ERROR_CAPACITY
    jmp .close_and_return

.file_error_close:
    mov qword [rbp - 40], ASMIMG_ERROR_FILE

.close_and_return:
    cmp qword [rbp - 8], 0
    jl .return_saved_error
    mov eax, SYS_CLOSE
    mov rdi, [rbp - 8]
    syscall
    mov qword [rbp - 8], -1
    ; Preservar o primeiro erro; o erro de close nao o substitui.
    jmp .return_saved_error

.file_error:
    mov eax, ASMIMG_ERROR_FILE
    leave
    ret

.argument_error:
    mov eax, ASMIMG_ERROR_ARGUMENT
    leave
    ret

.return_saved_error:
    mov eax, [rbp - 40]
    leave
    ret

; image_validate(file_base, file_size, IMAGE_CONTEXT*) -> EAX
image_validate:
    test rdi, rdi
    jz .validate_invalid
    cmp rsi, ASMIMG_HEADER_SIZE
    jb .validate_invalid

    movzx ecx, byte [rdi + ASMIMG_HEADER_WIDTH]
    test ecx, ecx
    jz .validate_invalid
    movzx r8d, byte [rdi + ASMIMG_HEADER_HEIGHT]
    test r8d, r8d
    jz .validate_invalid
    test rdx, rdx
    jz .validate_invalid

    ; expected = 3 + width * height * 7, em aritmetica de 64 bits.
    mov eax, ecx
    imul rax, r8
    imul rax, ASMIMG_CELL_SIZE
    add rax, ASMIMG_HEADER_SIZE
    cmp rax, rsi
    jne .validate_invalid

    lea r9, [rdi + ASMIMG_HEADER_SIZE]
    mov [rdx + 0], r9
    mov rcx, rax
    sub rcx, ASMIMG_HEADER_SIZE
    add rcx, r9
    mov [rdx + 8], rcx
    mov al, [rdi + ASMIMG_HEADER_WIDTH]
    mov [rdx + 16], al
    mov al, [rdi + ASMIMG_HEADER_HEIGHT]
    mov [rdx + 17], al
    mov dword [rdx + 18], 0
    mov word [rdx + 22], 0
    xor eax, eax
    ret

.validate_invalid:
    mov eax, ASMIMG_ERROR_INVALID_IMAGE
    ret
