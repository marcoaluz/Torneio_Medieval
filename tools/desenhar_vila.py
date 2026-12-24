"""Desenha os predios da vila (sem gastar credito): 9 predios, um quadro por
estagio, em game/art/sprites/vila/<nome>.png e as janelas acesas da noite em
<nome>_luz.png. Cada estagio e uma construcao diferente, do barraco de tabua ao
predio de pedra com torre. Rodar: python -E -P tools/desenhar_vila.py [nome ...]
"""
import json
import os
import sys
from concurrent.futures import ProcessPoolExecutor

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from arte_iso import *  # noqa: E402,F403

SAIDA = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "game", "art", "sprites", "vila")
DADOS = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "game", "data", "vila", "predios_arte.json")
W, H = 240, 248  # quadro
OX, OY = 114, 172  # onde fica o centro do terreno no quadro


def casa(c, x, y, w, d, h, teto, cor, parede="enxaimel", base=6, eixo="x", s=0, tel="telha", b=5):
    """Corpo com base de pedra, paredes e telhado de duas aguas. Devolve os planos (frente, lado, empena)."""
    par = {"enxaimel": lambda l, a, m=True: enxaimel(l, a, 17, semente=s, meio=m), "tabua": lambda l, a, m=True: tabuas("madeira", 6, semente=s),
           "tora": lambda l, a, m=True: tabuas("madeira_clara", 6, True, s), "pedra": lambda l, a, m=True: pedra("pedra", 6, 11, s), "reboco": lambda l, a, m=True: reboco("reboco", s),
           "pedra_quente": lambda l, a, m=True: pedra("pedra_quente", 6, 11, s, 0)}[parede]
    if base:
        c.caixa(x - 1, y - 1, 0, w + 2, d + 2, base, pedra("pedra", 5, 9, s + 1))
    fr, la = c.caixa(x, y, base, w, d, h, par(w, h), lado=par(d, h))
    cob = telha(cor, semente=s) if tel == "telha" else palha("palha", 12, s)
    em = c.telhado(x, y, base + h, w, d, teto, cob, eixo, b, b, par(d if eixo == "x" else w, teto, False), "madeira_escura" if tel == "telha" else "madeira")
    return fr, la, em


def porta_em(c, plano, u, w, h, cor="madeira", moldura="pedra", dupla=False, degrau=True, arco=True):
    c.pendurar(((plano[0][0], plano[0][1], 0), plano[1], plano[2]), u, 0, w, h, porta(w, h, cor, moldura, arco, dupla), 1.3)
    if degrau:
        o, U, n = (np.array(k, float) for k in plano)
        c.barra(np.array([o[0], o[1], 0]) + U * (u - 1) + n * 1.2, U * (w + 2), n * 4, 2, liso("pedra", 0.8))


def chamine(c, x, y, z, h, l=9, cor="pedra"):
    c.caixa(x, y, z, l, l, h, pedra(cor, 5, 7, 3))
    c.caixa(x - 1, y - 1, z + h, l + 2, l + 2, 3, liso("pedra", 0.8))
    c.caixa(x + 2, y + 2, z + h + 3, l - 4, l - 4, 0.5, liso("escuro", -1))
    mx, my = x + l / 2, y + l / 2
    c.fumaca = [round(mx - my + OX), round((mx + my) / 2 - (z + h + 4) + OY)]


def torre(c, x, y, l, h, cor, s=0, teto=26, ameia=False, parede="pedra"):
    fr, la = c.caixa(x, y, 0, l, l, h, pedra(parede, 6, 9, s))
    c.caixa(x - 1.5, y - 1.5, h, l + 3, l + 3, 3, liso("pedra", 0.6))
    if ameia:
        c.ameias(x - 1.5, y - 1.5, h + 3, l + 3, l + 3, liso("pedra", 0.5), 4, 5)
    else:
        c.piramide(x, y, h + 3, l, l, teto, telha(cor, 5, 6, s))
    return fr, la


def estandarte(c, plano, u, v, cor, cor2="ouro", w=10, h=20, simbolo="losango"):
    o, U, n = (np.array(k, float) for k in plano)
    c.barra(o + U * (u - 1) + n * 0 + np.array([0, 0, v + h]), U * (w + 2), n * 2, 1.5, liso("madeira_escura", 1))
    c.pendurar(plano, u, v, w, h, pano(cor, cor2, w, h, "ponta", 0, simbolo), 1.4, True)


