# Acerta as pecas do personagem para encaixarem na casa e no corpo, sem gastar credito
# (so le e regrava os PNGs de game/art/sprites/personagem; rodar de novo nao muda nada):
#  - escudos: tapa o campo que veio vazado (aco_liso, campeao_invicto) e refaz a mascara:
#    todo o campo vermelho = cor principal da casa, borda cinza = metal, latao = original;
#  - elmo do escudeiro montado: tira a aba de chapeu e os pixels soltos (a pe ja e liso);
#  - lancas: tapa o aro vazado da guarda e tira o rastro cinza embaixo da haste.
#  - peitorais montados: apaga a cabeca e as maos que vieram desenhadas junto (quem manda no
#    rosto e na pele e a camada do corpo) e completa a testa do rosto feminino.
# Uso: python3 -E -P tools/ajustar_pecas.py
import glob
import os
from collections import deque

from PIL import Image

RAIZ = "game/art/sprites/personagem"
RASTRO = (78, 76, 80, 255)  # sombra solida sob a lanca do escudeiro
QUADRO = {"justa": 160, "vila": 96, "equipamentos": 256}


def quadros(im, larg):
    return range(0, im.width, larg)


def furos(px, x0, x1, alt):
    """Pixels transparentes do quadro que nao tocam o lado de fora."""
    fora, fila = set(), deque()
    for x in range(x0, x1):
        fila += [(x, 0), (x, alt - 1)]
    for y in range(alt):
        fila += [(x0, y), (x1 - 1, y)]
    while fila:
        x, y = fila.popleft()
        if (x, y) in fora or not (x0 <= x < x1 and 0 <= y < alt) or px[x, y][3] > 8:
            continue
        fora.add((x, y))
        fila += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
    return [(x, y) for x in range(x0, x1) for y in range(alt) if px[x, y][3] <= 8 and (x, y) not in fora]


def vermelho(c):
    r, g, b = c[:3]
    return r > 40 and r > g * 1.75 and r > b * 1.12 and b > g * 0.9


def latao(c):
    r, g, b = c[:3]
    return r > 120 and g > b * 1.35 and r - b > 60


def escudo(arq):
    im = Image.open(arq).convert("RGBA")
    px, larg = im.load(), QUADRO[os.path.basename(os.path.dirname(arq))]
    mudou = False
    for x0 in quadros(im, larg):
        vazio = furos(px, x0, min(x0 + larg, im.width), im.height)
        if len(vazio) > 12:
            xs, ys = [p[0] for p in vazio], [p[1] for p in vazio]
            w, h = max(xs) - min(xs) + 1, max(ys) - min(ys) + 1
            for x, y in vazio:
                claro = (x - min(xs)) / w + (y - min(ys)) / h < 0.62
                px[x, y] = (255, 84, 92, 255) if claro else (211, 26, 58, 255)
            mudou = True
    if mudou:
        im.save(arq)
    m = Image.new("RGB", im.size)
    pm = m.load()
    for y in range(im.height):
        for x in range(im.width):
            c = px[x, y]
            if c[3] <= 8:
                continue
            if vermelho(c):
                pm[x, y] = (255, 0, 0)
            elif not latao(c) and max(c[:3]) > 34 and max(c[:3]) - min(c[:3]) < 90 and c[0] <= c[2] * 1.15:
                pm[x, y] = (0, 0, 255)
    m.save(arq[:-4] + "_mascara.png")


def elmo_escudeiro(arq):
    im = Image.open(arq).convert("RGBA")
    marq = arq[:-4] + "_mascara.png"
    ma = Image.open(marq).convert("RGB")
    px, pm = im.load(), ma.load()
    for x0 in quadros(im, 160):
        cinza = lambda x, y: px[x, y][3] > 8 and max(px[x, y][:3]) - min(px[x, y][:3]) < 24
        linhas = {}
        for y in range(im.height):
            xs = [x for x in range(x0, x0 + 160) if cinza(x, y)]
            if len(xs) >= 4:
                linhas[y] = (min(xs), max(xs))
        if not linhas:
            continue
        topo, pe = min(linhas), max(linhas)
        # A copa e a parte de cima; a aba comeca onde a linha passa da largura da copa.
        a, b = linhas[topo + min(9, pe - topo)]
        if all(p >= a - 2 and u <= b + 2 for p, u in linhas.values()):
            continue  # ja sem aba
        folga = lambda y: 2 if y > topo + 13 else 0  # sobra uma aba curta, como a do elmo a pe
        for y in range(topo, im.height):
            for x in range(x0, x0 + 160):
                if px[x, y][3] > 8 and (x < a - folga(y) or x > b + folga(y) or y > pe or (y > topo + 9 and not cinza(x, y))):
                    px[x, y] = (0, 0, 0, 0)
                    pm[x, y] = (0, 0, 0)
        # Contorno escuro nos lados e embaixo, no lugar do corte.
        for y in range(topo + 9, pe + 1):
            for x in (a - folga(y), b + folga(y)):
                if px[x, y][3] > 8:
                    px[x, y] = (46, 46, 50, 255)
        for x in range(a - 2, b + 3):
            ys = [y for y in range(topo, pe + 1) if px[x, y][3] > 8]
            if ys:
                px[x, max(ys)] = (46, 46, 50, 255)
    im.save(arq)
    ma.save(marq)


