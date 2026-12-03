# ASMIMG v2 — Conversão para `.asmg`

## 1. Cabeçalho (3 bytes)

| Offset | Campo | Valor |
|---|---|---|
| 0 | Width | Largura em células (1–255) |
| 1 | Height | Altura em células (1–255) |
| 2 | Mode | Reservado; utilizar 0 |

Todos os campos são inteiros sem sinal de 8 bits.

## 2. Célula (7 bytes)

Cada célula deve ser gravada na seguinte ordem:

```text
BG_R BG_G BG_B FG_R FG_G FG_B Character
```

- `BG`: cor de fundo RGB.
- `FG`: cor do caractere RGB.
- Cada canal RGB varia de 0 a 255.
- `Character`: um byte ASCII imprimível (0x20–0x7E).
- Não utilizar UTF-8 ou caracteres multibyte.

Para converter uma imagem utilizando apenas cores, atribuir o RGB do pixel ao background, utilizar foreground `(0, 0, 0)` e caractere espaço (`0x20`). Para imagens com caracteres, definir background, foreground e caractere individualmente.

## 3. Conversão

1. Definir largura e altura entre 1 e 255 células.
2. Redimensionar a imagem de origem para essas dimensões, se necessário.
3. Gravar os três bytes do cabeçalho: `Width, Height, 0`.
4. Percorrer as células de cima para baixo e da esquerda para a direita.
5. Gravar exatamente sete bytes por célula, na ordem definida acima.
6. Salvar o resultado como arquivo binário com extensão `.asmg`.

Não adicionar separadores, quebras de linha, padding, terminadores ou metadados.

## 4. Tamanho esperado

```text
FILE_SIZE = 3 + Width * Height * 7
```

O arquivo deve possuir exatamente esse tamanho, entre 10 e 455178 bytes.

## 5. Exemplo em Python (imagem RGB, sem caracteres visíveis)

```python
from PIL import Image


def convert(source, destination, width, height):
    if not (1 <= width <= 255 and 1 <= height <= 255):
        raise ValueError("Dimensões devem estar entre 1 e 255")

    with Image.open(source) as image:
        image = image.convert("RGB").resize((width, height))
        data = bytearray((width, height, 0))

        for y in range(height):
            for x in range(width):
                r, g, b = image.getpixel((x, y))
                data.extend((r, g, b, 0, 0, 0, 0x20))

    assert len(data) == 3 + width * height * 7

    with open(destination, "wb") as file:
        file.write(data)
```