def toldo(c, x, y, z, w, d, queda, cor, cor2="branco"):
    """Toldo listrado na frente (+y) com franja e dois paus."""
    V = np.array([0, -d, queda], float)
    mat = lambda u, v: (np.where(np.floor(u / 6) % 2 < 1, R(cor), R(cor2)), np.zeros(u.shape), None, None)  # noqa: E731
    c.face([(x, y + d, z - queda), (x + w, y + d, z - queda), (x + w, y, z), (x, y, z)], mat, (0, queda, d), (x, y + d, z - queda), (1, 0, 0), V / np.linalg.norm(V))
    fr = lambda u, v: (np.where(np.floor(u / 6) % 2 < 1, R(cor), R(cor2)), np.full(u.shape, -0.4), v > 2 - 2 * np.sqrt(np.clip(1 - ((u % 6) / 3 - 1) ** 2, 0, 1)), None)  # noqa: E731
    c.face([(x, y + d, z - queda - 4), (x + w, y + d, z - queda - 4), (x + w, y + d, z - queda), (x, y + d, z - queda)], fr, (0, 1, 0), (x, y + d, z - queda - 4), (1, 0, 0), (0, 0, 1))
    c.face([(x + w, y + d, z - queda), (x + w, y, z), (x + w, y, z - queda * 0.4)], liso(cor, 0.8), (1, 0, 0))
    for xx in (x + 1, x + w - 3):
        c.caixa(xx, y + d - 2, 0, 2, 2, z - queda, liso("madeira", 0.5))


def bancada(c, x, y, w, d, itens, h=9):
    c.caixa(x, y, 0, w, d, h, tabuas("madeira", 5), tabuas("madeira_clara", 4, True))
    for k, cor in enumerate(itens):
        px = x + 2 + k * (w - 4) / max(len(itens), 1)
        c.caixa(px, y + 1.5, h, (w - 4) / len(itens) - 1, d - 3, 2.5, lambda u, v, r=R(cor): (np.full(u.shape, r), (ruido(np.floor(u / 2), np.floor(v / 2)) - 0.3) * 2.4, None, None))


def bigorna(c, x, y):
    c.cilindro(x, y, 0, 5, 6, tabuas("madeira", 3), liso("madeira_clara"), 10)
    c.caixa(x - 2, y - 2, 6, 4, 4, 3, liso("ferro", -0.6))
    c.caixa(x - 6, y - 2.5, 9, 12, 5, 4, liso("ferro", 0.4), liso("ferro", 1.8))


def escudo_parede(c, plano, u, v, cor, cor2):
    def f(a, b):
        w, h = 9, 11
        m = np.where(b > h * 0.45, np.abs(a - w / 2) < w / 2, np.abs(a - w / 2) < w / 2 * np.sqrt(np.clip(b / (h * 0.45), 0, 1)))
        bor = (np.abs(a - w / 2) > w / 2 - 1) | (b > h - 1)
        return np.where(bor, R("ferro"), np.where(a < w / 2, R(cor), R(cor2))), np.where(bor, 1.2, 0.6), m, None
    c.pendurar(plano, u, v, 9, 11, f, 1.0)


# ---------------------------------------------------------------- predios

