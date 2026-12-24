"""Desenha o terreno da vila inteiro numa imagem so (sem gastar credito):
game/art/sprites/vila/chao/mapa.png, com grama, ruas de terra, praca com fonte,
muralha, riacho com ponte, plantacao, moinho e arvores; e os objetos soltos em
game/art/sprites/vila/objetos/. Posicoes dos predios em
game/data/balance/vila.json; area, ruas e arvores em
game/data/vila/ambiente.json > chao. Mudou alguma? Rode de novo:
python -E -P tools/desenhar_mapa.py
"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from arte_iso import *  # noqa: E402,F403
from arte_iso import _nomes, _rampas  # noqa: E402
from desenhar_vila import SAIDA, bigorna, torre, toldo  # noqa: E402

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VILA = json.load(open(os.path.join(RAIZ, "game/data/balance/vila.json"), encoding="utf-8"))
CFG = json.load(open(os.path.join(RAIZ, "game/data/vila/ambiente.json"), encoding="utf-8"))["chao"]
X0, Y0, LARG, ALT = (int(v) for v in CFG["area"])
DESCE = int(CFG["centro_do_terreno_y"])
rampa("grama", "86ac4c", "f0f0a0", "1c3040")
rampa("mata", "4f8a3c", "e8e88c", "14243c")
rampa("pinho", "3c7450", "c8e49c", "141e3c")
rampa("outono", "d08a34", "fff0a0", "3a1c38")
rampa("agua", "4a92c0", "e8fbff", "1c2c5c")
rampa("rua", "c39c66", "fff0c8", "4a2f3c")


def suave(x, y, esc, s=0):
    """Ruido suave (interpolado) de 0 a 1."""
    a, b = x / esc, y / esc
    i, j = np.floor(a), np.floor(b)
    u, v = a - i, b - j
    u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
    return (ruido(i, j, s) * (1 - u) + ruido(i + 1, j, s) * u) * (1 - v) + (ruido(i, j + 1, s) * (1 - u) + ruido(i + 1, j + 1, s) * u) * v


def dist_curva(x, y, pts):
    d = np.full(x.shape, 1e9)
    for a, b in zip(pts[:-1], pts[1:]):
        a, b = np.array(a, float), np.array(b, float)
        ab = b - a
        t = np.clip(((x - a[0]) * ab[0] + (y - a[1]) * ab[1]) / max(ab @ ab, 1e-6), 0, 1)
        d = np.minimum(d, np.hypot(x - a[0] - ab[0] * t, (y - a[1] - ab[1] * t) * 1.35))  # chao deitado: a rua aperta na vertical
    return d


def curva(a, b, barriga):
    a, b = np.array(a, float), np.array(b, float)
    m = (a + b) / 2 + np.array([-(b - a)[1], (b - a)[0]]) * barriga
    return [tuple((1 - t) ** 2 * a + 2 * t * (1 - t) * m + t * t * b) for t in np.linspace(0, 1, 14)]


def colar(img, tex, x, y):
    """Cola `tex` (RGBA) no mapa com o canto em (x, y) do mundo."""
    px, py = int(round(x - X0)), int(round(y - Y0))
    base = Image.new("RGBA", img.size)
    base.paste(tex, (px, py))
    img.alpha_composite(base)


# --- plantas -------------------------------------------------------------

def arvore(semente, tipo="mata", porte=1.0):
    """Arvore redonda (copas em cachos) ou pinheiro. Pe do tronco em (32, 74) do quadro 72x80."""
    w, h, cx, pe = 72, 80, 32, 74
    x, y = np.meshgrid(np.arange(w) + 0.5, np.arange(h) + 0.5)
    ram, tom, ok = np.zeros((h, w), int), np.zeros((h, w)), np.zeros((h, w), bool)
    r = np.random.default_rng(semente)
    m = (np.abs(x - cx) < 2.6 * porte + np.maximum(0, y - pe + 5) * 0.5) & (y < pe) & (y > pe - 26 * porte)
    ram[m], ok[m] = R("madeira_escura"), True
    tom[m] = (3.6 - (x - cx + 3) * 0.6 + (np.floor(x) % 2) * -0.6)[m]
    if tipo == "pinho":
        for k in range(4):
            base, topo = pe - (9 + k * 11) * porte, pe - (31 + k * 11) * porte
            meia = (17 - k * 3.4) * porte
            f = (y - topo) / (base - topo)
            dente = 2.5 * np.abs(np.sin(x * 0.9 + k * 1.3 + semente))
            g = (f > 0) & (f < 1 - dente * 0.035) & (np.abs(x - cx) < meia * f)
            ram[g], ok[g] = R("pinho"), True
            t = 3.6 - (x - cx) / meia * 1.7 - f * 1.3 + (ruido(np.floor(x / 2), np.floor(y / 2), semente) - 0.5) * 2.0 - 1.6 * (f > 0.86)
            tom[g] = t[g]
    else:
        cachos = [(0, -44, 17)] + [(np.cos(a) * r.uniform(9, 14), -42 + np.sin(a) * r.uniform(7, 10), r.uniform(9, 12.5)) for a in np.linspace(0, 2 * np.pi, 8)[:-1] + r.uniform(0, 1)]
        cachos.sort(key=lambda c: c[1])
        for dx, dy, q in cachos:
            dx, dy, q = dx * porte, dy * porte, q * porte
            ux, uy = (x - cx - dx) / q, (y - pe - dy) / q
            d2 = ux * ux + uy * uy + (ruido(np.floor(x / 2), np.floor(y / 2), semente + 3) - 0.5) * 0.22
            g = d2 < 1
            t = 3.5 - ux * 1.3 - uy * 1.9 - 1.5 * (d2 > 0.82) * (uy > -0.2) + (ruido(np.floor(x / 2), np.floor(y / 2), semente) - 0.5) * 2.2
            t = t - (y - (pe - 44 * porte)) / (22 * porte) * 0.8
            ram[g], ok[g], tom[g] = R(tipo), True, t[g]
        if tipo == "mata" and semente % 3 == 0:  # macieira
            for _ in range(9):
                a, b = int(cx + r.uniform(-19, 19) * porte), int(pe + r.uniform(-58, -30) * porte)
                if ok[b, a]:
                    ram[b:b + 2, a:a + 2], tom[b:b + 2, a:a + 2] = R("vermelho"), 4.6
    img = np.zeros((h, w, 4), np.uint8)
    som = np.hypot((x - cx - 8) / (20 * porte), (y - pe + 1) / (7.5 * porte)) < 1
    img[som] = SOMBRA_CHAO
    img[ok, :3] = np.stack(_rampas)[ram, np.clip(np.round(tom), 0, 7).astype(int)][ok]
    img[ok, 3] = 255
    fora = ~ok & (np.roll(ok, 1, 0) | np.roll(ok, -1, 0) | np.roll(ok, 1, 1) | np.roll(ok, -1, 1))
    img[fora] = (*CONTORNO, 255)
    return Image.fromarray(img), cx, pe


def moita(semente, flor=None):
    w, h = 30, 22
    x, y = np.meshgrid(np.arange(w) + 0.5, np.arange(h) + 0.5)
    d = np.minimum(np.hypot((x - 11) / 8, (y - 13) / 7), np.hypot((x - 19) / 7, (y - 14) / 6)) + (ruido(np.floor(x / 2), np.floor(y / 2), semente) - 0.5) * 0.25
    ok = d < 1
    tom = 4.2 - (y - 9) * 0.28 - (x - 14) * 0.08 + (ruido(np.floor(x / 2), np.floor(y / 2), semente + 1) - 0.5) * 2.4
    ram = np.full((h, w), R("mata"))
    if flor:
        f = ok & (ruido(np.floor(x / 2), np.floor(y / 2), semente + 7) > 0.8)
        ram[f] = R(flor); tom[f] = 5
    img = np.zeros((h, w, 4), np.uint8)
    img[np.hypot((x - 17) / 12, (y - 18) / 4) < 1] = SOMBRA_CHAO
    img[ok, :3] = np.stack(_rampas)[ram, np.clip(np.round(tom), 0, 7).astype(int)][ok]; img[ok, 3] = 255
    img[~ok & (np.roll(ok, 1, 0) | np.roll(ok, -1, 0) | np.roll(ok, 1, 1) | np.roll(ok, -1, 1))] = (*CONTORNO, 255)
    return Image.fromarray(img), 15, 19


# --- construcoes do cenario ----------------------------------------------

def fonte():
    c = Cena(180, 150, 90, 98)
    c.cilindro(0, 0, 0, 33, 4, pedra("pedra", 4, 9, 2), liso("pedra", 0.5), 24)
    c.cilindro(0, 0, 4, 28, 8, pedra("pedra", 4, 8, 3), liso("pedra", 1.2), 24)
    ag = lambda u, v: (np.full(u.shape, R("agua")), np.where(np.floor(np.hypot(u - 24.5, v - 24.5) + ruido(np.floor(u / 4), np.floor(v / 4)) * 3) % 6 < 1, 2.2, 0.2), None, None)  # noqa: E731
    c.cilindro(0, 0, 12, 24.5, 0.2, liso("agua"), ag, 24)
    c.cilindro(0, 0, 4, 6, 20, pedra("pedra_quente", 5, 6, 3), None, 12)
    c.cilindro(0, 0, 24, 7, 4, liso("pedra", 0.6), None, 14, 14)
    c.cilindro(0, 0, 28, 14, 2, liso("pedra", 1), liso("agua", 1.4), 14)
    # cavaleiro de pedra no alto, com lanca
    c.cilindro(0, 0, 28, 5, 6, liso("pedra_quente", 0.4), liso("pedra_quente", 1), 10)
    c.cilindro(0, 0, 34, 3, 9, liso("ferro", 0.6), None, 10, 4.4); c.cilindro(0, 0, 43, 4.8, 8, liso("ferro", 1), liso("ferro", 1.6), 10, 4); c.cilindro(0, 0, 51, 3.2, 6, liso("ferro", 1.4), liso("ferro", 2), 10, 2.4)
    c.caixa(-1, -1, 57, 2, 2, 4, liso("vermelho", 1))
    c.caixa(-5, 5, 30, 1.6, 1.6, 36, liso("ouro", 0.8)); c.caixa(-5.5, 4.5, 66, 2.6, 2.6, 4, liso("ferro", 2))
    img = np.array(c.pintar()[0])
    r = np.random.default_rng(3)
    cor = np.stack(_rampas)[R("agua")]
    for a in np.linspace(0, 2 * np.pi, 12)[:-1]:  # fios de agua caindo da bacia
        if np.sin(a) > -0.35:
            x, y = 90 + np.cos(a) * 14 * 1.35, 98 - 28 + np.sin(a) * 14 * 0.68
            for k in range(int(15 + r.uniform(0, 4))):
                img[int(y + k), int(x + np.cos(a) * k * 0.12)] = (*cor[6 if (k + int(a * 9)) % 4 else 7].astype(int), 255)
    return Image.fromarray(img)


def muralha(larg, passo, porta_x):
    """Muralha de frente para a tela: panos de pedra, torres redondas e o portao."""
    alt = 150
    c = Cena(larg, alt, 0, 104)
    U = np.array([0.5, -0.5, 0])
    m = pedra("pedra", 6, 11, 5)
    def pano_m(x0, x1, h):
        q = lambda x, z: np.array([x / 2, -x / 2, z])  # noqa: E731
        c.face([q(x0, 0), q(x1, 0), q(x1, h), q(x0, h)], m, (1, 1, 0), q(x0, 0), U * 2, (0, 0, 1), tom=1.7)
        for x in np.arange(x0, x1 - 5, 12):
            c.face([q(x, h), q(x + 7, h), q(x + 7, h + 6), q(x, h + 6)], m, (1, 1, 0), q(x, h), U * 2, (0, 0, 1), tom=2.2)
        c.face([q(x0, h - 2), q(x1, h - 2), q(x1, h), q(x0, h)], liso("pedra", -1.6), (1, 1, 0), q(x0, h) + 0.3, U * 2, tom=1.4)
    pano_m(0, larg, 34)
    for k, x in enumerate(np.arange(passo / 2, larg, passo)):
        if abs(x - porta_x) < 80:
            continue
        c.cilindro(x / 2 + 2, -x / 2 + 2, 0, 13, 52, pedra("pedra", 6, 9, k + 3), None, 18)
        c.cilindro(x / 2 + 2, -x / 2 + 2, 52, 13, 3, liso("pedra", 0.6), None, 18, 15)
        cor = ("vermelho", "azul")[k % 2]
        c.cilindro(x / 2 + 2, -x / 2 + 2, 55, 16, 24, telha(cor, 5, 6, k), None, 18, 0)
        c.bandeira(x / 2 + 2, -x / 2 + 2, 78, 12, cor, "ouro", 12, 8)
    for s in (-33, 33):
        x = porta_x + s
        c.cilindro(x / 2 + 3, -x / 2 + 3, 0, 14, 58, pedra("pedra", 6, 9, 9), None, 18)
        c.cilindro(x / 2 + 3, -x / 2 + 3, 58, 14, 3, liso("pedra", 0.6), None, 18, 16)
        c.cilindro(x / 2 + 3, -x / 2 + 3, 61, 17, 26, telha("roxo", 5, 6, 2), None, 18, 0)
        c.bandeira(x / 2 + 3, -x / 2 + 3, 86, 12, "roxo", "ouro", 12, 8)
    q = lambda x, z: np.array([x / 2 + 1, -x / 2 + 1, z])  # noqa: E731
    c.face([q(porta_x - 20, 0), q(porta_x + 20, 0), q(porta_x + 20, 46), q(porta_x - 20, 46)], m, (1, 1, 0), q(porta_x - 20, 0), U * 2, (0, 0, 1), tom=1.8)
    c.face([q(porta_x - 11, 0) + 0.3, q(porta_x + 11, 0) + 0.3, q(porta_x + 11, 30) + 0.3, q(porta_x - 11, 30) + 0.3], porta(22, 30, "madeira", "pedra_quente", True, True), (1, 1, 0), q(porta_x - 11, 0) + 0.3, U * 2, (0, 0, 1), tom=1.5)
    return c.pintar()[0], 104


def moinho():
    c = Cena(150, 170, 74, 130)
    c.cilindro(0, 0, 0, 24, 8, pedra("pedra", 4, 8), None, 18, 23)
    c.cilindro(0, 0, 8, 22, 52, reboco("reboco", 3), None, 18, 16)
    c.cilindro(0, 0, 60, 20, 26, telha("laranja", 5, 6), None, 18, 0)
    pl = ((0, 22, 0), (1, 0, 0), (0, 1, 0))
    c.pendurar(pl, -7, 0, 14, 24, porta(14, 24), 1.5); c.pendurar(pl, -4, 36, 8, 11, janela(8, 11, arco=True), -2.0)
    eixo = np.array([0, 21, 54.0])
    for k in range(4):
        a = k * np.pi / 2 + 0.4
        d, p = np.array([np.cos(a), 0, np.sin(a)]), np.array([-np.sin(a), 0, np.cos(a)])
        pa = lambda u, v: (np.where((v < 2) | (v >= 11) | (np.floor(u) % 8 < 1), R("madeira"), R("branco")), np.where((v < 2) | (np.floor(u) % 8 < 1), 0.4, 0.6), None, None)  # noqa: E731
        q = eixo + d * 5
        c.face([q, q + d * 37, q + d * 37 + p * 12, q + p * 12], pa, (0, 1, 0), q, d, p)
        c.face([eixo - p + (0, .2, 0), eixo + d * 42 - p + (0, .2, 0), eixo + d * 42 + p + (0, .2, 0), eixo + p + (0, .2, 0)], liso("madeira_escura", 1), (0, 1, 0))
    c.caixa(-2.5, 20, 51.5, 5, 4, 5, liso("madeira", 1))
    c.fardo(24, 14); c.fardo(18, 26)
    return c.pintar()[0], 74, 130


def ponte():
    c = Cena(120, 90, 60, 55)
    c.caixa(-34, -12, 4, 68, 24, 4, tabuas("madeira_clara", 5), tabuas("madeira_clara", 5))
    for y in (-12, 10):
        for x in (-32, -11, 11, 31):
            c.caixa(x, y, -4, 3, 2.5, 21, liso("madeira", 0.6))
        c.caixa(-34, y, 14, 70, 2, 2.5, liso("madeira_clara", 0.8))
    return c.pintar(False)[0], 60, 55


def canteiro(w, d, cor, s):
    c = Cena(190, 120, 95, 60)
    c.caixa(-w / 2, -d / 2, 0, w, d, 2, liso("terra", -1.5), lambda u, v: (np.full(u.shape, R("terra")), np.where(np.floor(v) % 9 < 3, -2.0, -0.9), None, None))
    for j in range(int(d // 9)):
        for i in range(int(w // 6)):
            x, y = -w / 2 + 2 + i * 6, -d / 2 + 4 + j * 9
            h = 4 + 3 * ruido(i, j, s)
            c.caixa(x, y, 2, 3, 3, h, liso("folha", 0.2 + ruido(i, j, s + 2)), liso("folha", 1))
            if cor:
                c.caixa(x + 0.5, y + 0.5, 2 + h, 2, 2, 2, liso(cor, 1.2))
    return c.pintar()[0], 95, 60


def poste():
    c = Cena(24, 84, 12, 76)
    c.caixa(-3, -3, 0, 6, 6, 3, liso("pedra", 0.8)); c.caixa(-1.2, -1.2, 3, 2.4, 2.4, 58, tabuas("madeira_clara", 3)); c.caixa(-2, -2, 61, 4, 4, 3, liso("ouro", 1))
    return c.pintar()[0], 12, 76


# --- terreno -------------------------------------------------------------

def terreno():
    x, y = np.meshgrid(np.arange(LARG) + X0 + 0.5, np.arange(ALT) + Y0 + 0.5)
    tab = np.stack(_rampas)
    pr = {n: np.array(VILA["predios"][n]["posicao"], float) + (0, DESCE) for n in VILA["ordem"]}
    praca = np.array(CFG["praca"], float)
    r = np.random.default_rng(int(CFG["semente_arvores"]))
    # grama: manchas largas de dois tons, tufos e capim
    m = suave(x, y * 1.5, 74, 1) * 0.65 + suave(x, y * 1.5, 26, 2) * 0.35
    tom = np.where(m > 0.66, 5.0, np.where(m < 0.36, 3.4, 4.2)) + 0.0
    ram = np.full(x.shape, R("grama"))
    tom = tom + np.where(ruido(np.floor(x / 2), np.floor(y), 5) > 0.975, 1.0, 0) - np.where(ruido(np.floor(x), np.floor(y / 2), 6) > 0.975, 1.0, 0)
    ix, iy = x - X0 - 0.5, y - Y0 - 0.5
    for _ in range(int(LARG * ALT / 420)):  # tufos em V
        a, b = int(r.uniform(3, LARG - 4)), int(r.uniform(3, ALT - 4))
        t = tom[b, a]
        for dx, dy in ((-2, -2), (-1, -1), (0, 0), (1, -1), (2, -3), (0, -2), (0, -1)):
            tom[b + dy, a + dx] = t - 1.1 if dy > -2 else t + 0.9
    # ruas
    d = np.full(x.shape, 1e9)
    larg = float(CFG["largura_trilha"]) / 2
    ruas = [curva(praca, pr[n] + np.array([0, 34]) if pr[n][1] < praca[1] else pr[n] + np.array([(-1 if pr[n][0] < praca[0] else 1) * (-40 if abs(pr[n][0] - praca[0]) > 90 else 0), -6]), b) for n, b in CFG["ruas_da_praca"].items()]
    for a, b, k in CFG["caminhos"]:
        ruas.append(curva(pr[a] + (0, 42), pr[b] + (0, 42), k))
    for pts in CFG["ruas_livres"]:
        ruas.append([tuple(p) for p in pts])
    for c in ruas:
        d = np.minimum(d, dist_curva(x, y, c))
    d = d - larg
    for n, p in pr.items():  # terreiro de cada predio: junta com a rua
        rx, ry = (float(v) for v in CFG["terreiro"].get(n, CFG["terreiro"]["padrao"]))
        d = np.minimum(d, (np.hypot((x - p[0]) / rx, (y - p[1]) / ry) - 1) * min(rx, ry))
    d = d + (suave(x, y, 13, 9) - 0.5) * 11 + (suave(x, y, 5, 10) - 0.5) * 5
    rua = d < 0
    n2 = ruido(np.floor(x / 2), np.floor(y / 2), 12)
    tr = 4.2 + (suave(x, y * 1.6, 22, 14) > 0.6) * 0.6 - (suave(x, y * 1.6, 16, 15) > 0.66) * 0.7 - (n2 > 0.965) * 1.6 + (n2 < 0.03) * 1.0
    tr = tr - 1.5 * (d > -2.2) - 0.6 * ((d > -5) & (d <= -2.2) & (ruido(np.floor(x), np.floor(y), 3) > 0.5))
    ram, tom = np.where(rua, R("rua"), ram), np.where(rua, tr, tom)
    # riacho
    riacho = [tuple(p) for p in CFG["riacho"]]
    dr = dist_curva(x, y, riacho) - float(CFG["riacho_largura"]) / 2 + (suave(x, y, 20, 21) - 0.5) * 9
    ram, tom = np.where(dr < 5, R("rua"), ram), np.where(dr < 5, 3.6 - (dr < 2) * 1.4, tom)
    onda = np.floor(y + 3 * np.sin(x * 0.09) + suave(x, y, 9, 23) * 6) % 9 < 1
    ram, tom = np.where(dr < 0, R("agua"), ram), np.where(dr < 0, np.where(dr > -4, 5.4, np.where(onda & (suave(x, y, 14, 25) > 0.45), 6.2, np.where(dr < -11, 3.4, 4.2))), tom)
    # praca calcada: aneis de pedra
    q = np.hypot(x - praca[0], (y - praca[1]) * 2)
    raio = float(CFG["praca_raio"])
    an = np.floor(q / 9)
    ang = np.arctan2((y - praca[1]) * 2, x - praca[0])
    n = np.maximum(6, np.round(2 * np.pi * (an + 0.5) * 9 / 13))
    cel = np.floor((ang + np.pi) / (2 * np.pi) * n + (an % 2) * 0.5)
    fa = ((ang + np.pi) / (2 * np.pi) * n + (an % 2) * 0.5) % 1.0
    junta = (q - an * 9 < 1.7) | (fa < 1.6 / 13)
    tp = np.where(junta, 2.6, 4.4 + (ruido(cel, an, 31) - 0.5) * 1.9 + 0.5 * ((q - an * 9) > 7))
    dentro = q < raio
    ram = np.where(dentro, np.where((an % 4 == 2) | (ruido(cel, an, 33) < 0.18), R("pedra_quente"), R("pedra")), ram)
    tom = np.where(dentro, tp, tom)
    meio = (q >= raio - 7) & dentro
    tom = np.where(meio, np.where(np.floor((ang + np.pi) * raio / 12) % 1 < 0.1, 2.4, 5.4), tom)
    ram = np.where(meio, R("pedra"), ram)
    tom = np.where((q >= raio) & (q < raio + 3) , 2.2, tom)
    # flores
    livre = ~rua & (dr > 8) & (q > raio + 6)
    for _ in range(int(CFG["flores"])):
        a, b = int(r.uniform(12, LARG - 12)), int(r.uniform(12, ALT - 12))
        cor = R(("branco", "amarelo", "vermelho", "azul", "roxo")[int(r.integers(5))])
        for _k in range(int(r.integers(4, 10))):
            u, v = a + int(r.normal(0, 6)), b + int(r.normal(0, 3.4))
            if 1 < u < LARG - 3 and 1 < v < ALT - 3 and livre[v, u]:
                ram[v:v + 2, u:u + 2], tom[v:v + 2, u:u + 2] = cor, 5.2
                tom[v + 2, u] = 2.6
    img = np.zeros((ALT, LARG, 4), np.uint8)
    img[..., :3] = tab[ram, np.clip(np.round(tom), 0, 7).astype(int)]
    img[..., 3] = 255
    img = Image.fromarray(img)

    # cenario, de tras para a frente
    coisas = []  # (y do pe, imagem, x do canto, y do canto)
    m0, base = muralha(LARG, float(CFG["muralha_passo"]), float(CFG["portao_x"]) - X0)
    coisas.append((float(CFG["muralha_y"]), m0, X0, float(CFG["muralha_y"]) - base))
    f0 = fonte()
    coisas.append((praca[1] + 20, f0, praca[0] - 90, praca[1] - 98))
    ocup = [(p[0], p[1] - 34, 118, 92) for p in pr.values()] + [(praca[0], praca[1], raio + 12, raio / 2 + 12)]
    mo, mx, my = moinho()
    coisas.append((CFG["moinho"][1], mo, CFG["moinho"][0] - mx, CFG["moinho"][1] - my)); ocup.append((CFG["moinho"][0], CFG["moinho"][1] - 30, 56, 66))
    po, px_, py_ = ponte()
    coisas.append((CFG["ponte"][1] - 30, po, CFG["ponte"][0] - px_, CFG["ponte"][1] - py_)); ocup.append((*CFG["ponte"], 56, 40))
    for k, (cx, cy, w, dd, cor) in enumerate(CFG["canteiros"]):
        t, a, b = canteiro(w, dd, cor or None, k)
        coisas.append((cy, t, cx - a, cy - b)); ocup.append((cx, cy, (w + dd) / 2 + 14, (w + dd) / 4 + 12))
    pt, a, b = poste()
    for cx, cy in CFG["postes"]:
        coisas.append((cy, pt, cx - a, cy - b))

    def livre_em(cx, cy, folga):
        u, v = int(cx - X0), int(cy - Y0)
        if not (0 <= u < LARG and 0 <= v < ALT) or d[v, u] < folga or dr[v, u] < folga or cy < float(CFG["muralha_y"]) + 8:
            return False
        return all(abs(cx - a) > w or not (-h < cy - b < h + 34) for a, b, w, h in ocup)
    postas = []
    ax0, ay0, ax1, ay1 = X0, Y0, X0 + LARG, Y0 + ALT
    for t in range(6000):
        if len(postas) >= int(CFG["arvores"]):
            break
        cx, cy = r.uniform(ax0 + 10, ax1 - 10), r.uniform(ay0 + 30, ay1 - 2)
        beira = min(cx - ax0, ax1 - cx, (ay1 - cy) * 1.4)
        if r.uniform() > (1.0 if beira < 90 else 0.25) or not livre_em(cx, cy, 14) or any(np.hypot(cx - a, (cy - b) * 1.6) < (24 if beira < 60 else 44) for a, b in postas):
            continue
        postas.append((cx, cy))
        tipo = "pinho" if suave(np.array(cx), np.array(cy), 150, 41) > 0.52 else ("outono" if r.uniform() < 0.13 else "mata")
        a, b, c_ = arvore(int(r.integers(1, 9999)), tipo, r.uniform(0.82, 1.08))
        coisas.append((cy, a, cx - b, cy - c_))
    for k in range(int(CFG["arvores_atras"])):  # floresta atras da muralha
        cx, cy = X0 + (k + r.uniform(0, 1)) * LARG / int(CFG["arvores_atras"]), float(CFG["muralha_y"]) - r.uniform(6, 46)
        a, b, c_ = arvore(int(r.integers(1, 9999)), "pinho" if k % 3 else "mata", r.uniform(0.85, 1.1))
        coisas.append((cy, a, cx - b, cy - c_))
    n = 0
    for t in range(3000):
        if n >= int(CFG["moitas"]):
            break
        cx, cy = r.uniform(ax0 + 16, ax1 - 16), r.uniform(ay0 + 50, ay1 - 8)
        if livre_em(cx, cy, 8) and all(np.hypot(cx - a, cy - b) > 22 for a, b in postas):
            postas.append((cx, cy)); n += 1
            a, b, c_ = moita(int(r.integers(1, 9999)), (None, None, "vermelho", "branco", "amarelo")[int(r.integers(5))])
            coisas.append((cy, a, cx - b, cy - c_))
    for _, t, a, b in sorted(coisas, key=lambda k: k[0]):
        colar(img, t, a, b)
    return img.convert("RGB")


# --- fundo de lado do campo de treino (tela do predio) ----------------------

def fundo_treino():
    """384x216, vista de lado: ceu, muralha ao longe, arvores, cerca e a pista (linha do chao em y=192)."""
    w, h = 384, 216
    x, y = np.meshgrid(np.arange(w) + 0.5, np.arange(h) + 0.5)
    rampa("ceu", "7fb4e0", "f4fbff", "2a4a8c")
    rampa("nuvem", "e8eef8", "ffffff", "7f94c4")
    ram, tom = np.full((h, w), R("ceu")), 3.2 + y / 38.0
    for cx, cy, q in ((62, 34, 1.1), (190, 22, 0.8), (300, 46, 1.25), (246, 66, 0.6), (20, 70, 0.6)):
        d = np.full((h, w), 9.0)
        for dx, dy, r in ((0, 0, 14), (15, 3, 11), (-15, 4, 10), (28, 7, 7), (-27, 8, 6), (6, -7, 9)):
            d = np.minimum(d, np.hypot((x - cx - dx * q), (y - cy - dy * q) * 1.15) / (r * q))
        nuv = (d < 1) & (y < cy + 9 * q)
        ram = np.where(nuv, R("nuvem"), ram)
        tom = np.where(nuv, np.where(y > cy + 5 * q, 3.4, np.where(y > cy + 1 * q, 4.4, 5.6)), tom)
    morro = 100 - 13 * np.sin(x * 0.017 + 0.6) - 6 * np.sin(x * 0.043 + 2)
    ram, tom = np.where(y > morro, R("pinho"), ram), np.where(y > morro, 5.2 + (y < morro + 2) * 0.8, tom)
    chao = 126 + 2 * np.sin(x * 0.05)
    g = y > chao
    m = suave(x, y * 2.2, 60, 51) * 0.6 + suave(x, y * 2.2, 18, 52) * 0.4
    ram, tom = np.where(g, R("grama"), ram), np.where(g, np.where(m > 0.6, 5.0, np.where(m < 0.38, 3.4, 4.2)), tom)
    lin = 168 + (suave(x, y * 0, 16, 53) - 0.5) * 7
    p = y > lin
    ram = np.where(p, R("rua"), ram)
    n = ruido(np.floor(x / 2), np.floor(y / 2), 54)
    tom = np.where(p, 4.2 + (suave(x, y * 2.5, 30, 55) > 0.58) * 0.7 - (n > 0.96) * 1.6 + (n < 0.03) - 1.5 * (y < lin + 2) - 0.9 * (np.abs(y - 200 - 2 * np.sin(x * 0.06)) < 1.5) - 0.7 * (np.abs(y - 184 - np.sin(x * 0.08)) < 1), tom)
    r = np.random.default_rng(12)
    for _ in range(170):
        a, b = int(r.uniform(3, w - 4)), int(r.uniform(132, 166))
        t = tom[b, a]
        for dx, dy in ((-2, -2), (-1, -1), (0, 0), (1, -1), (2, -3), (0, -2)):
            tom[b + dy, a + dx] = t - 1.1 if dy > -2 else t + 0.9
    img = np.zeros((h, w, 4), np.uint8)
    img[..., :3] = np.stack(_rampas)[ram, np.clip(np.round(tom), 0, 7).astype(int)]
    img[..., 3] = 255
    img = Image.fromarray(img)

    def cola(tex, px, py):
        base = Image.new("RGBA", img.size)
        base.paste(tex, (int(px), int(py)))
        img.alpha_composite(base)
    m0, base = muralha(w, 128.0, 262.0)
    cola(m0, 0, 128 - base)
    for k, (cx, cy) in enumerate(((14, 142), (48, 137), (150, 136), (178, 141), (338, 138), (370, 145))):
        a, b, c_ = arvore(31 + k * 7, ("mata", "pinho", "mata", "outono", "pinho", "mata")[k], 1.0)
        cola(a, cx - b, cy - c_)
    for k, (cx, cy) in enumerate(((88, 146), (214, 148), (306, 147))):
        a, b, c_ = moita(5 + k, (None, "vermelho", "amarelo")[k])
        cola(a, cx - b, cy - c_)
    c = Cena(384, 90, 0, 60)  # feno, barril e cavalete, de frente para a tela
    for cx, z in ((110, 0), (124, 0), (117, 8)):
        c.fardo(cx / 2 - 6, -cx / 2 - 4, z, 13, 8, 8)
    c.barril(332 / 2, -332 / 2); c.barril(344 / 2 + 2, -344 / 2 + 2, 0, 4.5, 9)
    cola(c.pintar()[0], 0, 158 - 60)
    # cerca: moiroes e duas ripas
    px = np.array(img)
    tab = np.stack(_rampas)[R("madeira")].astype(int)

    def ret(x0, y0, x1, y1, n_):
        px[y0:y1, max(x0, 0):x1, :3] = tab[n_]
    for yy in (150, 158):
        ret(0, yy - 1, w, yy + 4, 0); ret(0, yy, w, yy + 1, 6); ret(0, yy + 1, w, yy + 3, 4)
    for xx in range(6, w, 34):
        ret(xx - 1, 143, xx + 6, 168, 0); ret(xx, 144, xx + 5, 167, 4); ret(xx, 144, xx + 2, 167, 5); ret(xx, 144, xx + 5, 145, 6); ret(xx + 4, 146, xx + 5, 167, 2)
    return Image.fromarray(px).convert("RGB")


# --- objetos soltos (o jogo move ou acende) ------------------------------

def objetos(pasta):
    os.makedirs(pasta, exist_ok=True)
    n = 8  # estafermo girando
    folha = Image.new("RGBA", (64 * n, 72))
    for k in range(n):
        c = Cena(64, 72, 32, 62)
        c.caixa(-6, -1.5, 0, 12, 3, 3, liso("madeira", 0.4)); c.caixa(-1.5, -6, 0, 3, 12, 3, liso("madeira", 0.4)); c.caixa(-1.5, -1.5, 3, 3, 3, 36, tabuas("madeira_clara", 3))
        a = 2 * np.pi * k / n - np.pi / 4
        d, p = np.array([np.cos(a), np.sin(a), 0]), np.array([-np.sin(a), np.cos(a), 0])
        for s0, s1 in ((-17, 15),):
            for s in (1, -1):
                q = d * s0 + p * 1.2 * s + (0, 0, 38)
                c.face([q, q + d * (s1 - s0), q + d * (s1 - s0) + (0, 0, 3), q + (0, 0, 3)], liso("madeira", 0.6), p * s, q, d)
            q = d * s0 - p * 1.2 + (0, 0, 41)
            c.face([q, q + d * (s1 - s0), q + d * (s1 - s0) + p * 2.4, q + p * 2.4], liso("madeira_clara", 0.6), (0, 0, 1), q, d, p)
        for s in (1, -1):  # escudo
            q = d * 15 + d * 0.6 * s - p * 6.5 + (0, 0, 30)
            f = lambda u, v: (np.where((np.abs(u - 6.5) > 5.3) | (v > 15), R("ferro"), np.where(u < 6.5, R("vermelho"), R("branco"))), np.full(u.shape, 0.8), np.where(v > 7, True, np.abs(u - 6.5) < 6.5 * np.sqrt(np.clip(v / 7, 0, 1))), None)  # noqa: E731
            c.face([q, q + p * 13, q + p * 13 + (0, 0, 17), q + (0, 0, 17)], f, d * s, q, p, (0, 0, 1), tom=0.8)
        e = -d * 16
        c.cilindro(e[0], e[1], 30, 0.7, 8, liso("escuro", 1), None, 6); c.cilindro(e[0], e[1], 23, 3.2, 7, palha("couro", 5), liso("couro", 1), 10)
        folha.paste(c.pintar()[0], (64 * k, 0))
    folha.save(os.path.join(pasta, "estafermo.png"))
    c = Cena(32, 32, 16, 22); bigorna(c, 0, 0); c.pintar()[0].save(os.path.join(pasta, "bigorna.png"))
    c = Cena(40, 32, 20, 20); c.fardo(-7, -5, 0, 14, 10, 7); c.pintar()[0].save(os.path.join(pasta, "feno.png"))
    c = Cena(16, 84, 7, 78); c.caixa(-2.5, -2.5, 0, 5, 5, 3, liso("pedra", 0.8)); c.caixa(-1, -1, 3, 2, 2, 66, liso("madeira_escura", 1.4)); c.caixa(-1.5, -1.5, 69, 3, 3, 3, liso("ouro", 1)); c.pintar()[0].save(os.path.join(pasta, "mastro.png"))
    c = Cena(16, 36, 8, 31); c.caixa(-1.5, -1.5, 0, 3, 3, 18, tabuas("madeira", 3)); c.cilindro(0, 0, 17, 2, 4, liso("ferro", 0.4), liso("escuro"), 8, 3.4); c.pintar()[0].save(os.path.join(pasta, "tocha.png"))


if __name__ == "__main__":
    objetos(os.path.join(SAIDA, "objetos"))
    fundo_treino().save(os.path.join(os.path.dirname(SAIDA), "campo_treino", "fundo.png"), optimize=True)
    if "--fundo" in sys.argv:
        sys.exit()
    img = terreno()
    img.save(os.path.join(SAIDA, "chao", "mapa.png"), optimize=True)
    print("mapa:", img.size)