def lanca(arq):
    im = Image.open(arq).convert("RGBA")
    marq = arq[:-4] + "_mascara.png"
    ma = Image.open(marq).convert("RGB") if os.path.exists(marq) else None
    px = im.load()
    pm = ma.load() if ma else None
    larg = 320 if im.height == 160 else im.width
    mudou = False
    for x0 in quadros(im, larg):
        if "lanca_escudeiro" in arq:
            for y in range(im.height):
                for x in range(x0, x0 + larg):
                    if px[x, y] == RASTRO:
                        px[x, y] = (0, 0, 0, 0)
                        if pm:
                            pm[x, y] = (0, 0, 0)
                        mudou = True
        for grupo in aros(furos(px, x0, min(x0 + larg, im.width), im.height)):
            xs, ys = [p[0] for p in grupo], [p[1] for p in grupo]
            cx, cy = (min(xs) + max(xs)) / 2, (min(ys) + max(ys)) / 2
            raio = max(max(xs) - min(xs), max(ys) - min(ys)) / 2 + 1
            for x, y in grupo:
                # Cone de aco visto de frente: claro em cima a esquerda, botao no centro.
                d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5 / raio
                luz = (cx - x + cy - y) / raio
                tom = 128 + int(luz * 42) - (22 if 0.45 < d < 0.7 else 0) + (40 if d < 0.3 else 0)
                tom = max(58, min(214, tom)) // 14 * 14
                px[x, y] = (tom, tom + 4, tom + 10, 255)
                if pm:
                    pm[x, y] = (0, 0, 255)
            mudou = True
    if mudou:
        im.save(arq)
        if ma:
            ma.save(marq)


def aros(vazio):
    """Furos grandes o bastante para serem o aro da guarda, por grupo."""
    falta, grupos = set(vazio), []
    while falta:
        fila, g = [falta.pop()], []
        while fila:
            x, y = fila.pop()
            g.append((x, y))
            for v in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
                if v in falta:
                    falta.remove(v)
                    fila.append(v)
        if len(g) >= 14:
            grupos.append(g)
    return grupos


def pele(c):
    r, g, b = c[:3]
    return r > 130 and r > g * 1.18 and g > b * 0.95 and g > r * 0.45


def cabecas(anim):
    """Por quadro da justa: (linha do queixo, linha do ombro, pixels da cabeca, pixels de pele)."""
    base = f"{RAIZ}/justa/"
    rosto = Image.open(f"{base}rosto_masculino_1_{anim}.png").convert("RGBA").load()
    im = Image.open(f"{base}cabelo_1_{anim}.png").convert("RGBA")
    cab, saida = im.load(), []
    for x0 in quadros(im, 160):
        pts = [(x, y) for x in range(x0, x0 + 160) for y in range(160) if rosto[x, y][3] > 8]
        topo = min(y for _x, y in pts)
        face = [p for p in pts if p[1] < topo + 18]
        queixo = max(y for _x, y in face)
        cabelo = [(x, y) for x in range(x0, x0 + 160) for y in range(queixo) if cab[x, y][3] > 8]
        saida.append((queixo, queixo - 3, set(face) | set(cabelo), set(pts)))
    return saida


def peitoral(arq, cabs):
    im = Image.open(arq).convert("RGBA")
    mas_arq = arq.replace(".png", "_mascara.png")
    mas = Image.open(mas_arq).convert("RGBA") if os.path.exists(mas_arq) else None
    px, mp = im.load(), mas.load() if mas else None
    for i, x0 in enumerate(quadros(im, 160)):
        queixo, ombro, cabeca, carne = cabs[i]
        for y in range(im.height):
            for x in range(x0, x0 + 160):
                if px[x, y][3] and (y < ombro or (x, y) in cabeca or ((x, y) in carne and pele(px[x, y]))):
                    px[x, y] = (0, 0, 0, 0)
                    if mp:
                        mp[x, y] = (0, 0, 0, 0)
    im.save(arq)
    if mas:
        mas.save(mas_arq)


def testa_feminina(anim, cabs):
    base = f"{RAIZ}/justa/"
    im = Image.open(f"{base}rosto_feminino_1_{anim}.png").convert("RGBA")
    px = im.load()
    corpo = Image.open(f"{base}corpo_feminino_{anim}.png").convert("RGBA").load()
    cab = Image.open(f"{base}cabelo_1_{anim}.png").convert("RGBA").load()
    for queixo, _o, cabeca, _c in cabs:
        linhas = {}
        for x, y in cabeca:
            linhas.setdefault(y, []).append(x)
        for y, xs in linhas.items():
            for x in range(min(xs), max(xs) + 1):  # furos entre o cabelo e o rosto
                if y < queixo - 4 and px[x, y][3] <= 8 and corpo[x, y][3] <= 8 and cab[x, y][3] <= 8:
                    px[x, y] = (158, 158, 158, 255)
    im.save(f"{base}rosto_feminino_1_{anim}.png")


def main():
    n = 0
    for anim in ("galope", "parado"):
        cabs = cabecas(anim)
        testa_feminina(anim, cabs)
        for arq in sorted(glob.glob(f"{RAIZ}/justa/peitoral_*_{anim}.png")):
            if "provisorio" not in arq:
                peitoral(arq, cabs)
                n += 1
    for tam in QUADRO:
        for arq in sorted(glob.glob(f"{RAIZ}/{tam}/escudo_*.png")):
            if not arq.endswith("_mascara.png") and "provisorio" not in arq:
                escudo(arq)
                n += 1
    for arq in sorted(glob.glob(f"{RAIZ}/justa/elmo_escudeiro*.png")):
        if not arq.endswith("_mascara.png"):
            elmo_escudeiro(arq)
            n += 1
    for nome in ("escudeiro", "freixo", "penacho", "espiral", "corvo_sombrio"):
        for arq in sorted(glob.glob(f"{RAIZ}/*/lanca_{nome}_*.png")):
            if not arq.endswith("_mascara.png"):
                lanca(arq)
                n += 1
    print("AJUSTE %d arquivos" % n)


if __name__ == "__main__":
    main()