def casa_senhorial(c, e):
    cor = "vermelho"
    if e == 0:
        fr, la, em = casa(c, -34, -24, 66, 46, 26, 28, cor, "tora", 5)
        porta_em(c, fr, 26, 14, 21, "madeira_escura")
        c.janela(fr, 8, 8, 9, 11, folhas="vermelho"); c.janela(fr, 49, 8, 9, 11, folhas="vermelho")
        c.janela(la, 18, 9, 9, 11); chamine(c, 6, -14, 44, 24)
        c.barril(40, 30); c.fardo(-40, 32)
    elif e == 1:
        fr, la, em = casa(c, -36, -26, 70, 50, 32, 30, cor, "enxaimel", 8)
        porta_em(c, fr, 28, 15, 25)
        for u in (9, 51):
            c.janela(fr, u, 11, 10, 13, folhas="azul", flor=True)
        c.janela(la, 8, 11, 9, 13); c.janela(la, 32, 11, 9, 13); c.janela(em, 20, 6, 9, 11, True)
        chamine(c, 8, -16, 52, 26); c.bandeira(-30, -1, 66, 26, "vermelho", "ouro")
        c.barril(42, 32)
    elif e == 2:
        fr, la, em = casa(c, -30, -26, 66, 50, 38, 32, cor, "enxaimel", 12, s=2)
        porta_em(c, fr, 26, 16, 28)
        for u in (7, 48):
            c.janela(fr, u, 14, 10, 14, folhas="azul", flor=True)
        c.janela(la, 8, 14, 9, 14); c.janela(la, 32, 14, 9, 14); c.janela(em, 20, 7, 10, 12, True)
        a, b = torre(c, -52, -6, 26, 76, cor, 4, 34)
        c.janela(a, 8, 48, 9, 14, True); c.janela(a, 8, 18, 9, 12, True); estandarte(c, b, 8, 40, "vermelho")
        chamine(c, 14, -16, 62, 26)
    elif e == 3:
        fr, la, em = casa(c, -28, -26, 68, 50, 46, 34, cor, "pedra", 10, s=3)
        porta_em(c, fr, 25, 18, 31, dupla=True)
        for u in (7, 51):
            c.janela(fr, u, 12, 10, 14, True, flor=True)
        for u in (7, 28, 51):
            c.janela(fr, u, 32 if u != 28 else 30, 10, 12, True)
        for u in (9, 32):
            c.janela(la, u, 26, 9, 14, True)
        c.janela(em, 19, 8, 12, 13, True)
        a, b = torre(c, -54, -4, 28, 88, cor, 4, 38)
        c.janela(a, 9, 60, 10, 15, True); c.janela(a, 9, 26, 10, 13, True); estandarte(c, b, 9, 44, "vermelho", h=24)
        chamine(c, 20, -16, 70, 26); c.bandeira(-40, 10, 128, 18, "vermelho", "ouro")
    else:
        fr, la, em = casa(c, -26, -26, 64, 50, 54, 36, cor, "pedra", 10, s=3)
        porta_em(c, fr, 22, 20, 34, dupla=True)
        for u in (6, 48):
            c.janela(fr, u, 12, 10, 15, True, flor=True)
        for u in (6, 27, 48):
            c.janela(fr, u, 37, 10, 14, True)
        for u in (18,):
            c.janela(la, u, 30, 10, 15, True); c.janela(la, u, 8, 10, 14, True)
        c.janela(em, 18, 9, 13, 14, True)
        a, b = torre(c, -54, -6, 30, 96, cor, 4, 38)
        c.janela(a, 10, 72, 10, 16, True); c.janela(a, 10, 34, 10, 14, True); estandarte(c, b, 10, 52, "vermelho", h=26)
        a, b = torre(c, 32, 14, 20, 62, cor, 6, 30)
        c.janela(a, 6, 40, 8, 12, True); c.janela(b, 6, 40, 8, 12, True); estandarte(c, a, 5, 12, "vermelho", h=20)
        c.bandeira(-39, 9, 134, 16, "vermelho", "ouro"); c.bandeira(42, 24, 96, 12, "ouro", "vermelho")


def estabulo(c, e):
    cor = "azul"
    c.face([(-52, -40, 0), (52, -40, 0), (52, 42, 0), (-52, 42, 0)], solo("areia", 104, 82, 1, 4, "terra"), (0, 0, 1), (-52, -40, 0), (1, 0, 0), (0, 1, 0), sombra=False)
    par = ("tabua", "enxaimel", "enxaimel", "pedra")[e]
    w, d, h, t = [(62, 30, 20, 20), (70, 32, 24, 22), (76, 34, 26, 24), (78, 36, 30, 26)][e]
    fr, la, em = casa(c, -w / 2 - 4, -34, w, d, h, t, cor, par, (3, 5, 6, 8)[e], s=e)
    n = (2, 3, 3, 3)[e]
    for k in range(n):
        u = 6 + k * (w - 8) / n
        l = 15
        a = h - 1
        c.pendurar(((fr[0][0], fr[0][1], 0), fr[1], fr[2]), u, 0, l, a, vao(l, a, "madeira_clara" if e < 3 else "pedra_quente"), 1.2)
        c.pendurar(((fr[0][0], fr[0][1], 0), fr[1], fr[2]), u + 2, 0, l - 4, a * 0.42, tabuas("madeira_clara", 4, True, k), 2.2)
    c.janela(la, 10, 8, 8, 10)
    if e >= 1:
        c.pendurar(em, d / 2 - 5, 4, 10, 11, porta(10, 11, "madeira", "madeira_clara", False), 0.5)
    if e >= 2:
        for k in range(2):
            estandarte(c, fr, 4 + (w - 8) / n * (k + 1) - 5, 6, cor, h=17, w=7)
        c.bandeira(-w / 2 + 2, -34 + d / 2, h + t + 6, 20, cor, "ouro", simbolo="losango")
    if e == 3:
        a, b = torre(c, 26, -38, 20, 56, cor, 5, 26)
        c.janela(a, 6, 36, 8, 12, True); c.janela(b, 6, 36, 8, 12, True)
    c.cerca(-50, -36, 100, 76, "madeira_clara" if e < 3 else "branco", abre=("y1", 40, 62))
    c.fardo(28, 6); c.fardo(30, 16)
    if e:
        c.fardo(29, 9, 8, 11, 7, 7)
    c.caixa(-42, 14, 0, 9, 18, 6, tabuas("madeira", 4), lambda u, v: (np.full(u.shape, R("azul")), np.where((u > 1.5) & (u < 7.5) & (v > 1.5) & (v < 16.5), 1.0, -1.0), None, None))
    if e < 3:
        c.barril(-40, 4)


