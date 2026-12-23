# Desenha o chao da arena (game/art/sprites/arena/chao.png, 1280x346) sem gastar
# credito: duas pistas de terra batida e tres faixas de grama, na mesma paleta e nas
# mesmas alturas da arte anterior. Repete na horizontal sem emenda. Sem buracos
# transparentes nas bordas da grama. Uso: python3 -E -P tools/desenhar_arena.py [saida.png]
import random
import sys

from PIL import Image

L, A = 1280, 346
PISTAS = [(16, 100), (124, 198)]  # topo e pe de cada pista de terra
TERRA = [(164, 121, 74), (177, 133, 83), (188, 145, 92), (199, 157, 102), (211, 172, 117)]
GRAMA = [(98, 139, 55), (117, 158, 65), (135, 174, 78), (150, 186, 88), (168, 202, 104)]
SOMBRA = (133, 95, 58)
rnd = random.Random(1907)


def ruido(cx, cy, oitavas=3):
    """Ruido suave que repete em x: grade de valores com interpolacao."""
    grades = []
    for o in range(oitavas):
        nx, ny = max(1, round(L / cx) * 2 ** o), int(A / cy * 2 ** o) + 3
        grades.append((nx, [[rnd.random() for _ in range(nx)] for _ in range(ny)], cy / 2 ** o))

    def f(x, y):
        s = t = 0.0
        for o, (nx, g, ay) in enumerate(grades):
            u, v = x / L * nx, y / ay
            i, j = int(u), int(v)
            a, b = u - i, v - j
            a, b = a * a * (3 - 2 * a), b * b * (3 - 2 * b)
            i0, i1 = i % nx, (i + 1) % nx
            p = 0.55 ** o
            s += p * ((g[j][i0] * (1 - a) + g[j][i1] * a) * (1 - b) + (g[j + 1][i0] * (1 - a) + g[j + 1][i1] * a) * b)
            t += p
        return s / t
    return f


def borda(altura, passo):
    """Recorte irregular da grama sobre a terra, em tufos, repetindo em x."""
    r, x = [], 0
    while x < L:
        w = rnd.randint(2, passo)
        h = rnd.randint(0, altura)
        r += [h] * w
        x += w
    return r[:L]


def main(saida):
    im = Image.new("RGB", (L, A))
    px = im.load()
    nt, ng, nm = ruido(96, 14), ruido(80, 26), ruido(210, 40, 2)
    # Terra: riscos deitados do galope e manchas de barro.
    for topo, pe in PISTAS:
        for y in range(topo - 6, pe + 6):
            for x in range(L):
                v = nt(x, y) * 0.75 + nm(x, y) * 0.35
                d = min(y - topo, pe - y)
                if d < 10:
                    v -= 0.018 * (10 - d)  # mais escura junto da grama
                v += ((x + y) % 2) * 0.02
                px[x, y] = TERRA[max(0, min(4, int((v - 0.32) * 10.5)))]
    # Grama nas tres faixas, com borda em tufos e sombra na terra.
    faixas = [(0, PISTAS[0][0]), (PISTAS[0][1], PISTAS[1][0]), (PISTAS[1][1], A)]
    for n, (y0, y1) in enumerate(faixas):
        cima = borda(5, 5) if n else None
        baixo = borda(4, 5) if y1 < A else None
        for x in range(L):
            a = y0 - cima[x] if cima else y0
            b = y1 + baixo[x] - 1 if baixo else y1
            for y in range(max(a, 0), min(b, A)):
                v = ng(x, y) * 0.8 + nm(x, y) * 0.3 + ((x + y) % 2) * 0.02
                px[x, y] = GRAMA[max(1, min(3, int((v - 0.3) * 6.5)))]
            if cima:
                px[x, a] = GRAMA[4]
            if baixo:
                px[x, b - 1] = GRAMA[0]
                for k in range(2):
                    px[x, b + k] = SOMBRA if k == 0 else TERRA[0]
    # Marcas de casco: meia-lua escura com o fundo claro.
    for topo, pe in PISTAS:
        for _ in range(150):
            x, y = rnd.randrange(L), rnd.randint(topo + 10, pe - 12)
            for dx, dy in [(0, 1), (0, 2), (1, 0), (2, 0), (3, 0), (4, 1), (4, 2)]:
                px[(x + dx) % L, y + dy] = TERRA[0]
            for dx in (1, 2, 3):
                px[(x + dx) % L, y + 3] = TERRA[4]
        # Pedrinhas e palha.
        for _ in range(110):
            x, y = rnd.randrange(L), rnd.randint(topo + 8, pe - 8)
            if rnd.random() < 0.5:
                px[x, y] = (206, 196, 178)
                px[(x + 1) % L, y] = (176, 164, 146)
                px[x, y + 1] = px[(x + 1) % L, y + 1] = TERRA[0]
            else:
                for k in range(rnd.randint(3, 6)):
                    px[(x + k) % L, y + (k // 3)] = (229, 199, 118)
    # Tufos e florzinhas na grama.
    for y0, y1 in faixas:
        for _ in range((y1 - y0) * L // 620):
            x, y = rnd.randrange(L), rnd.randint(y0 + 2, max(y0 + 3, y1 - 9))
            for dx, h in [(0, 3), (1, 5), (2, 4), (3, 6), (4, 3)]:
                for k in range(h):
                    yy = y + 6 - k
                    if yy < y1 - 1:
                        px[(x + dx) % L, yy] = GRAMA[4] if k == h - 1 else GRAMA[0]
        for _ in range((y1 - y0) * L // 5200):
            x, y = rnd.randrange(1, L - 1), rnd.randint(y0 + 5, max(y0 + 6, y1 - 6))
            c = rnd.choice([(244, 240, 226), (246, 210, 92), (222, 108, 96)])
            for dx, dy in [(0, -1), (-1, 0), (1, 0), (0, 1)]:
                px[x + dx, y + dy] = c
            px[x, y] = (246, 210, 92) if c[2] > 200 else (120, 70, 40)
    im.convert("RGBA").save(saida)
    print("chao %s" % (im.size,))


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "game/art/sprites/arena/chao.png")
