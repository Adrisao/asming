# ASMIMG v2

Visualizador de imagens para terminal Linux, desenvolvido em Assembly x86-64 com NASM. O ASMIMG utiliza um formato binário próprio, `.asmg`, para representar imagens por meio de células de texto com cores RGB de fundo e de primeiro plano.

O programa utiliza chamadas de sistema do Linux diretamente, sem depender da biblioteca padrão de C ou de bibliotecas gráficas.

## Requisitos

- Linux x86-64;
- NASM, GNU Make e GNU ld (Binutils);
- Terminal interativo com suporte a True Color (24 bits) e sequências ANSI;
- Espaço suficiente no terminal para exibir a imagem e o prompt.

No Arch Linux:

```bash
sudo pacman -S nasm make binutils
```

No Debian ou Ubuntu:

```bash
sudo apt install nasm make binutils
```

## Compilação e execução

Na raiz do projeto, execute:

```bash
make check-tools
make
```

O executável gerado chama-se `asming`.

```bash
./asming exemplos/nautilus.asmg
```

Também é possível compilar e executar diretamente pelo Makefile:

```bash
make run IMAGE=exemplos/mario.asmg
```

Outros comandos:

```bash
./asming -h    # Ajuda do visualizador
make help      # Ajuda do Makefile
make clean     # Remove o executável e os objetos compilados
```

## Controles e filtros

A imagem é exibida inicialmente no modo Standard. No prompt abaixo dela, digite uma das opções e pressione Enter.

| Tecla | Filtro | Funcionamento |
|---|---|---|
| `0` | Standard | Preserva as cores RGB originais. |
| `1` | 256 Colors | Aproxima as cores à paleta de 256 cores. |
| `2` | Grayscale | Converte as cores para tons de cinza. |
| `3` | Negative | Inverte os canais RGB. |
| `4` | No Color | Exibe apenas os caracteres, sem cores. |
| `Q` ou `q` | Sair | Encerra o programa. |

Os filtros são aplicados durante a renderização, sem modificar o arquivo original. No modo No Color, imagens compostas exclusivamente por espaços podem parecer vazias.

## Como funciona

O processamento é dividido em seis módulos Assembly:

```text
Arquivo .asmg
      |
      v
Main --> Image Loader --> validação da imagem
      |
      v
Controller --> Filter --> Buffer --> Printer --> Terminal
      ^                                           |
      +--------- seleção de filtro (Main) --------+
```

| Módulo | Responsabilidade |
|---|---|
| `main.asm` | Ponto de entrada, argumentos, verificação do terminal, seleção de filtros e encerramento. |
| `image_loader.asm` | Abre o arquivo, consulta seu tamanho, lê os bytes e valida a estrutura. |
| `controller.asm` | Percorre as células, aplica filtros, sanitiza caracteres e coordena a impressão por linha. |
| `filter.asm` | Implementa as cinco transformações de imagem. |
| `buffer.asm` | Constrói as sequências ANSI e organiza os dados de saída. |
| `printer.asm` | Envia os bytes ao terminal por chamadas de sistema de escrita. |

O carregador lê o arquivo para um buffer em memória e verifica se seu tamanho corresponde às dimensões do cabeçalho. O controlador percorre os dados avançando sete bytes por célula. Ao atingir a largura da imagem, finaliza a linha, envia o buffer ao terminal e o reutiliza na próxima linha.

Cada célula colorida é representada por sequências ANSI que definem o fundo e o primeiro plano, seguidas pelo caractere ASCII. O controlador substitui caracteres não imprimíveis por espaços. Ao selecionar outro filtro, a imagem original em memória é processada novamente.

### Transformações de cor

O filtro Grayscale calcula a intensidade de cada cor por aritmética inteira:

```text
Y = (77*R + 150*G + 29*B) >> 8
```

O resultado é atribuído aos três canais. O filtro Negative utiliza `255 - canal` para cada componente RGB. Ambas as operações são aplicadas separadamente ao fundo e ao primeiro plano.

## Formato `.asmg`

O formato ASMIMG v2 possui um cabeçalho de três bytes seguido de células de sete bytes.

```text
Cabeçalho: [Width][Height][Mode]
Célula:    [BG_R][BG_G][BG_B][FG_R][FG_G][FG_B][Character]
```

- Largura e altura: 1 a 255 células cada.
- Mode: reservado, ignorado pelo visualizador; utilize zero ao gerar arquivos.
- Cores: canais RGB de 8 bits (0–255).
- Caractere: ASCII imprimível (0x20–0x7E).
- Ordem: da esquerda para a direita, de cima para baixo, sem separadores.

O tamanho exato do arquivo é `3 + largura * altura * 7` bytes. O offset de uma célula na posição `(x, y)`, com índices iniciados em zero, é `3 + (y * largura + x) * 7`.

Para converter PNG, JPEG ou outras imagens, consulte [instrucoes_conversao.md](instrucoes_conversao.md), que descreve o formato e apresenta um exemplo em Python com Pillow. O executável `asming` é um visualizador, não um conversor de imagens convencionais.

## Estrutura do projeto

```text
.
├── Makefile
├── README.md
├── instrucoes_conversao.md
├── include/
│   ├── constants.inc
│   └── structures.inc
├── src/
│   ├── main.asm
│   ├── image_loader.asm
│   ├── controller.asm
│   ├── filter.asm
│   ├── buffer.asm
│   └── printer.asm
└── exemplos/
    ├── minecraft.asmg
    ├── mario.asmg
    ├── castelo_pixelart.asmg
    ├── minecraft_aviao.asmg
    └── nautilus.asmg
```

Os arquivos em `include/` centralizam constantes, offsets e estruturas compartilhadas pelos módulos.

## Solução de problemas

**Terminal pequeno:** consulte suas dimensões com `stty size` (linhas e colunas). Uma imagem de 146 × 34 células exige pelo menos 146 colunas e 35 linhas, pois uma linha adicional é reservada ao prompt. Imagens muito estreitas também precisam acomodar a largura do prompt. Reduza o tamanho da fonte, maximize o terminal ou converta a imagem para dimensões menores.

**True Color não identificado:** se o terminal realmente suporta RGB de 24 bits, execute:

```bash
COLORTERM=truecolor ./asming exemplos/mario.asmg
```

O programa identifica True Color pelas variáveis de ambiente `COLORTERM` ou `TERM`; isso não garante que um terminal incompatível passe a suportar cores RGB.

**Arquivo inválido:** confira o cabeçalho, as dimensões e o tamanho exato do arquivo. PNG e JPEG precisam ser convertidos antes de serem abertos.

## Limitações

O programa foi projetado para Linux x86-64 e imagens `.asmg` de até 255 × 255 células. Não oferece conversão integrada, redimensionamento automático ou suporte a caracteres Unicode. A proporção visual depende das dimensões das células da fonte do terminal.