def campo_treino(c, e):
    cor = "verde"
    c.face([(-54, -42, 0), (54, -42, 0), (54, 44, 0), (-54, 44, 0)], solo("areia", 108, 86, 5, 4, "terra"), (0, 0, 1), (-54, -42, 0), (1, 0, 0), (0, 1, 0), sombra=False)
    par = ("tabua", "enxaimel", "enxaimel", "pedra")[e]
    w, d, h, t = [(36, 28, 20, 18), (40, 30, 24, 20), (44, 30, 32, 22), (46, 32, 36, 24)][e]
    fr, la, em = casa(c, -46, -38, w, d, h, t, cor, par, 4 + e, s=e + 3)
    porta_em(c, fr, w - 18, 13, h - 1 if e < 2 else 23)
    c.janela(fr, 6, 7, 9, 11, folhas="verde" if e else None)
    c.janela(la, 9, 7 if e < 2 else 16, 9, 11)
    # cavalete de armas
    x = 6
    c.caixa(x, -36, 0, 2, 3, 14, liso("madeira", 0.4)); c.caixa(x + 26, -36, 0, 2, 3, 14, liso("madeira", 0.4)); c.caixa(x, -36, 11, 28, 2, 2, liso("madeira_clara", 0.6))
    for k in range(5):
        c.caixa(x + 4 + k * 5, -34, 0, 1.5, 1.5, 20 + (k % 2) * 6, liso("madeira_clara", 1)); c.caixa(x + 3.5 + k * 5, -34.5, 20 + (k % 2) * 6, 2.5, 2.5, 4, liso("ferro", 2))
    # alvos de palha
    for k in range(1 + (e > 1)):
        y = -22 + k * 20
        def alvo(u, v):
            r = np.hypot(u - 8, v - 8)
            return np.where(r < 2.2, R("ouro"), np.where((r < 4.4), R("vermelho"), np.where(r < 6.4, R("branco"), R("palha")))), np.where(r > 7, -0.6, 1.0), r < 8, None
        c.caixa(43, y + 1, 0, 2, 2, 9, liso("madeira")); c.caixa(43, y + 13, 0, 2, 2, 9, liso("madeira"))
        c.face([(47, y + 16, 6), (47, y, 6), (45, y, 22), (45, y + 16, 22)], alvo, (1, 0, 0.12), (47, y + 16, 6), (0, -1, 0), (0, 0, 1), tom=2.0)
    if e >= 1:
        c.bandeira(-44, 40, 0, 40, cor, "ouro")
    if e >= 2:
        estandarte(c, fr, w - 29, h - 20, cor, w=8, h=17); c.bandeira(50, 40, 0, 40, cor, "ouro")
    if e == 3:
        a, b = torre(c, -52, -14, 18, 50, cor, 2, 24)
        c.janela(a, 5, 30, 8, 12, True); c.janela(b, 5, 30, 8, 12, True)
    c.cerca(-52, -40, 104, 82, "madeira" if e < 2 else "madeira_clara", abre=("y1", 44, 68), h=(11, 13, 13, 14)[e])


def ferreiro(c, e):
    cor = "ardosia"
    par = ("tabua", "enxaimel", "pedra", "pedra")[e]
    w, d, h, t = [(62, 44, 24, 26), (64, 46, 28, 28), (66, 48, 32, 30), (70, 50, 38, 32)][e]
    fr, la, em = casa(c, -50, -30, w, d, h, t, cor, par, 7, s=e + 6)
    c.pendurar(((fr[0][0], fr[0][1], 0), fr[1], fr[2]), 8, 0, 22, h + 2, vao(22, h + 2, "pedra", True), 1.2)
    c.janela(la, 14, 8, 10, 12, arco=e > 1)
    c.caixa(-50 + w - 2, -28, 0, 15, 20, 34 + e * 5, pedra("pedra", 6, 9, 9)); chamine(c, -50 + w, -24, 34 + e * 5, 26 + e * 4, 11)
    # telheiro da bancada
    c.caixa(16, 32, 0, 2.5, 2.5, 22, liso("madeira", 0.4)); c.caixa(40, 32, 0, 2.5, 2.5, 22, liso("madeira", 0.4)); c.caixa(40, 2, 0, 2.5, 2.5, 22, liso("madeira", 0.4))
    V = np.array([0, -34, 10.0])
    c.face([(12, 37, 21), (46, 37, 21), (46, 3, 31), (12, 3, 31)], telha(cor, semente=4) if e else tabuas("madeira", 6), (0, 10, 34), (12, 37, 21), (1, 0, 0), V / np.linalg.norm(V))
    c.par_y(12, 37, 18, 34, 3, liso("madeira", 1.2)); c.face([(46, 37, 18), (46, 3, 28), (46, 3, 31), (46, 37, 21)], liso("madeira", 1.2), (1, 0, 0))
    bigorna(c, 28, 42)
    bancada(c, 18, 8, 20, 8, ["ferro", "brasa", "ferro"])
    c.barril(-44, 24, r=5); c.barril(-34, 27, r=4.5, h=9)
    if e >= 1:
        escudo_parede(c, fr, w - 12, 12, "ferro", "vermelho")
    if e >= 2:
        c.caixote(-58, 4, l=10); c.caixote(-57, 5, 8, 8, 6)
        estandarte(c, em, d / 2 - 5, 0, "ardosia", "brasa", 9, 16)
    if e == 3:
        c.janela(fr, 36, 10, 10, 14, True); c.bandeira(-46, -5, h + t + 8, 20, "laranja", "ouro")


