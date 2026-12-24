"""Desenhador isometrico em pixel art (sem servico pago): monta a cena com
faces planas em 3D e pinta pixel a pixel, sem suavizar.

Projecao 2:1: tela_x = x - y, tela_y = (x + y) / 2 - z. O x do mundo desce para
a direita, o y desce para a esquerda e o z sobe; 1 unidade = 1 pixel. Quem olha
ve as faces +x (direita, na sombra), +y (esquerda, na luz) e o topo.

Cada material devolve uma rampa de cor (8 tons, do contorno ao brilho) e um
desvio de tom por pixel; a luz, a sombra projetada e os contornos somam tons.
No fim o tom e arredondado: por isso a imagem so tem cores da paleta.
Usado por tools/desenhar_vila.py. Rodar com python -E -P (numpy e Pillow).
"""
import numpy as np
from PIL import Image

LUZ = np.array([-0.35, 0.55, 0.75])
LUZ = LUZ / np.linalg.norm(LUZ)
SOL = np.array([-0.32, 0.30, 1.0])  # direcao da sombra projetada (mais alta que LUZ: sombra curta)
SOL = SOL / np.linalg.norm(SOL)
OLHO = np.array([1.0, 1.0, 1.0])
CONTORNO = (43, 27, 38)
SOMBRA_CHAO = (38, 24, 58, 105)

_nomes = {}
_rampas = []


def _hex(c):
    return np.array([int(c[i:i + 2], 16) for i in (0, 2, 4)], float)


def rampa(nome, base, luz="fff0c8", sombra="261838"):
    """Rampa de 8 tons: escurece puxando para o roxo e clareia para o creme."""
    b, l, s = _hex(base), _hex(luz), _hex(sombra)
    tons = []
    for i in range(8):
        k = (i - 4) / 4.0
        tons.append(b + (s - b) * (-k * 0.86) if k < 0 else b + (l - b) * (k * 0.72))
    _nomes[nome] = len(_rampas)
    _rampas.append(np.array(tons))
    return nome


for _n, _c in {
    "madeira": "8f5c38", "madeira_clara": "b98350", "madeira_escura": "5f3c2c", "reboco": "e6d5ac", "pedra": "9a9a9c",
    "pedra_quente": "b3a288", "vermelho": "cf3b2e", "azul": "3a74c8", "verde": "4a9a48", "amarelo": "e8b02e", "roxo": "8a4cb4",
    "ardosia": "66728c", "palha": "d2a548", "ferro": "76808e", "ouro": "eab83a", "terra": "b98f5c", "areia": "d9b678", "folha": "5f9a3c",
    "branco": "ece4d2", "vidro": "4a6c94", "escuro": "3a2a34", "brasa": "f08a2c", "laranja": "de7a34", "feno": "dcb850", "couro": "a0623a",
}.items():
    rampa(_n, _c)


def R(nome):
    return _nomes[nome]


def ruido(a, b=0.0, s=0.0):
    v = np.sin(np.asarray(a, float) * 127.1 + np.asarray(b, float) * 311.7 + s * 74.7) * 43758.5453
    return v - np.floor(v)


# --- materiais: f(u, v) -> (rampa, desvio, mascara ou None, brilho ou None) ---

def liso(cor, d=0.0):
    r = R(cor)
    return lambda u, v: (np.full(u.shape, r), np.full(u.shape, float(d)), None, None)


def tabuas(cor="madeira", larg=6, deitada=False, semente=0):
    r = R(cor)

    def f(u, v):
        a, b = (v, u) if deitada else (u, v)
        i = np.floor(a / larg)
        fr = np.floor(a - i * larg)
        d = (ruido(i, 3, semente) - 0.5) * 1.5
        d = d - 1.7 * (fr < 1) + 0.5 * (fr == larg - 1)
        d = d - 0.8 * (ruido(np.floor(a), np.floor(b / 7 + ruido(i) * 5), semente) > 0.84)
        junta = np.floor(b + ruido(i, 9, semente) * 40) % 34 < 1
        return np.full(u.shape, r), d - 1.0 * junta, None, None
    return f


