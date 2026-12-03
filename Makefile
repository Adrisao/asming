
    
  
# ASMIMG v2 - Makefile

NASM       ?= nasm
LD         ?= ld

TARGET     ?= asming
BUILD_DIR  ?= build
OBJ_DIR    := $(BUILD_DIR)/obj

NASMFLAGS  ?= -f elf64 -I./ -Iinclude/
LDFLAGS    ?=

SOURCES := \
	src/main.asm \
	src/image_loader.asm \
	src/printer.asm \
	src/filter.asm \
	src/buffer.asm \
	src/controller.asm

OBJECTS := $(patsubst src/%.asm,$(OBJ_DIR)/%.o,$(SOURCES))
INCLUDES := $(wildcard include/*.inc)

.PHONY: all clean run help check-tools

all: $(TARGET)

$(TARGET): $(OBJECTS)
	$(LD) $(LDFLAGS) -o $@ $^

$(OBJ_DIR):
	mkdir -p $@

$(OBJ_DIR)/%.o: src/%.asm $(INCLUDES) | $(OBJ_DIR)
	$(NASM) $(NASMFLAGS) -o $@ $<

check-tools:
	@command -v $(NASM) >/dev/null 2>&1 || { echo "Erro: NASM não encontrado."; exit 1; }
	@command -v $(LD) >/dev/null 2>&1 || { echo "Erro: ld não encontrado."; exit 1; }
	@echo "NASM e ld encontrados."

run: all
	@test -n "$(IMAGE)" || { echo "Uso: make run IMAGE=caminho/arquivo.asmg"; exit 1; }
	./$(TARGET) "$(IMAGE)"

clean:
	rm -rf $(BUILD_DIR) $(TARGET)

help:
	@echo "ASMIMG v2 - comandos disponíveis:"
	@echo "  make                 Compila o executável asming"
	@echo "  make check-tools     Verifica NASM e ld"
	@echo "  make run IMAGE=...   Compila e executa uma imagem .asmg"
	@echo "  make clean           Remove o executável e os objetos"
	@echo "  make help            Exibe esta ajuda"