def armeiro(c, e):
    cor = "verde"
    par = ("tabua", "enxaimel", "enxaimel", "pedra")[e]
    w, d, h, t = [(66, 42, 24, 27), (70, 44, 28, 29), (72, 46, 36, 31), (74, 46, 42, 33)][e]
    fr, la, em = casa(c, -40, -34, w, d, h, t, cor, par, 6, "x", e + 11)
    porta_em(c, fr, 6, 14, 23)
    if e >= 2:
        for u in (8, 27, 46):
            c.janela(fr, u, 23, 9, 11, folhas="verde" if e == 2 else None, arco=e == 3)
    # vitrine: capacete, escudos e espadas na parede
    vit = lambda u, v: (np.where((u < 2) | (u > 28) | (v < 2) | (v > 14), R("madeira_clara"), R("escuro")), np.where((u < 2) | (u > 28) | (v < 2) | (v > 14), 0.5, -0.6), None, None)  # noqa: E731
    c.pendurar(fr, 26, 4, 30, 16, vit, 0.4)
    escudo_parede(c, fr, 29, 6, "vermelho", "branco"); escudo_parede(c, fr, 39, 6, "azul", "ouro")
    esp = lambda u, v: (np.where(v < 4, R("ouro"), R("ferro")), np.where(v < 4, 1.0, 2.4), (np.abs(u - 2.5) < 1) | ((v > 3) & (v < 5)), None)  # noqa: E731
    c.pendurar(fr, 49, 5, 5, 13, esp, 1.0)
    toldo(c, -14, 9, 27 if e < 2 else 26, 32, 13, 8, cor)
    c.janela(la, 14, 9, 10, 12, arco=e == 3)
    # manequim com armadura
    def boneco(x, y, tec):
        c.cilindro(x, y, 0, 1.2, 9, liso("madeira"), lados=8); c.cilindro(x, y, 7, 3.4, 5, liso(tec, 0.4), lados=10, r2=4.6); c.cilindro(x, y, 12, 4.8, 6, liso("ferro", 0.9), liso("ferro", 1.5), 10, 3.6); c.cilindro(x, y, 18.5, 2.8, 4, liso("ferro", 1.2), lados=10); c.cilindro(x, y, 22.5, 2.8, 3, liso("ferro", 1.6), lados=10, r2=0.8)
    boneco(-32, 26, "vermelho")
    if e >= 1:
        boneco(34, 20, "azul"); c.caixote(38, -4, l=9)
    c.barril(30, 32) if e < 2 else bancada(c, 22, 26, 20, 8, ["ferro", "vermelho", "ferro", "ouro"])
    chamine(c, -28, -22, h + 14, 26)
    if e >= 2:
        estandarte(c, em, d / 2 - 5, 0, cor, "ouro", 10, 18)
    if e == 3:
        a, b = torre(c, 32, -38, 20, 66, cor, 8, 28); c.janela(a, 6, 44, 8, 13, True); c.janela(b, 6, 44, 8, 13, True); estandarte(c, b, 5, 14, cor)