def pedra(cor="pedra", alt=6, larg=11, semente=0, quente=0.2):
    r, q = R(cor), R("pedra_quente")

    def f(u, v):
        l = np.floor(v / alt)
        fv = np.floor(v - l * alt)
        uu = u + np.floor(ruido(l, 1, semente) * larg)
        c = np.floor(uu / larg)
        fu = np.floor(uu - c * larg)
        n = ruido(c, l, semente)
        d = (n - 0.5) * 1.7 + 0.55 * (fv == alt - 1) - 0.6 * (fu == larg - 1)
        d = np.where((fv < 1) | (fu < 1), -1.5, d)
        return np.where(ruido(c, l, semente + 5) < quente, q, r), d, None, None
    return f


def telha(cor, alt=6, larg=7, semente=0):
    r = R(cor)

    def f(u, v):
        l = np.floor(v / alt)
        fv = np.floor(v - l * alt)
        uu = u + (l % 2) * (larg // 2)
        c = np.floor(uu / larg)
        fu = np.floor(uu - c * larg)
        d = (ruido(c, l, semente) - 0.5) * 1.5
        d = d + 0.7 * (fv == 2) - 0.5 * (fv >= alt - 1)
        canto = (fv < 1) | ((fv < 2) & ((fu < 1) | (fu >= larg - 1))) | ((fu < 1) & (fv < 4))
        return np.full(u.shape, r), np.where(canto, -1.9, d), None, None
    return f


def palha(cor="palha", banda=13, semente=0):
    r = R(cor)

    def f(u, v):
        c = np.floor(u)
        d = (ruido(c, np.floor((v + ruido(c, 1, semente) * 8) / 6), semente) - 0.5) * 2.0
        borda = np.floor(v + ruido(c, 7, semente) * 4) % banda
        return np.full(u.shape, r), np.where(borda < 1, -2.0, np.where(borda < 2, d - 1, d)), None, None
    return f


def reboco(cor="reboco", semente=0, tijolo=0.12):
    r, q = R(cor), R("pedra_quente")

    def f(u, v):
        d = (ruido(np.floor(u / 5), np.floor(v / 4), semente) > 0.8) * -0.5 + (ruido(np.floor(u / 3), np.floor(v / 2), semente + 2) > 0.92) * 0.6
        d = d - 1.0 * (v < 2 + ruido(np.floor(u / 3), 0, semente) * 3)
        falha = ruido(np.floor((u + 4 * (np.floor(v / 3) % 2)) / 7), np.floor(v / 9), semente + 8) < tijolo
        d = np.where(falha, np.where(np.floor(v) % 3 < 1, -1.2, -0.2), d)
        return np.where(falha, q, r), d, None, None
    return f


def enxaimel(w, h, vao=17, madeira="madeira_escura", parede="reboco", semente=0, meio=True):
    """Parede de reboco com esqueleto de madeira a vista (postes, vigas e maos-francesas)."""
    m = R(madeira)
    base = reboco(parede, semente, 0.05)
    n = max(1, int(round(w / vao)))
    passo = (w - 3) / n

    def f(u, v):
        r, d, _, _ = base(u, v)
        k = np.clip(np.floor(u / passo), 0, n - 1)
        fu = u - np.floor(k * passo)
        poste = (fu < 3) | (u >= w - 3)
        viga = (v < 3) | (v >= h - 3)
        hm = np.floor(h * 0.5)
        if meio:
            viga = viga | ((v >= hm) & (v < hm + 2))
        inc = np.where(k % 2 == 0, fu, passo - fu)
        diag = np.abs(v - (3 + inc * (hm - 3) / passo)) < 1.6 if meio else np.zeros(u.shape, bool)
        pau = poste | viga | (diag & (v < hm))
        dm = np.where((fu < 1) & poste, 0.9, 0.0) + (ruido(np.floor(u), np.floor(v / 5), semente) > 0.8) * -0.6
        return np.where(pau, m, r), np.where(pau, dm + 0.2, d), None, None
    return f


def janela(w, h, moldura="madeira_escura", arco=False):
    m, vi = R(moldura), R("vidro")

    def f(u, v):
        iu, iv = np.floor(u), np.floor(v)
        borda = (iu < 1) | (iu >= w - 1) | (iv < 1) | (iv >= h - 1)
        cruz = (iu == w // 2) | (iv == h // 2)
        masc = None
        if arco:
            raio = w / 2.0
            topo = (iv >= h - raio) & (((u - raio) ** 2 + (v - (h - raio)) ** 2) > raio ** 2)
            dentro = (iv >= h - raio) & (((u - raio) ** 2 + (v - (h - raio)) ** 2) > (raio - 1) ** 2)
            masc, borda = ~topo, borda | dentro
        vidro = ~(borda | cruz)
        d = np.where(vidro, -1.0 + 1.6 * ((iu + iv) % 7 < 2), 0.6)
        return np.where(vidro, vi, m), d, masc, vidro
    return f


def porta(w, h, cor="madeira", moldura="pedra", arco=True, dupla=False):
    c, m, fe = R(cor), R(moldura), R("ferro")

    def f(u, v):
        iu, iv = np.floor(u), np.floor(v)
        raio = w / 2.0
        yc = h - raio if arco else h
        dist = np.sqrt((u - raio) ** 2 + np.maximum(v - yc, 0) ** 2)
        masc = (dist < raio) if arco else np.ones(u.shape, bool)
        borda = (iu < 2) | (iu >= w - 2) | ((v > yc) & (dist > raio - 2)) | ((not arco) & (iv >= h - 2))
        d = np.where(borda, 0.5 + (np.floor(v) % 4 < 1) * -1.3, -0.3 - 1.4 * (iu % 4 < 1))
        ferro = ~borda & ((iv == int(h * 0.25)) | (iv == int(h * 0.62)))
        if dupla:
            d = np.where(~borda & (np.abs(u - raio) < 1), -2.4, d)
        return np.where(borda, m, np.where(ferro, fe, c)), np.where(ferro, 0.0, d), masc, None
    return f


def vao(w, h, moldura="pedra", brasa=False):
    """Abertura escura em arco (forja, cocheira); com `brasa`, o fogo no fundo."""
    m, e, b = R(moldura), R("escuro"), R("brasa")

    def f(u, v):
        raio = w / 2.0
        yc = h - raio
        dist = np.sqrt((u - raio) ** 2 + np.maximum(v - yc, 0) ** 2)
        borda = (u < 2) | (u >= w - 2) | ((v > yc) & (dist > raio - 2))
        r = np.where(borda, m, e)
        d = np.where(borda, 0.5 + (np.floor(v + u) % 5 < 1) * -1.2, -1.2)
        br = None
        if brasa:
            fogo = ~borda & (v < 5 + 5 * ruido(np.floor(u / 2), 3) - np.abs(u - raio) * 0.5)
            r = np.where(fogo, b, r)
            d = np.where(fogo, 3.4 - v * 0.35, d)
            br = fogo
        return r, d, dist < raio if True else None, br
    return f


def pano(cor, cor2=None, w=10, h=16, corte="v", listras=0, simbolo=None):
    a, b = R(cor), R(cor2 or cor)
    ou = R("ouro")

    def f(u, v):
        iu, iv = np.floor(u), np.floor(v)
        r = np.full(u.shape, a)
        if listras:
            r = np.where(np.floor(u / listras) % 2 < 1, a, b)
        elif cor2:
            r = np.where((iu < 1) | (iu >= w - 1) | (iv >= h - 1), b, a)
        d = 0.9 - 0.8 * ((iu % 4) < 1)
        masc = np.ones(u.shape, bool)
        if corte == "v":
            masc = v > np.maximum(0, 4 - np.abs(u - w / 2.0))
        elif corte == "ponta":
            masc = v > np.abs(u - w / 2.0)
        elif corte == "onda":
            masc = v > 1.5 + 1.5 * (np.floor(u / 4) % 2)
        elif corte == "flamula":
            masc = (np.abs(v - h / 2.0) < h / 2.0) & ((u < w - 5) | (np.abs(v - h / 2.0) > (u - w + 5) * 0.6))
        if simbolo == "cruz":
            s = (np.abs(iu - w // 2) < 1) & (iv > h * 0.3) & (iv < h * 0.85) | (np.abs(iv - int(h * 0.62)) < 1) & (np.abs(iu - w // 2) < 3)
            r, d = np.where(s, ou, r), np.where(s, 1.2, d)
        elif simbolo == "losango":
            s = np.abs(u - w / 2.0) + np.abs(v - h * 0.58) < w * 0.32
            r, d = np.where(s, ou, r), np.where(s, 1.2, d)
        return r, d, masc, None
    return f


def solo(cor, w, d_, semente=0, borda=4, cor2=None):
    """Chao de patio com borda irregular (some no gramado)."""
    r, q = R(cor), R(cor2 or cor)

    def f(u, v):
        ang = np.arctan2(v - d_ / 2.0, u - w / 2.0)
        falha = borda * (0.6 + 0.4 * np.sin(ang * 7 + semente) + 0.5 * np.sin(ang * 13 + 2 * semente))
        masc = (u > falha) & (u < w - falha) & (v > falha) & (v < d_ - falha)
        n = ruido(np.floor(u / 2), np.floor(v / 2), semente)
        dd = np.where(n > 0.93, -1.2, np.where(n < 0.08, 0.8, 0.0))
        manchas = np.sin(u * 0.13 + semente) + np.sin(v * 0.17 + u * 0.05) > 0.9
        return np.where(manchas, q, r), dd - 0.4 * manchas - 0.9 * ((u < falha + 2) | (v > d_ - falha - 2) | (u > w - falha - 2) | (v < falha + 2)), masc, None
    return f


def calcada(cor, w, d_, semente=0, borda=0):
    base = pedra(cor, 7, 10, semente, 0.3)

    def f(u, v):
        r, d, _, _ = base(u, v)
        return r, d * 0.8, None, None
    return f


# --- cena ---

class Cena:
    def __init__(self, larg, alt, ox, oy):
        self.w, self.h, self.ox, self.oy = larg, alt, ox, oy
        self.faces = []
        self._id = 0

    def novo(self):
        self._id += 1
        return self._id

    def face(self, pts, mat, n=None, o=None, U=None, V=None, id_=None, sombra=True, tom=0.0):
        p = np.array(pts, float)
        if n is None:
            n = np.cross(p[1] - p[0], p[2] - p[0])
        n = np.array(n, float)
        n = n / np.linalg.norm(n)
        self.faces.append({"p": p, "n": n, "m": mat, "o": np.array(o if o is not None else p[0], float), "U": np.array(U if U is not None else (1, 0, 0), float),
                           "V": np.array(V if V is not None else (0, 0, 1), float), "id": id_ or self.novo(), "s": sombra, "t": tom})

    # paredes: devolvem o plano para pendurar portas, janelas e panos
    def par_y(self, x, y, z, w, h, mat, id_=None):
        self.face([(x, y, z), (x + w, y, z), (x + w, y, z + h), (x, y, z + h)], mat, (0, 1, 0), (x, y, z), (1, 0, 0), (0, 0, 1), id_)
        return ((x, y, z), (1, 0, 0), (0, 1, 0))

    def par_x(self, x, y, z, d, h, mat, id_=None):
        self.face([(x, y + d, z), (x, y, z), (x, y, z + h), (x, y + d, z + h)], mat, (1, 0, 0), (x, y + d, z), (0, -1, 0), (0, 0, 1), id_)
        return ((x, y + d, z), (0, -1, 0), (1, 0, 0))

    def caixa(self, x, y, z, w, d, h, mat, topo=None, lado=None, id_=None):
        i = id_ or self.novo()
        a = self.par_y(x, y + d, z, w, h, mat, i)
        b = self.par_x(x + w, y, z, d, h, lado or mat, i)
        self.face([(x, y, z + h), (x + w, y, z + h), (x + w, y + d, z + h), (x, y + d, z + h)], topo or mat, (0, 0, 1), (x, y, z + h), (1, 0, 0), (0, 1, 0), i)
        nada = liso("escuro")
        self.face([(x, y, z), (x + w, y, z), (x + w, y, z + h), (x, y, z + h)], nada, (0, -1, 0), id_=i)
        self.face([(x, y, z), (x, y + d, z), (x, y + d, z + h), (x, y, z + h)], nada, (-1, 0, 0), id_=i)
        return a, b

    def pendurar(self, plano, u, v, w, h, mat, prof=0.3, sombra=False):
        o, U, n = (np.array(k, float) for k in plano)
        V = np.array([0, 0, 1.0])
        q = o + U * u + V * v + n * prof
        self.face([q, q + U * w, q + U * w + V * h, q + V * h], mat, n, q, U, V, None, sombra)

    def janela(self, plano, u, v, w=9, h=12, arco=False, folhas=None, flor=False):
        if folhas:
            for du in (-4, w):
                self.pendurar(plano, u + du, v, 4, h, tabuas(folhas, 2), 0.6, True)
        self.pendurar(plano, u, v, w, h, janela(w, h, arco=arco), 0.4)
        o, U, n = (np.array(k, float) for k in plano)
        q = o + U * (u - 1) + n * 0.0 + np.array([0, 0, v - 2.0])
        self.barra(q, U * (w + 2), n * (3 if flor else 1.5), 2, liso("madeira_escura" if flor else "madeira"))
        if flor:
            for k in range(w // 2 + 1):
                self.pendurar(plano, u + k * 2, v, 2, 2 + (k % 2), liso(("vermelho", "folha", "amarelo", "folha")[k % 4], 1), 3.2)

    def barra(self, q, a, b, h, mat):
        """Caixa pelo canto q com lados a e b (eixos do mundo) e altura h."""
        c = [np.array(q, float), np.array(q, float) + a + b]
        lo, hi = np.minimum(c[0], c[1]), np.maximum(c[0], c[1])
        self.caixa(lo[0], lo[1], lo[2], hi[0] - lo[0], hi[1] - lo[1], h, mat)

    def telhado(self, x, y, z, w, d, h, mat, eixo="x", bx=5, by=5, empena=None, beira="madeira_escura", esp=3):
        """Duas aguas. eixo = direcao da cumeeira; `empena` = parede do triangulo visivel."""
        i, ib = self.novo(), self.novo()
        if eixo == "x":
            m, k = d / 2.0, h / (d / 2.0)
            ze, zr = z - by * k, z + h
            x0, x1, y0, y1, ym = x - bx, x + w + bx, y - by, y + d + by, y + m
            s = np.array([0, -(y1 - ym), zr - ze]); V = s / np.linalg.norm(s)
            self.face([(x0, y1, ze + esp), (x1, y1, ze + esp), (x1, ym, zr + esp), (x0, ym, zr + esp)], mat, (0, h, m), (x0, y1, ze + esp), (1, 0, 0), V, i)
            self.face([(x0, y0, ze + esp), (x1, y0, ze + esp), (x1, ym, zr + esp), (x0, ym, zr + esp)], mat, (0, -h, m), (x0, y0, ze + esp), (1, 0, 0), V * (1, -1, 1), i)
            t = liso(beira, 1.2)
            self.par_y(x0, y1, ze, x1 - x0, esp, t, ib)
            for ya in (y1, y0):
                self.face([(x1, ya, ze), (x1, ym, zr), (x1, ym, zr + esp), (x1, ya, ze + esp)], t, (1, 0, 0), id_=ib)
            if empena:
                self.face([(x + w, y + d, z), (x + w, y, z), (x + w, ym, zr)], empena, (1, 0, 0), (x + w, y + d, z), (0, -1, 0), (0, 0, 1))
            self.caixa(x0, ym - 1.5, zr + esp - 1, x1 - x0, 3, 2, liso(beira if empena is None else beira, 2), id_=i)
            return ((x + w, y + d, z), (0, -1, 0), (1, 0, 0))
        m, k = w / 2.0, h / (w / 2.0)
        ze, zr = z - bx * k, z + h
        x0, x1, y0, y1, xm = x - bx, x + w + bx, y - by, y + d + by, x + m
        s = np.array([-(x1 - xm), 0, zr - ze]); V = s / np.linalg.norm(s)
        self.face([(x1, y1, ze + esp), (x1, y0, ze + esp), (xm, y0, zr + esp), (xm, y1, zr + esp)], mat, (h, 0, m), (x1, y1, ze + esp), (0, -1, 0), V, i)
        self.face([(x0, y1, ze + esp), (x0, y0, ze + esp), (xm, y0, zr + esp), (xm, y1, zr + esp)], mat, (-h, 0, m), (x0, y1, ze + esp), (0, -1, 0), V * (-1, 1, 1), i)
        t = liso(beira, 1.2)
        self.par_x(x1, y0, ze, y1 - y0, esp, t, ib)
        for xa in (x0, x1):
            self.face([(xa, y1, ze), (xm, y1, zr), (xm, y1, zr + esp), (xa, y1, ze + esp)], t, (0, 1, 0), id_=ib)
        if empena:
            self.face([(x, y + d, z), (x + w, y + d, z), (xm, y + d, zr)], empena, (0, 1, 0), (x, y + d, z), (1, 0, 0), (0, 0, 1))
        self.caixa(xm - 1.5, y0, zr + esp - 1, 3, y1 - y0, 2, liso(beira, 2), id_=i)
        return ((x, y + d, z), (1, 0, 0), (0, 1, 0))

    def piramide(self, x, y, z, w, d, h, mat, b=3):
        x0, x1, y0, y1 = x - b, x + w + b, y - b, y + d + b
        a = ((x0 + x1) / 2, (y0 + y1) / 2, z + h)
        i = self.novo()
        rx, ry = (x1 - x0) / 2, (y1 - y0) / 2
        vx, vy = np.array([-rx, 0, h]), np.array([0, -ry, h])
        self.face([(x0, y1, z), (x1, y1, z), a], mat, (0, h, ry), (x0, y1, z), (1, 0, 0), vy / np.linalg.norm(vy), i)
        self.face([(x1, y1, z), (x1, y0, z), a], mat, (h, 0, rx), (x1, y1, z), (0, -1, 0), vx / np.linalg.norm(vx), i)
        self.face([(x0, y0, z), (x1, y0, z), a], mat, (0, -h, ry), id_=i)
        self.face([(x0, y0, z), (x0, y1, z), a], mat, (-h, 0, rx), id_=i)
        self.caixa(a[0] - 1, a[1] - 1, a[2] - 2, 2, 2, 5, liso("ouro", 1))

    def cilindro(self, x, y, z, r, h, mat, topo=None, lados=16, r2=None, id_=None):
        i = id_ or self.novo()
        r2 = r if r2 is None else r2
        ang = [2 * np.pi * k / lados for k in range(lados + 1)]
        for k in range(lados):
            a, b = ang[k], ang[k + 1]
            m = (a + b) / 2
            U = np.array([-np.sin(m), np.cos(m), 0]) * -1
            p = [(x + r * np.cos(a), y + r * np.sin(a), z), (x + r * np.cos(b), y + r * np.sin(b), z), (x + r2 * np.cos(b), y + r2 * np.sin(b), z + h), (x + r2 * np.cos(a), y + r2 * np.sin(a), z + h)]
            o = np.array([x, y, z]) + np.array([np.cos(m), np.sin(m), 0]) * r - U * (r * (-m))
            n = (np.cos(m) * h, np.sin(m) * h, r - r2)
            self.face(p if r2 > 0.01 else p[:3], mat, n, o, U, (0, 0, 1), i)
        if topo:
            self.face([(x + r2 * np.cos(a), y + r2 * np.sin(a), z + h) for a in ang[:-1]], topo, (0, 0, 1), (x - r2, y - r2, z + h), (1, 0, 0), (0, 1, 0), i)

    def ameias(self, x, y, z, w, d, mat, t=5, h=6):
        for k in range(int(w // (2 * t)) + 1):
            for yy in (y, y + d - t):
                if k * 2 * t + t <= w + 1:
                    self.caixa(x + k * 2 * t, yy, z, t, t, h, mat)
        for k in range(1, int(d // (2 * t)) + 1):
            for xx in (x, x + w - t):
                if k * 2 * t + t <= d + 1:
                    self.caixa(xx, y + k * 2 * t, z, t, t, h, mat)

    def cerca(self, x, y, w, d, cor="madeira", h=13, passo=13, abre=None, mat=None):
        """Cerca em volta do patio; `abre` = (lado, inicio, fim) da porteira."""
        mp = mat or liso(cor, 0.6)
        lados = {"y0": ((x, y), (1, 0), w), "x0": ((x, y), (0, 1), d), "y1": ((x, y + d), (1, 0), w), "x1": ((x + w, y), (0, 1), d)}
        for nome, (o, a, c) in lados.items():
            trechos = [(0, c)]
            if abre and abre[0] == nome:
                trechos = [(0, abre[1]), (abre[2], c)]
            for t0, t1 in trechos:
                n = max(1, int(round((t1 - t0) / passo)))
                for k in range(n + 1):
                    t = t0 + (t1 - t0) * k / n
                    self.caixa(o[0] + a[0] * t - 1.5, o[1] + a[1] * t - 1.5, 0, 3, 3, h, mp)
                for z in (h * 0.32, h * 0.68):
                    self.caixa(o[0] + a[0] * t0 - (a[1] * 1), o[1] + a[1] * t0 - (a[0] * 1), z, (t1 - t0) if a[0] else 2, (t1 - t0) if a[1] else 2, 2.5, liso(cor, -0.2))

    def bandeira(self, x, y, z, h, cor, cor2=None, w=16, alt=11, simbolo="losango"):
        self.caixa(x - 1, y - 1, z, 2, 2, h, liso("madeira_escura", 1))
        self.caixa(x - 1, y - 1, z + h, 2, 2, 2, liso("ouro", 1.5))
        U = np.array([1, -1, 0]) * 0.5
        q = np.array([x + 1, y - 1, z + h - alt])
        self.face([q, q + U * w, q + U * w + (0, 0, alt), q + (0, 0, alt)], pano(cor, cor2, w, alt, "flamula", 0, simbolo), (1, 1, 0), q, U * 2, (0, 0, 1), tom=1.5)

    def barril(self, x, y, z=0, r=5, h=11):
        i = self.novo()
        self.cilindro(x, y, z, r - 0.8, h / 2, tabuas("madeira_clara", 3), id_=i, r2=r, lados=12)
        self.cilindro(x, y, z + h / 2, r, h / 2, tabuas("madeira_clara", 3), liso("madeira", 0), id_=i, r2=r - 0.8, lados=12)
        self.cilindro(x, y, z + 2, r + 0.2, 1.4, liso("ferro"), id_=i, lados=12)
        self.cilindro(x, y, z + h - 3, r + 0.2, 1.4, liso("ferro"), id_=i, lados=12)

    def caixote(self, x, y, z=0, l=9, h=8, cor="madeira_clara"):
        self.caixa(x, y, z, l, l, h, tabuas(cor, 3, True), tabuas(cor, 3))

    def fardo(self, x, y, z=0, w=13, d=8, h=8):
        self.caixa(x, y, z, w, d, h, palha("feno", 9, x), palha("feno", 5, y))

    # --- pintura ---
    def pintar(self, sombra_no_chao=True):
        """Pinta com 1 px de folga em volta (os contornos olham os vizinhos) e corta."""
        self.w, self.h, self.ox, self.oy = self.w + 2, self.h + 2, self.ox + 1, self.oy + 1
        a, b = self._pintar(sombra_no_chao)
        self.w, self.h, self.ox, self.oy = self.w - 2, self.h - 2, self.ox - 1, self.oy - 1
        corte = (1, 1, self.w + 1, self.h + 1)
        return a.crop(corte), b.crop(corte)

    def _pintar(self, sombra_no_chao):
        H, W = self.h, self.w
        px, py = np.meshgrid(np.arange(W) + 0.5 - self.ox, np.arange(H) + 0.5 - self.oy)
        qx, qy = px / 2 + py, -px / 2 + py
        prof = np.full((H, W), -1e9)
        ram, tom, ids = np.zeros((H, W), int), np.zeros((H, W)), np.zeros((H, W), int)
        nor = np.zeros((H, W, 3))
        bri = np.zeros((H, W), bool)
        for f in self.faces:
            nd = f["n"] @ OLHO
            if nd <= 1e-6:
                continue
            P = f["p"]
            sx, sy = P[:, 0] - P[:, 1] + self.ox, (P[:, 0] + P[:, 1]) / 2 - P[:, 2] + self.oy
            a, b, c, d = max(int(sx.min()) - 1, 0), min(int(sx.max()) + 2, W), max(int(sy.min()) - 1, 0), min(int(sy.max()) + 2, H)
            if a >= b or c >= d:
                continue
            s = (slice(c, d), slice(a, b))
            X, Y = px[s] + self.ox, py[s] + self.oy
            area = sum(sx[i] * sy[(i + 1) % len(sx)] - sx[(i + 1) % len(sx)] * sy[i] for i in range(len(sx)))
            if abs(area) < 1e-6:
                continue
            dentro = np.ones(X.shape, bool)
            for i in range(len(sx)):
                j = (i + 1) % len(sx)
                e = (sx[j] - sx[i]) * (Y - sy[i]) - (sy[j] - sy[i]) * (X - sx[i])
                dentro &= e * np.sign(area) >= -1e-6
            t = (f["n"] @ P[0] - (f["n"][0] * qx[s] + f["n"][1] * qy[s])) / nd
            dentro &= t > prof[s] + 1e-6
            if not dentro.any():
                continue
            pos = np.stack([qx[s] + t, qy[s] + t, t], -1) - f["o"]
            u, v = pos @ f["U"], pos @ f["V"]
            r, dv, masc, br = f["m"](u, v)
            if masc is not None:
                dentro &= masc
            prof[s] = np.where(dentro, t, prof[s])
            ram[s] = np.where(dentro, r, ram[s])
            tom[s] = np.where(dentro, dv + f["t"], tom[s])
            ids[s] = np.where(dentro, f["id"], ids[s])
            nor[s] = np.where(dentro[..., None], f["n"], nor[s])
            bri[s] = np.where(dentro, br if br is not None else False, bri[s])
        cheio = ids > 0
        base = np.where(cheio[..., None], np.stack([qx + prof, qy + prof, prof], -1) + nor * 0.6, np.stack([qx, qy, np.zeros_like(qx)], -1))
        lam = np.clip(nor @ LUZ, 0, None)
        quer = (cheio & (lam > 0.02)) | ~cheio
        som = np.zeros((H, W), bool)
        som[quer] = self._sombra(base[quer])
        nivel = 1.7 + 3.1 * lam + tom - np.where(som & cheio, 1.5, 0)
        viz = [(0, 1), (0, -1), (1, 0), (-1, 0)]
        for dy, dx in viz:
            p2, i2 = np.roll(prof, (dy, dx), (0, 1)), np.roll(ids, (dy, dx), (0, 1))
            nivel = nivel - 1.6 * (cheio & (i2 > 0) & (i2 != ids) & (p2 - prof > 3.0))
        cima = np.roll(prof, 1, 0)
        nivel = nivel + 0.9 * (cheio & (prof - cima > 4.0) & (lam > 0.4))
        nivel = np.where(bri, np.maximum(nivel, 1.0), nivel)
        tab = np.stack(_rampas)
        img = np.zeros((H, W, 4), np.uint8)
        img[..., :3] = np.where(cheio[..., None], tab[ram, np.clip(np.round(nivel), 0, 7).astype(int)], 0)
        img[..., 3] = cheio * 255
        som[[0, -1], :] = som[:, [0, -1]] = False
        fora = ~cheio & np.any([np.roll(cheio, k, (0, 1)) for k in viz], 0)
        if sombra_no_chao:
            img[~cheio & ~fora & som] = SOMBRA_CHAO
        img[fora] = (*CONTORNO, 255)
        luz = np.zeros((H, W, 4), np.uint8)
        luz[bri] = (255, 206, 104, 255)
        return Image.fromarray(img), Image.fromarray(luz)

    def _sombra(self, pts):
        r = np.zeros(len(pts), bool)
        for f in self.faces:
            nl = f["n"] @ SOL
            if not f["s"] or abs(nl) < 1e-6:
                continue
            falta = np.nonzero(~r)[0]
            q = pts[falta]
            t = (f["n"] @ f["p"][0] - q @ f["n"]) / nl
            ok = t > 0.8
            if not ok.any():
                continue
            falta, q = falta[ok], q[ok] + t[ok][:, None] * SOL
            P, dentro_p, dentro_n = f["p"], np.ones(len(q), bool), np.ones(len(q), bool)
            for i in range(len(P)):
                e = np.cross(P[(i + 1) % len(P)] - P[i], f["n"])
                k = (q - P[i]) @ e
                dentro_p &= k >= -1e-6
                dentro_n &= k <= 1e-6
            r[falta[dentro_p | dentro_n]] = True
        return r
