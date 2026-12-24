# Ícones das peças (48x48) recortados da própria arte das camadas, sem gastar
# geração: elmo, peitoral e escudo do retrato de Equipamentos; lança e
# caparação da justa. Um ícone por visual de conjunto e espaço:
# game/art/sprites/icones/<espaco>_<visual>.png (o jogo acha pelo modelo do item),
# mais <...>_mascara.png quando a camada tem máscara (o ícone sai nas cores da casa).
# Rodar com `python -E -P tools/gerar_icones_itens.py`.
import json
import os

from PIL import Image, ImageChops

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
P = os.path.join(RAIZ, "game", "art", "sprites", "personagem")
SAIDA = os.path.join(RAIZ, "game", "art", "sprites", "icones")
LADO = 48


def quadro(arq, largura):
    return Image.open(arq).convert("RGBA").crop((0, 0, largura, Image.open(arq).height))


def encurtar(img, caixa):
    """A lança inteira vira um risco no ícone: tira o meio do cabo (repetido) e
    fica com o punho e a ponta."""
    x0, y0, x1, y1 = caixa
    n = x1 - x0
    a = img.crop((x0, y0, x0 + int(n * 0.34), y1))
    b = img.crop((x1 - int(n * 0.24), y0, x1, y1))
    out = Image.new(img.mode, (a.width + b.width, y1 - y0))
    out.paste(a, (0, 0))
    out.paste(b, (a.width, 0))
    return out


def sem_restos(img):
    """Apaga os pedaços soltos (menos de 5% da peça), sobras do rosto no elmo."""
    a = img.getchannel("A").load()
    vistos, grupos = set(), []
    for y in range(img.height):
        for x in range(img.width):
            if (x, y) in vistos or a[x, y] == 0:
                continue
            pilha, g = [(x, y)], []
            vistos.add((x, y))
            while pilha:
                cx, cy = pilha.pop()
                g.append((cx, cy))
                for nx in (cx - 1, cx, cx + 1):
                    for ny in (cy - 1, cy, cy + 1):
                        if 0 <= nx < img.width and 0 <= ny < img.height and (nx, ny) not in vistos and a[nx, ny] > 0:
                            vistos.add((nx, ny))
                            pilha.append((nx, ny))
            grupos.append(g)
    total = sum(map(len, grupos))
    for g in grupos:
        if len(g) < total * 0.05:
            for p in g:
                img.putpixel(p, (0, 0, 0, 0))
    return img


def reduzir(img, tam):
    """Média da área (NEAREST deixava o ícone granulado), com a borda dura do
    pixel art: a transparência volta a ser 0 ou 255."""
    r, g, b, a = img.split()
    pre = Image.merge("RGBA", [ImageChops.multiply(c, a) for c in (r, g, b)] + [a]).resize(tam, Image.BOX)
    out = Image.new("RGBA", tam)
    for y in range(tam[1]):
        for x in range(tam[0]):
            r, g, b, a = pre.getpixel((x, y))
            if a >= 96:
                out.putpixel((x, y), tuple(min(255, c * 255 // a) for c in (r, g, b)) + (255,))
    return out


def icone(img, mascara=None, girar=0):
    """Ícone e máscara de cores (R principal, G secundária, B metal) com o mesmo recorte."""
    if mascara:
        mascara = mascara.convert("RGB")
        mascara.putalpha(img.getchannel("A"))
    pares = [i for i in (img, mascara) if i]
    caixa = img.getbbox()
    pares = [encurtar(i, caixa) if girar else i.crop(caixa) for i in pares]
    if girar:
        pares = [i.rotate(girar, expand=True, resample=Image.NEAREST) for i in pares]
        caixa = pares[0].getbbox()
        pares = [i.crop(caixa) for i in pares]
    w, h = pares[0].size
    escala = min((LADO - 4) / w, (LADO - 4) / h)
    saida = []
    for i in pares:
        if escala < 1:
            i = reduzir(i, (max(1, int(w * escala)), max(1, int(h * escala))))
        out = Image.new("RGBA", (LADO, LADO))
        out.alpha_composite(i, ((LADO - i.width) // 2, (LADO - i.height) // 2))
        saida.append(out)
    if len(saida) == 2:
        fundo = Image.new("RGB", (LADO, LADO))
        fundo.paste(saida[1].convert("RGB"), mask=saida[1].getchannel("A"))
        saida[1] = fundo
    return saida


def main():
    os.makedirs(SAIDA, exist_ok=True)
    itens = json.load(open(os.path.join(RAIZ, "game", "data", "balance", "itens.json"), encoding="utf-8"))
    feitos = set()
    for m in itens["modelos"].values():
        esp, vis = m["espaco"], m["visual"]
        if (esp, vis) in feitos:
            continue
        if esp in ("elmo", "peitoral", "escudo"):
            arq = os.path.join(P, "equipamentos", "%s_%s_parado.png" % (esp, vis))
            larg = 256
            girar = 0
        elif esp == "lanca":
            arq = os.path.join(P, "justa", "lanca_%s_parado.png" % vis)
            larg = 320
            girar = 35  # a lança deitada vira diagonal, cabe no quadrado
        else:
            arq = os.path.join(P, "justa", "%s_%s_parado.png" % (esp, vis))
            larg = 160
            girar = 0
        if not os.path.exists(arq):
            continue
        masc = arq[:-4] + "_mascara.png"
        img = quadro(arq, larg)
        feito = icone(sem_restos(img) if esp == "elmo" else img, quadro(masc, larg) if os.path.exists(masc) else None, girar)
        feito[0].save(os.path.join(SAIDA, "%s_%s.png" % (esp, vis)))
        if len(feito) == 2:
            feito[1].save(os.path.join(SAIDA, "%s_%s_mascara.png" % (esp, vis)))
        feitos.add((esp, vis))
    print("ícones: %d" % len(feitos))


if __name__ == "__main__":
    main()