def loja(c, e):
    cor = "amarelo"
    par = ("tabua", "enxaimel", "enxaimel", "pedra_quente")[e]
    w, d, h, t = [(62, 42, 24, 28), (66, 44, 28, 30), (66, 46, 38, 32), (70, 48, 42, 34)][e]
    fr, la, em = casa(c, -42, -34, w, d, h, t, cor, par, 6, "y" if e >= 2 else "x", e + 15)
    porta_em(c, fr, 5, 14, 22, "madeira_escura")
    toldo(c, -14, d - 34, 25, 34, 16, 9, "vermelho")
    bancada(c, -11, 20, 28, 8, ["vermelho", "laranja", "folha", "amarelo"])
    c.janela(la, 14, 9, 10, 12, folhas="vermelho", flor=e > 0)
    if e >= 2:
        for u in ((9, w - 19)):
            c.janela(fr, u, 24, 10, 12, folhas="vermelho", flor=True)
        c.janela(em, w / 2 - 6, 5, 12, 14, True)
    c.caixote(28, 12, l=10); c.caixote(29, 13, 8, 8, 6); c.barril(34, -6); c.barril(34, 4, r=4.5, h=9)
    c.barril(-38, 22, r=4.5)
    # placa pendurada
    c.caixa(-43, d - 34, 27, 2, 12, 2, liso("madeira_escura", 1))
    def moeda(u, v):
        r = np.hypot(u - 5, v - 5)
        return np.where(r < 3.4, R("ouro"), R("madeira_escura")), np.where(r < 3.4, 1.4, 0.4), None, None
    c.face([(-41, d - 23, 16), (-41, d - 33, 16), (-41, d - 33, 26), (-41, d - 23, 26)], moeda, (1, 0, 0), (-41, d - 23, 16), (0, -1, 0), (0, 0, 1), tom=1.8)
    if e >= 1:
        c.bandeira(-38, -13 if e < 2 else -32, h + t * (1 if e < 2 else 0.2) + 6, 22, cor, "vermelho")
    if e == 3:
        a, b = torre(c, 24, -34, 20, 62, cor, 8, 28, parede="pedra_quente"); c.janela(a, 6, 42, 8, 13, True); c.janela(b, 6, 42, 8, 13, True)


def salao_liga(c, e):
    cor = "roxo"
    par = ("tora", "enxaimel", "pedra", "pedra_quente")[e]
    w, d, h, t = [(46, 50, 26, 30), (48, 54, 32, 34), (50, 56, 38, 38), (54, 58, 44, 42)][e]
    fr, la, em = casa(c, -28, -32, w, d, h, t, cor, par, 8, "y", e + 21)
    porta_em(c, fr, w / 2 - 9, 18, 27, "madeira_escura", dupla=True)
    estandarte(c, fr, 3, 8, cor, h=20, w=9); estandarte(c, fr, w - 12, 8, cor, h=20, w=9)
    def rosa(u, v):
        r = np.hypot(u - 8, v - 8)
        a = np.floor((np.arctan2(v - 8, u - 8) + np.pi) / (np.pi / 4))
        v_ = (r < 6.4) & (r > 1.6)
        return np.where(r >= 6.4, R("pedra"), np.where(r <= 1.6, R("ouro"), np.where(a % 2 < 1, R("azul"), R("vermelho")))), np.where(r >= 6.4, 1.0, 1.3), r < 8, v_
    c.pendurar(em, w / 2 - 8, 1 + e, 16, 16, rosa, 0.6)
    for u in range(3):
        c.janela(la, 6 + u * (d - 14) / 2.4, 10, 8, 15 + e, True)
    # trofeu dourado na frente
    c.caixa(-42, 24, 0, 11, 11, 6, pedra("pedra", 3, 6)); c.cilindro(-36.5, 29.5, 6, 2.4, 2, liso("ouro"), lados=10); c.cilindro(-36.5, 29.5, 8, 1, 3, liso("ouro", 1), lados=8); c.cilindro(-36.5, 29.5, 11, 1.8, 6, liso("ouro", 0.8), liso("ouro", -1), 12, 4.6)
    if e >= 1:
        c.bandeira(-4 if e < 2 else -3, 24, h + t + 6, 20, cor, "ouro")
    if e >= 2:
        for x in ((-38,) if e == 2 else (-38, 20)):
            a, b = torre(c, x, 8, 18, 60 + e * 5, cor, 5, 30); c.janela(a, 5, 42, 8, 13, True); c.janela(b, 5, 42, 8, 13, True)
    if e == 0:
        c.barril(30, 28); c.caixote(26, 30, l=8)


