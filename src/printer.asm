; ============================================================
; ASMIMG v2 — Printer
; Escrita completa em stdout via syscall write, sem libc.
; ============================================================

%include "include/constants.inc"

default rel

section .text
global printer_write

; Entrada: RDI=ponteiro, RSI=quantidade
; Saida: EAX=codigo ASMIMG
printer_write:
    push rbp
    mov rbp, rsp
    sub rsp, 16
    mov [rbp - 8], rdi
    mov [rbp - 16], rsi

    test rdi, rdi
    jnz .write_loop
    test rsi, rsi
    jnz .argument_error

.write_loop:
    cmp qword [rbp - 16], 0
    je .success

    mov eax, SYS_WRITE
    mov edi, STDOUT_FILENO
    mov rsi, [rbp - 8]
    mov rdx, [rbp - 16]
    syscall

    test rax, rax
    jg .advance
    je .write_error
    cmp rax, SYS_ERROR_EINTR
    je .write_loop
    jmp .write_error

.advance:
    add [rbp - 8], rax
    sub [rbp - 16], rax
    jmp .write_loop

.success:
    xor eax, eax
    leave
    ret

.write_error:
    mov eax, ASMIMG_ERROR_WRITE
    leave
    ret

.argument_error:
    mov eax, ASMIMG_ERROR_ARGUMENT
    leave
    ret