def guilda(c, e):
    cor = "azul"
    par = ("enxaimel", "enxaimel", "pedra", "pedra")[e]
    w, d, h, t = [(54, 42, 30, 28), (56, 44, 40, 30), (58, 46, 42, 30), (58, 46, 50, 32)][e]
    fr, la, em = casa(c, -34, -28, w, d, h, t, cor, par, 8 + e, "x", e + 27)
    porta_em(c, fr, w / 2 - 8, 17, 26, dupla=True)
    for u in (5, w - 15):
        c.janela(fr, u, 10, 10, 13, arco=e > 1, folhas="azul" if e < 2 else None)
        if e:
            c.janela(fr, u, 27 + e, 10, 11, arco=e > 1)
    c.janela(la, 7, 12, 9, 13, arco=e > 1); c.janela(la, 27, 12, 9, 13, arco=e > 1); c.janela(em, d / 2 - 5, 6, 10, 12, True)
    # agua-furtada com empena propria
    g = c.telhado(-34 + w / 2 - 9, 2, 8 + e + h + 4, 18, 14, 15, telha(cor, semente=7), "y", 3, 2, reboco("reboco", 3))
    c.janela(g, 5, 1, 8, 9, True)
    chamine(c, -26, -18, h + 22, 24)
    escudo_parede(c, fr, w / 2 - 4.5, 28, "azul", "ouro") if e == 0 else None
    # poste de avisos
    c.caixa(-46, 22, 0, 2, 2, 17, liso("madeira")); c.caixa(-46, 36, 0, 2, 2, 17, liso("madeira"))
    pap = lambda u, v: (np.where(((u % 6) > 1) & ((v % 7) > 2) & (ruido(np.floor(u / 6), np.floor(v / 7)) > 0.25), R("branco"), R("madeira_clara")), np.full(u.shape, 0.9), None, None)  # noqa: E731
    c.face([(-43.5, 39, 7), (-43.5, 21, 7), (-43.5, 21, 21), (-43.5, 39, 21)], pap, (1, 0, 0), (-43.5, 39, 7), (0, -1, 0), (0, 0, 1), tom=1.6)
    if e >= 2:
        a, b = torre(c, 20, -34, 22, 74, cor, 5, 30, ameia=e == 2); c.janela(a, 7, 54, 8, 13, True); c.janela(b, 7, 54, 8, 13, True); estandarte(c, b, 6, 22, cor, h=22)
    if e == 3:
        a, b = torre(c, -48, -2, 20, 66, cor, 9, 28); c.janela(a, 6, 44, 8, 13, True); estandarte(c, a, 5, 14, cor, h=22)
        c.bandeira(31, -23, 102, 20, cor, "ouro")


def arena(c, e):
    cor = "roxo"
    X, Y, w, d = -66, -44, 124, 88
    c.face([(X, Y, 0), (X + w, Y, 0), (X + w, Y + d, 0), (X, Y + d, 0)], solo("areia", w, d, 3, 1, "terra"), (0, 0, 1), (X, Y, 0), (1, 0, 0), (0, 1, 0), sombra=False)
    cores = ["vermelho", "azul", "amarelo", "verde"]
    # arquibancada coberta no fundo (de frente para a luz)
    ga, lw = 8 + e * 2, w - 24
    nd = (2, 3, 3, 4, 4)[e]
    par = tabuas("madeira", 6) if e < 2 else pedra("pedra", 6, 10, 2)
    for k in range(nd):
        c.caixa(X + 12, Y + 2 + (nd - 1 - k) * 6 - 0, 0, lw, 6, 6 + k * 5, par, tabuas("madeira_clara", 3, True))
        for p in range(int(lw // 7)):  # publico
            if ruido(p, k, e) > 0.25:
                x, y, z = X + 14 + p * 7, Y + 3 + (nd - 1 - k) * 6, 6 + k * 5
                c.caixa(x, y, z, 4, 3, 5, liso(cores[int(ruido(p, k, 3) * 4)], 0.3)); c.caixa(x + 0.7, y + 0.3, z + 5, 2.6, 2.4, 3, liso("areia" if ruido(p, k, 9) > 0.3 else "couro", 0.9))
    fundo = 6 + nd * 5 + 18
    if e == 0:
        for k in range(4):
            c.bandeira(X + 12 + k * (lw - 2) / 3, Y, 0, 40, cores[k], "ouro", 13, 9)
    for k in range(5 if e else 0):
        x = X + 12 + k * (lw - 2) / 4
        c.caixa(x, Y + 1, 0, 2, 2, fundo, liso("madeira", 0.4))
    V = np.array([0, -24, 9.0])
    tol = lambda u, v: (np.where(np.floor(u / 10) % 2 < 1, R(cor), R("branco")), np.where(np.floor(u) % 10 < 1, -0.8, 0.0), None, None)  # noqa: E731
    if e:
        c.face([(X + 8, Y + 24, fundo - 6), (X + 8 + lw + 8, Y + 24, fundo - 6), (X + 16 + lw, Y - 2, fundo + 4), (X + 8, Y - 2, fundo + 4)], tol, (0, 10, 26), (X + 8, Y + 24, fundo - 6), (1, 0, 0), V / np.linalg.norm(V))
    fr = lambda u, v: (np.where(np.floor(u / 10) % 2 < 1, R(cor), R("branco")), np.full(u.shape, -0.3), v > 2.5 - 2.5 * np.sqrt(np.clip(1 - ((u % 10) / 5 - 1) ** 2, 0, 1)), None)  # noqa: E731
    if e:
        c.face([(X + 8, Y + 24, fundo - 12), (X + 16 + lw, Y + 24, fundo - 12), (X + 16 + lw, Y + 24, fundo - 6), (X + 8, Y + 24, fundo - 6)], fr, (0, 1, 0), (X + 8, Y + 24, fundo - 12), (1, 0, 0), (0, 0, 1))
    for x in (X + 9, X + 12 + lw) if e else ():
        c.caixa(x, Y + 22, 0, 2, 2, fundo - 7, liso("madeira", 0.4))
    for k in range(3 + (e > 2) if e else 0):
        c.bandeira(X + 14 + k * (lw - 6) / (2 + (e > 2)), Y, fundo + 2, 14 + e * 2, cores[k], "ouro", 13, 9)
    # cerca da justa no meio, com panos
    ly = Y + 56
    for k in range(7):
        c.caixa(X + 14 + k * 15, ly, 0, 2.5, 2.5, 11, liso("madeira_clara", 0.5))
    c.caixa(X + 14, ly, 9, 93, 2.5, 2.5, liso("branco", 0.4))
    c.pendurar(((X + 16, ly + 2.5, 0), (1, 0, 0), (0, 1, 0)), 0, 2, 89, 8, lambda u, v: (np.where(np.floor(u / 11) % 2 < 1, R(cor), R("ouro")), np.where((u % 11) < 1, -1.0, 0.4), v > 1.5 * (np.floor(u / 3) % 2), None), 0.3, True)
    # mureta em volta
    if e < 2:
        c.cerca(X, Y, w, d, "madeira", 13, 12, abre=("y1", 48, 76))
    else:
        mt = pedra("pedra", 5, 9, 7)
        c.caixa(X, Y + 28, 0, 4, d - 28, 12, mt); c.caixa(X, Y + d - 4, 0, 46, 4, 12, mt); c.caixa(X + 78, Y + d - 4, 0, w - 78, 4, 12, mt); c.caixa(X + w - 4, Y + 28, 0, 4, d - 28, 12, mt)
        for x in (X + 40, X + 78):
            a, _ = torre(c, x, Y + d - 8, 10, 26 + e * 3, cor, 5, 14)
            if e >= 3:
                estandarte(c, a, 1, 6, cor, w=8, h=18)
    if e == 4:
        for x in (X - 2, X + w - 14):
            a, b = torre(c, x, Y - 2, 16, 62, cor, 7, 28); c.janela(a, 4, 42, 8, 12, True); c.janela(b, 4, 42, 8, 12, True)


PREDIOS = {"casa_senhorial": (casa_senhorial, 5), "estabulo": (estabulo, 4), "campo_treino": (campo_treino, 4), "ferreiro": (ferreiro, 4), "arena": (arena, 5),
           "armeiro": (armeiro, 4), "loja": (loja, 4), "salao_liga": (salao_liga, 4), "guilda": (guilda, 4)}


def _um(a):
    nome, e = a
    c = Cena(W, H, OX, OY)
    PREDIOS[nome][0](c, e)
    img, luz = c.pintar()
    a, b, x, y = img.getchannel("A").point(lambda v: 255 * (v > 200)).getbbox()
    return nome, e, (img, luz), getattr(c, "fumaca", None), [a, b, x - a, y - b]


if __name__ == "__main__":
    pedidos = [a for a in sys.argv[1:] if a in PREDIOS] or list(PREDIOS)
    lista = [(n, e) for n in pedidos for e in range(PREDIOS[n][1])]
    folhas = {n: (Image.new("RGBA", (W * PREDIOS[n][1], H)), Image.new("RGBA", (W * PREDIOS[n][1], H))) for n in pedidos}
    dados = {n: {"fumaca": [], "recorte": []} for n in pedidos}
    with ProcessPoolExecutor(3) as ex:
        for n, e, (img, luz), fumaca, recorte in ex.map(_um, lista):
            dados[n]["fumaca"].append(fumaca); dados[n]["recorte"].append(recorte)
            folhas[n][0].paste(img, (e * W, 0)); folhas[n][1].paste(luz, (e * W, 0))
    for n, (a, b) in folhas.items():
        a.save(os.path.join(SAIDA, n + ".png")); b.save(os.path.join(SAIDA, n + "_luz.png"))
    antes = json.load(open(DADOS, encoding="utf-8"))["predios"] if os.path.exists(DADOS) else {}
    antes.update(dados)
    with open(DADOS, "w", encoding="utf-8", newline="\n") as f:
        json.dump({"versao": 1, "_nota": "Gerado por tools/desenhar_vila.py (nao editar): chao = onde fica o centro do terreno no quadro; por predio e estagio, o ponto da chamine (ou null) e o recorte [x, y, largura, altura] do desenho.",
                   "quadro": [W, H], "chao": [OX, OY], "predios": antes}, f, ensure_ascii=False)
        f.write("\n")
    print("vila: %d predios, %d quadros" % (len(folhas), len(lista)))
