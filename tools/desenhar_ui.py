# Interface do jogo desenhada por código, sem gastar crédito: painel, cartões,
# botões por cor, abas, faixa de título, etiquetas, trilhos e ícones, na mesma
# paleta da moldura gerada no PixelLab (madeira, ferro, ouro velho, vermelho).
# Rodar com `python -E -P tools/desenhar_ui.py [pasta_da_prancha]`:
#   grava as peças em game/art/ui/, atualiza ui.json (tamanho e borda) e, com
#   uma pasta, salva também `prancha_ui.png` para conferir.
# Sempre o mesmo resultado (sem sorteio). `tools/gerar_ui.py exportar` grava por
# cima de botao/aba/campo/icones com a arte do PixelLab: rode este depois dele.
import json
import os
import sys
from collections import deque

from PIL import Image, ImageDraw

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SAIDA = os.path.join(RAIZ, "game", "art", "ui")
FONTE = os.path.join(RAIZ, "game", "art", "fontes", "ui_base")  # recortes originais do PixelLab (moldura e ícones)

CONTORNO = (22, 12, 11, 255)
FERRO = [(43, 44, 52), (74, 76, 86), (110, 113, 124), (164, 168, 176)]
OURO = [(107, 66, 20), (184, 121, 30), (232, 178, 60), (255, 226, 130)]


def rgb(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def cor(c, a=255):
    return (c[0], c[1], c[2], a) if len(c) == 3 else c


def mistura(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def nova(w, h):
    return Image.new("RGBA", (w, h), (0, 0, 0, 0))


# Recuo de cada linha para o canto "redondo em degraus" (pixel art).
CANTO = {0: [0], 1: [1], 2: [2, 1], 3: [3, 1, 1], 4: [4, 2, 1, 1], 5: [5, 3, 2, 1, 1], 6: [6, 4, 3, 2, 1, 1]}


def bloco(img, x0, y0, x1, y1, raio, c):
    """Retângulo cheio com cantos em degraus (x1/y1 inclusive)."""
    d = ImageDraw.Draw(img)
    r = CANTO[raio]
    for y in range(y0, y1 + 1):
        k = min(y - y0, y1 - y)
        rec = r[k] if k < len(r) and raio > 0 else 0
        if x0 + rec <= x1 - rec:
            d.line([(x0 + rec, y), (x1 - rec, y)], fill=cor(c))


def placa(w, h, topo, meio, baixo, labio, raio=4, alt_labio=4, luz=None, contorno=CONTORNO, trilho=None, afundado=False):
    """Placa de botão: contorno, lábio embaixo, corpo em duas faixas e brilho em cima."""
    img = nova(w, h)
    bloco(img, 0, 0, w - 1, h - 1, raio, contorno)
    base = h - 3
    if afundado:
        bloco(img, 2, 2, w - 3, base, max(raio - 1, 0), labio)
        bloco(img, 2, 2 + alt_labio, w - 3, base, max(raio - 1, 0), meio)
        d = ImageDraw.Draw(img)
        d.line([(raio + 1, 2 + alt_labio), (w - 2 - raio, 2 + alt_labio)], fill=cor(baixo))
        return img
    bloco(img, 2, 2, w - 3, base, max(raio - 1, 0), labio)
    fim = base - alt_labio
    bloco(img, 2, 2, w - 3, fim, max(raio - 1, 0), baixo)
    bloco(img, 2, 2, w - 3, fim - 2, max(raio - 1, 0), meio)
    d = ImageDraw.Draw(img)
    d.line([(raio + 1, 2), (w - 2 - raio, 2)], fill=cor(luz or topo))
    d.line([(raio, 3), (w - 1 - raio, 3)], fill=cor(topo))
    d.line([(2, raio + 1), (2, fim - raio)], fill=cor(topo))
    if trilho:  # filete por dentro (ouro velho)
        moldura(img, 5, 5, w - 6, fim - 3, 2, trilho)
    return img


def moldura(img, x0, y0, x1, y1, raio, c):
    """Só a linha de 1 px, com cantos em degraus."""
    t = nova(img.width, img.height)
    bloco(t, x0, y0, x1, y1, raio, c)
    m = nova(img.width, img.height)
    bloco(m, x0 + 1, y0 + 1, x1 - 1, y1 - 1, max(raio - 1, 0), c)
    pt, pm, pi = t.load(), m.load(), img.load()
    for y in range(img.height):
        for x in range(img.width):
            if pt[x, y][3] and not pm[x, y][3]:
                pi[x, y] = cor(c)


def rebite(img, x, y, escuro=FERRO[0], claro=FERRO[3], meio=FERRO[2]):
    p = img.load()
    for dx, dy, c in [(0, 0, claro), (1, 0, meio), (0, 1, meio), (1, 1, escuro)]:
        p[x + dx, y + dy] = cor(c)


# --- Peças esticáveis -------------------------------------------------------

BOTOES = {
    # sufixo: (luz, topo, meio, baixo, lábio, filete)
    "": ("#c98d55", "#a56d3f", "#7d4f30", "#6d432a", "#3f2519", "#9a6a35"),
    "_verde": ("#c7ee7c", "#86c352", "#4f963c", "#418034", "#23501f", "#9ad35c"),
    "_ouro": ("#fff2ae", "#f7ce61", "#dd9f31", "#c78827", "#7b4c14", "#ffe28a"),
    "_vermelho": ("#ffb08a", "#e0684a", "#b83b30", "#9f2f2a", "#5c1719", "#ec8560"),
}
APAGADO = ("#8a7f78", "#6c625c", "#544b46", "#4b433f", "#2c2624", None)


def botoes(pecas):
    w, h = 48, 44
    for suf, cs in BOTOES.items():
        luz, topo, meio, baixo, labio, fil = [rgb(c) for c in cs]
        b = placa(w, h, topo, meio, baixo, labio, luz=luz, trilho=fil)
        pecas["botao" + suf] = (b, 12)
        clara = placa(w, h, mistura(topo, (255, 255, 255), 0.18), mistura(meio, (255, 240, 200), 0.14),
                      mistura(baixo, (255, 240, 200), 0.12), labio, luz=mistura(luz, (255, 255, 255), 0.3), trilho=mistura(fil, (255, 255, 255), 0.25))
        pecas["botao%s_sob" % suf] = (clara, 12)
        ap = placa(w, h, topo, mistura(meio, (0, 0, 0), 0.16), mistura(labio, (0, 0, 0), 0.1), labio, afundado=True)
        pecas["botao%s_apertado" % suf] = (ap, 12)
    luz, topo, meio, baixo, labio = [rgb(c) for c in APAGADO[:5]]
    pecas["botao_desligado"] = (placa(w, h, topo, meio, baixo, labio, luz=luz), 12)


def fundo_interno(img, x0, y0, x1, y1, base, sombra, raio=2):
    """Interior rebaixado: sombra em cima e nos lados, fio claro embaixo."""
    bloco(img, x0, y0, x1, y1, raio, sombra)
    bloco(img, x0 + 1, y0 + 2, x1 - 1, y1, raio, mistura(base, sombra, 0.45))
    bloco(img, x0 + 2, y0 + 4, x1 - 2, y1, raio, base)


def painel(pecas):
    """A moldura de madeira e ferro já existente, com o interior em couro quente."""
    orig = Image.open(os.path.join(FONTE, "painel.png")).convert("RGBA")
    w, h = orig.size
    p = orig.load()
    # O interior é a área escura ligada ao centro.
    alvo = p[w // 2, h // 2]
    vistos = {(w // 2, h // 2)}
    fila = deque(vistos)
    while fila:
        x, y = fila.popleft()
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < w and 0 <= ny < h and (nx, ny) not in vistos:
                q = p[nx, ny]
                if sum(abs(q[i] - alvo[i]) for i in range(3)) < 34:
                    vistos.add((nx, ny))
                    fila.append((nx, ny))
    base, sombra = rgb("#33211a"), rgb("#1d110e")
    dist = {}
    # Sombra interna de 3 px (mais em cima), por distância até a moldura.
    for (x, y) in vistos:
        cima = next((k for k in range(1, 6) if (x, y - k) not in vistos), 6)
        lado = min(next((k for k in range(1, 4) if (x - k, y) not in vistos), 4), next((k for k in range(1, 4) if (x + k, y) not in vistos), 4))
        baixo = next((k for k in range(1, 3) if (x, y + k) not in vistos), 3)
        t = max(0.0, (6 - cima) / 5.0 * 0.95, (4 - lado) / 3.0 * 0.7, (3 - baixo) / 2.0 * 0.35)
        dist[(x, y)] = t
    for (x, y), t in dist.items():
        p[x, y] = cor(mistura(base, sombra, min(1.0, t)))
    pecas["painel"] = (orig, 36)


def cartoes(pecas):
    def cartao(topo, base, baixo, linha, contorno=CONTORNO):
        img = nova(40, 40)
        bloco(img, 0, 0, 39, 39, 4, contorno)
        bloco(img, 1, 1, 38, 38, 3, rgb(linha))
        bloco(img, 3, 3, 36, 36, 2, rgb(baixo))
        bloco(img, 3, 3, 36, 34, 2, rgb(base))
        d = ImageDraw.Draw(img)
        d.line([(5, 3), (34, 3)], fill=cor(rgb(topo)))
        return img
    pecas["cartao"] = (cartao("#6d4a35", "#4a3025", "#3b251c", "#7a5337"), 10)
    pecas["cartao_destaque"] = (cartao("#96683a", "#643f28", "#50301f", "#e2ab45"), 10)
    pecas["cartao_pronto"] = (cartao("#6f8b45", "#3f4f2b", "#313f22", "#8fc957"), 10)
    pecas["cartao_apagado"] = (cartao("#443832", "#332a26", "#2a2220", "#4f443d"), 10)
    # Etiqueta (chip) dos recursos e recompensas: cápsula escura.
    img = nova(28, 28)
    bloco(img, 0, 0, 27, 27, 5, CONTORNO)
    bloco(img, 1, 1, 26, 26, 4, rgb("#6d4b34"))
    bloco(img, 2, 2, 25, 25, 4, rgb("#1f1311"))
    bloco(img, 2, 4, 25, 25, 4, rgb("#291a16"))
    pecas["chip"] = (img, 10)
    # Fita de aviso no canto de um cartão ("Novo", "Grátis").
    img = nova(28, 28)
    bloco(img, 0, 0, 27, 27, 3, CONTORNO)
    bloco(img, 1, 1, 26, 26, 2, rgb("#8d2a27"))
    bloco(img, 1, 1, 26, 23, 2, rgb("#b83b30"))
    ImageDraw.Draw(img).line([(3, 1), (24, 1)], fill=cor(rgb("#ec8560")))
    pecas["selo"] = (img, 8)


RARIDADES = {"vazio": ("#4f443d", "#241a17"), "comum": ("#9b9186", "#3d352f"), "incomum": ("#67b04a", "#2a3d22"),
             "raro": ("#4b8fd6", "#22334d"), "epico": ("#a768d8", "#38264c"), "lendario": ("#f0ae3c", "#4d3416")}


def quadros(pecas):
    """Moldura quadrada das peças, com a cor da raridade."""
    for nome, (linha, base) in RARIDADES.items():
        l, b = rgb(linha), rgb(base)
        img = nova(48, 48)
        bloco(img, 0, 0, 47, 47, 4, CONTORNO)
        bloco(img, 1, 1, 46, 46, 3, mistura(l, (0, 0, 0), 0.25))
        bloco(img, 1, 1, 46, 44, 3, l)
        ImageDraw.Draw(img).line([(5, 1), (42, 1)], fill=cor(mistura(l, (255, 255, 255), 0.45)))
        bloco(img, 4, 4, 43, 43, 2, CONTORNO)
        bloco(img, 5, 5, 42, 42, 1, mistura(b, (0, 0, 0), 0.35))
        bloco(img, 5, 8, 42, 42, 1, b)
        pecas["quadro_" + nome] = (img, 10)


def abas(pecas):
    """Aba presa ao trilho de baixo: a escolhida é clara e sem borda embaixo."""
    def aba(topo, meio, linha, escolhida, brilho):
        w, h = 40, 40
        img = nova(w, h)
        y0 = 0 if escolhida else 4
        bloco(img, 0, y0, w - 1, h + 6, 4, CONTORNO)
        bloco(img, 2, y0 + 2, w - 3, h + 6, 3, rgb(linha))
        bloco(img, 4, y0 + 4, w - 5, h + 6, 2, rgb(meio))
        d = ImageDraw.Draw(img)
        d.line([(6, y0 + 4), (w - 7, y0 + 4)], fill=cor(rgb(topo)))
        d.line([(5, y0 + 2), (w - 6, y0 + 2)], fill=cor(rgb(brilho)))
        if not escolhida:
            d.rectangle([0, h - 3, w - 1, h - 1], fill=cor(CONTORNO))
            d.line([(0, h - 2), (w - 1, h - 2)], fill=cor(rgb("#e2ab45")))
        else:
            d.rectangle([2, h - 3, 3, h - 1], fill=cor(rgb(linha)))
        return img
    pecas["aba"] = (aba("#5d3e2d", "#432a20", "#6d4a33", False, "#8a6040"), 10)
    pecas["aba_sob"] = (aba("#7a5338", "#573826", "#8a6040", False, "#b58552"), 10)
    pecas["aba_apertado"] = (aba("#a36e3a", "#70472a", "#e2ab45", True, "#ffe28a"), 10)
    pecas["aba_desligado"] = (aba("#443832", "#332a26", "#4f443d", False, "#5b5049"), 10)


def campo(pecas):
    img = nova(32, 40)
    bloco(img, 0, 0, 31, 39, 3, CONTORNO)
    bloco(img, 1, 1, 30, 38, 2, rgb("#7a5337"))
    bloco(img, 2, 2, 29, 37, 2, rgb("#150c0b"))
    bloco(img, 3, 5, 28, 37, 1, rgb("#211412"))
    pecas["campo"] = (img, 8)


def trilhos(pecas):
    img = nova(24, 18)
    bloco(img, 0, 0, 23, 17, 3, CONTORNO)
    bloco(img, 1, 1, 22, 16, 2, rgb("#7a5337"))
    bloco(img, 2, 2, 21, 15, 2, rgb("#150c0b"))
    pecas["trilho"] = (img, 6)
    for nome, (claro, meio, escuro) in {"ouro": ("#ffe28a", "#e8b23c", "#b8791e"), "verde": ("#c7ee7c", "#6fb548", "#418034"),
                                        "azul": ("#b7dcff", "#4b8fd6", "#2f5f9f"), "vermelho": ("#ffb08a", "#c8483a", "#8d2a27")}.items():
        img = nova(24, 18)
        bloco(img, 3, 3, 20, 14, 1, rgb(escuro))
        bloco(img, 3, 3, 20, 11, 1, rgb(meio))
        d = ImageDraw.Draw(img)
        d.line([(5, 4), (18, 4)], fill=cor(rgb(claro)))
        d.line([(4, 5), (19, 5)], fill=cor(mistura(rgb(claro), rgb(meio), 0.5)))
        pecas["cheio_" + nome] = (img, 6)


def chaves(pecas):
    """Chave liga/desliga (64x36) e o puxador da régua de volume."""
    for nome, (topo, meio), xis, disco in (("ligada", ("#6fb548", "#418034"), 32, ("#fff2ae", "#e8b23c", "#b8791e")),
                                          ("desligada", ("#3a2a24", "#211412"), 2, ("#cfc4b4", "#94887c", "#625850"))):
        for suf, apaga in (("", 0.0), ("_desligado", 0.55)):
            img = nova(64, 36)
            t = lambda c: mistura(rgb(c), rgb("#332a26"), apaga)  # noqa: E731
            bloco(img, 0, 2, 63, 33, 6, CONTORNO)
            bloco(img, 2, 4, 61, 31, 5, t(meio))
            bloco(img, 2, 8, 61, 31, 5, t(topo))
            bloco(img, xis, 0, xis + 29, 35, 5, CONTORNO)
            bloco(img, xis + 2, 2, xis + 27, 33, 4, t(disco[2]))
            bloco(img, xis + 2, 2, xis + 27, 29, 4, t(disco[1]))
            ImageDraw.Draw(img).line([(xis + 6, 3), (xis + 23, 3)], fill=cor(t(disco[0])))
            pecas["chave_%s%s" % (nome, suf)] = (img, 0)
    img = nova(30, 34)
    bloco(img, 0, 0, 29, 33, 5, CONTORNO)
    bloco(img, 2, 2, 27, 31, 4, OURO[1])
    bloco(img, 2, 2, 27, 27, 4, OURO[2])
    d = ImageDraw.Draw(img)
    d.line([(6, 3), (23, 3)], fill=cor(OURO[3]))
    for x in (11, 15, 19):
        d.line([(x, 10), (x, 21)], fill=cor(OURO[0]))
    pecas["puxador"] = (img, 0)


def faixa(pecas):
    """Faixa de pano vermelho do título, com pontas dobradas."""
    w, h = 120, 44
    img = nova(w, h)
    d = ImageDraw.Draw(img)
    esc, som, meio, topo, luz = rgb("#4a1216"), rgb("#6f1c1f"), rgb("#9c2c2b"), rgb("#bb3e34"), rgb("#e27754")
    # Pontas atrás.
    for lado in (0, 1):
        def m(x):
            return x if lado == 0 else w - 1 - x
        pts = [(m(0), 10), (m(26), 10), (m(26), 42), (m(0), 42), (m(9), 26)]
        d.polygon(pts, fill=cor(som), outline=cor(CONTORNO))
        d.line([(m(2), 11), (m(25), 11)], fill=cor(meio))
        d.line([(m(3), 13), (m(25), 13)], fill=cor(OURO[1]))
        d.line([(m(3), 39), (m(25), 39)], fill=cor(OURO[1]))
        d.polygon([(m(16), 36), (m(26), 36), (m(26), 42)], fill=cor(esc), outline=cor(CONTORNO))
    bloco(img, 15, 0, w - 16, 37, 2, CONTORNO)
    bloco(img, 17, 2, w - 18, 35, 1, som)
    bloco(img, 17, 2, w - 18, 32, 1, meio)
    bloco(img, 17, 2, w - 18, 14, 1, topo)
    d.line([(18, 2), (w - 19, 2)], fill=cor(luz))
    for y in (5, 31):
        d.line([(17, y), (w - 18, y)], fill=cor(OURO[2]))
        d.line([(17, y + 1), (w - 18, y + 1)], fill=cor(OURO[0]))
    pecas["faixa"] = (img, 32)


# --- Ícones -----------------------------------------------------------------

def contornar(img, c=CONTORNO):
    """Contorno de 1 px em volta do desenho (8 vizinhos menos os cantos)."""
    w, h = img.size
    p = img.load()
    s = img.copy()
    q = s.load()
    for y in range(h):
        for x in range(w):
            if p[x, y][3] < 128:
                q[x, y] = (0, 0, 0, 0)
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    if 0 <= x + dx < w and 0 <= y + dy < h and p[x + dx, y + dy][3] >= 128:
                        q[x, y] = cor(c)
                        break
    return s


def do_mapa(linhas, paleta):
    img = nova(max(len(l) for l in linhas), len(linhas))
    p = img.load()
    for y, l in enumerate(linhas):
        for x, ch in enumerate(l):
            if ch in paleta:
                p[x, y] = cor(rgb(paleta[ch]))
    return img


def centrar(img, w=26, h=26):
    caixa = img.getbbox()
    r = img.crop(caixa)
    s = nova(w, h)
    s.paste(r, ((w - r.width) // 2, (h - r.height) // 2))
    return s


def poligonal(pontos, claro, meio, escuro, luz_ate=0.45):
    """Forma cheia com luz em cima à esquerda e sombra embaixo à direita."""
    img = nova(26, 26)
    ImageDraw.Draw(img).polygon(pontos, fill=cor(meio))
    p = img.load()
    m = img.copy().load()
    for y in range(26):
        for x in range(26):
            if m[x, y][3]:
                if (y == 0 or not m[x, y - 1][3]) or (x == 0 or not m[x - 1, y][3]):
                    p[x, y] = cor(claro)
                elif (y == 25 or not m[x, y + 1][3]) or (x == 25 or not m[x + 1, y][3]):
                    p[x, y] = cor(escuro)
    return img


def estrela(claro, meio, escuro, raio=11.0, dentro=4.9):
    import math
    pts = []
    for i in range(10):
        r = raio if i % 2 == 0 else dentro
        a = -math.pi / 2 + i * math.pi / 5
        pts.append((12.5 + r * math.cos(a), 13.4 + r * math.sin(a)))
    return poligonal(pts, claro, meio, escuro)


def icones(pecas):
    o, e = OURO, FERRO
    ic = {}
    ic["estrela"] = estrela(o[3], o[2], o[1])
    ic["estrela_vazia"] = estrela(rgb("#5b4a40"), rgb("#3a2c26"), rgb("#2a1f1b"))

    # Fechar: X grosso claro.
    img = nova(26, 26)
    d = ImageDraw.Draw(img)
    for k in range(-2, 3):
        d.line([(6 + k, 6), (18 + k, 18)], fill=cor(rgb("#f6e6c8")))
        d.line([(18 + k, 6), (6 + k, 18)], fill=cor(rgb("#f6e6c8")))
    ic["fechar"] = img

    # Cadeado.
    img = nova(26, 26)
    d = ImageDraw.Draw(img)
    d.arc([7, 2, 18, 15], 180, 360, fill=cor(e[3]), width=3)
    d.rectangle([7, 8, 9, 12], fill=cor(e[2]))
    d.rectangle([16, 8, 18, 12], fill=cor(e[2]))
    bloco(img, 4, 11, 21, 22, 2, o[1])
    bloco(img, 4, 11, 21, 20, 2, o[2])
    d.line([(6, 11), (19, 11)], fill=cor(o[3]))
    d.rectangle([12, 14, 13, 18], fill=cor(CONTORNO))
    d.rectangle([11, 14, 14, 15], fill=cor(CONTORNO))
    ic["cadeado"] = img

    # Experiência: gema azul com brilho (losango facetado).
    img = poligonal([(12, 2), (21, 12), (12, 23), (3, 12)], rgb("#b7dcff"), rgb("#4b8fd6"), rgb("#2f5f9f"))
    d = ImageDraw.Draw(img)
    d.polygon([(12, 5), (12, 12), (6, 12)], fill=cor(rgb("#8cc2f6")))
    d.polygon([(12, 12), (18, 12), (12, 19)], fill=cor(rgb("#3a75b8")))
    ic["xp"] = img

    # Relógio de areia.
    img = nova(26, 26)
    d = ImageDraw.Draw(img)
    d.rectangle([5, 2, 20, 4], fill=cor(o[2]))
    d.rectangle([5, 21, 20, 23], fill=cor(o[1]))
    d.polygon([(7, 5), (18, 5), (13, 13), (12, 13)], fill=cor(rgb("#cfe6ee")))
    d.polygon([(12, 12), (13, 12), (18, 20), (7, 20)], fill=cor(rgb("#cfe6ee")))
    d.polygon([(9, 8), (16, 8), (13, 12), (12, 12)], fill=cor(o[2]))
    d.polygon([(12, 15), (13, 15), (17, 20), (8, 20)], fill=cor(o[2]))
    ic["relogio"] = img

    # Lanças cruzadas (justar).
    img = nova(26, 26)
    d = ImageDraw.Draw(img)
    for lado in (0, 1):
        def m(x):
            return x if lado == 0 else 25 - x
        for k in range(3):
            d.line([(m(3 + k), 23), (m(18 + k), 6)], fill=cor(rgb(["#f0d9a8", "#c2412f", "#7d2320"][k])))
        d.polygon([(m(17), 8), (m(21), 8), (m(23), 1), (m(22), 1)], fill=cor(e[3]))
        d.line([(m(7), 16), (m(12), 21)], fill=cor(o[2]), width=2)
    ic["lancas"] = img

    # Melhorar: seta verde para cima.
    ic["melhorar"] = poligonal([(12, 2), (22, 12), (16, 12), (16, 22), (8, 22), (8, 12), (2, 12)], rgb("#d3f58c"), rgb("#7cc24f"), rgb("#3f7a2c"))

    # Raio (habilidade).
    ic["raio"] = poligonal([(14, 1), (5, 14), (11, 14), (9, 24), (20, 10), (14, 10), (18, 1)], rgb("#fff2ae"), rgb("#f7ce61"), rgb("#dd9f31"))

    # Certo.
    img = nova(26, 26)
    d = ImageDraw.Draw(img)
    for k in range(5):
        c = rgb("#c7ee7c") if k < 2 else rgb("#6fb548")
        d.line([(4, 11 + k), (10, 17 + k)], fill=cor(c))
        d.line([(10, 17 + k), (21, 5 + k)], fill=cor(c))
    ic["certo"] = img

    # Couro (pele enrolada), tecido nobre (dobrado) e ornamento (broche).
    img = poligonal([(4, 5), (8, 7), (17, 7), (21, 4), (22, 9), (19, 13), (22, 20), (17, 21), (13, 19), (8, 21), (3, 20), (6, 13), (3, 9)],
                    rgb("#d79a5f"), rgb("#a7683a"), rgb("#6d3f23"))
    d = ImageDraw.Draw(img)
    d.line([(9, 11), (16, 11)], fill=cor(rgb("#7f4c2a")))
    d.line([(10, 15), (15, 15)], fill=cor(rgb("#7f4c2a")))
    ic["couro"] = img
    img = nova(26, 26)
    bloco(img, 3, 14, 22, 21, 2, rgb("#5c2a7a"))
    bloco(img, 3, 14, 22, 19, 2, rgb("#7d3fa3"))
    bloco(img, 4, 6, 21, 14, 2, rgb("#7d3fa3"))
    bloco(img, 4, 6, 21, 12, 2, rgb("#a768d8"))
    d = ImageDraw.Draw(img)
    d.line([(6, 6), (19, 6)], fill=cor(rgb("#d8abf2")))
    d.line([(4, 12), (21, 12)], fill=cor(o[2]))
    d.line([(4, 19), (21, 19)], fill=cor(o[2]))
    ic["tecido_nobre"] = img
    img = nova(26, 26)
    d = ImageDraw.Draw(img)
    d.ellipse([3, 3, 22, 22], fill=cor(o[1]))
    d.ellipse([3, 2, 21, 20], fill=cor(o[2]))
    d.arc([4, 3, 20, 19], 180, 300, fill=cor(o[3]))
    for x, y in ((12, 5), (5, 11), (18, 11), (12, 17)):
        d.rectangle([x, y, x + 1, y + 1], fill=cor(e[3]))
    d.ellipse([9, 8, 16, 15], fill=cor(o[0]))
    d.ellipse([10, 9, 15, 14], fill=cor(rgb("#c8323e")))
    d.rectangle([11, 10, 12, 11], fill=cor(rgb("#ffb0a0")))
    ic["ornamento"] = img

    # Projeto (planta da peça): papel azul com desenho.
    img = nova(26, 26)
    bloco(img, 4, 3, 21, 22, 1, rgb("#2c4f7c"))
    bloco(img, 4, 3, 21, 20, 1, rgb("#3f6fa8"))
    d = ImageDraw.Draw(img)
    d.polygon([(8, 7), (17, 7), (17, 13), (12, 18), (8, 13)], outline=cor(rgb("#dcecff")))
    d.line([(12, 7), (12, 17)], fill=cor(rgb("#dcecff")))
    d.rectangle([3, 2, 22, 4], fill=cor(rgb("#e8d6ad")))
    d.rectangle([3, 21, 22, 23], fill=cor(rgb("#c4ab7c")))
    ic["projeto"] = img

    # Taça (torneio), coroa (campeão), bolsa (loja), alvo (mira), coração (vínculo).
    img = nova(26, 26)
    d = ImageDraw.Draw(img)
    d.arc([1, 4, 9, 13], 90, 270, fill=cor(o[1]), width=2)
    d.arc([16, 4, 24, 13], 270, 90, fill=cor(o[1]), width=2)
    d.polygon([(6, 3), (19, 3), (18, 11), (14, 15), (11, 15), (7, 11)], fill=cor(o[2]))
    d.line([(6, 3), (19, 3)], fill=cor(o[3]))
    d.line([(8, 5), (9, 11)], fill=cor(o[3]))
    d.rectangle([11, 15, 14, 18], fill=cor(o[1]))
    d.rectangle([8, 19, 17, 20], fill=cor(o[2]))
    d.rectangle([7, 21, 18, 23], fill=cor(rgb("#6d432a")))
    ic["taca"] = img
    img = poligonal([(3, 7), (8, 12), (12, 4), (13, 4), (17, 12), (22, 7), (20, 20), (5, 20)], o[3], o[2], o[1])
    d = ImageDraw.Draw(img)
    d.line([(5, 17), (20, 17)], fill=cor(o[0]))
    for x in (8, 12, 16):
        d.rectangle([x, 14, x + 1, 15], fill=cor(rgb("#c8323e")))
    ic["coroa"] = img
    img = nova(26, 26)
    d = ImageDraw.Draw(img)
    d.polygon([(9, 8), (16, 8), (22, 17), (19, 23), (6, 23), (3, 17)], fill=cor(rgb("#a7683a")))
    d.polygon([(9, 8), (12, 8), (7, 21), (5, 20), (4, 17)], fill=cor(rgb("#d79a5f")))
    d.polygon([(8, 3), (17, 3), (15, 7), (10, 7)], fill=cor(rgb("#c98d55")))
    d.rectangle([8, 7, 17, 8], fill=cor(o[2]))
    d.ellipse([10, 12, 16, 18], fill=cor(o[2]))
    d.point([(12, 13), (11, 14)], fill=cor(o[3]))
    ic["bolsa"] = img
    img = nova(26, 26)
    d = ImageDraw.Draw(img)
    for r, c in ((10, "#e8dcc4"), (8, "#c2412f"), (5, "#e8dcc4"), (3, "#c2412f")):
        d.ellipse([12 - r, 12 - r, 13 + r, 13 + r], fill=cor(rgb(c)))
    ic["alvo"] = img
    img = poligonal([(12, 22), (3, 12), (3, 7), (7, 4), (12, 8), (13, 8), (18, 4), (22, 7), (22, 12), (13, 22)],
                    rgb("#ff9a86"), rgb("#d2453a"), rgb("#8d2a27"))
    ic["coracao"] = img
    # Escudo (defesa) e punho fechado com raio (poder do golpe).
    img = poligonal([(3, 3), (22, 3), (22, 12), (18, 19), (13, 23), (12, 23), (7, 19), (3, 12)],
                    rgb("#a9c8ea"), rgb("#4f7fb8"), rgb("#2b4a78"))
    d = ImageDraw.Draw(img)
    d.rectangle([12, 5, 13, 20], fill=cor(o[2]))
    d.rectangle([5, 9, 20, 10], fill=cor(o[2]))
    ic["escudo"] = img
    # Punho (força), balança (equilíbrio), ferradura (velocidade), folha de fôlego.
    img = nova(26, 26)
    d = ImageDraw.Draw(img)
    d.rectangle([4, 9, 20, 15], fill=cor(e[2]))
    d.rectangle([2, 7, 6, 17], fill=cor(e[1]))
    d.rectangle([18, 7, 23, 17], fill=cor(e[1]))
    d.line([(2, 7), (6, 7)], fill=cor(e[3]))
    d.line([(18, 7), (23, 7)], fill=cor(e[3]))
    d.line([(7, 9), (17, 9)], fill=cor(e[3]))
    ic["forca"] = img
    img = nova(26, 26)
    d = ImageDraw.Draw(img)
    d.rectangle([12, 3, 13, 21], fill=cor(o[2]))
    d.rectangle([4, 5, 21, 6], fill=cor(o[2]))
    d.rectangle([7, 21, 18, 23], fill=cor(o[1]))
    for x in (4, 16):
        d.line([(x + 2, 7), (x, 13)], fill=cor(o[1]))
        d.line([(x + 3, 7), (x + 5, 13)], fill=cor(o[1]))
        d.pieslice([x - 1, 9, x + 6, 17], 0, 180, fill=cor(o[2]))
    ic["equilibrio"] = img
    img = nova(26, 26)
    d = ImageDraw.Draw(img)
    d.arc([3, 2, 22, 23], 120, 60, fill=cor(e[2]), width=6)
    d.arc([3, 2, 22, 23], 180, 280, fill=cor(e[3]), width=2)
    for x, y in ((5, 9), (5, 15), (12, 4), (19, 9), (19, 15)):
        d.rectangle([x, y, x + 1, y + 1], fill=cor(CONTORNO))
    ic["velocidade"] = img
    img = nova(26, 26)
    d = ImageDraw.Draw(img)
    for i, y in enumerate((7, 12, 17)):
        c = rgb(["#dff3fb", "#a7d5e8", "#6fa9c6"][i])
        d.line([(3 + i * 2, y), (17, y)], fill=cor(c), width=2)
        d.arc([14, y - 5 + i, 22, y + 1], 270, 90, fill=cor(c), width=2)
    ic["folego"] = img
    img = poligonal([(12, 2), (17, 9), (20, 15), (18, 21), (13, 23), (12, 23), (7, 21), (5, 15), (8, 10), (10, 12)],
                    rgb("#ffd27a"), rgb("#ec7f34"), rgb("#b83b20"))
    ImageDraw.Draw(img).polygon([(12, 12), (16, 18), (13, 21), (10, 19)], fill=cor(rgb("#ffe28a")))
    ic["temperamento"] = img
    # Martelo (forja/conserto), livro (perfil/estatística), sino e pergaminho.
    img = nova(26, 26)
    d = ImageDraw.Draw(img)
    for k in range(4):
        d.line([(4 + k, 22), (14 + k, 11)], fill=cor(rgb(["#c98d55", "#a56d3f", "#7d4f30", "#5a3421"][k])))
    d.polygon([(9, 5), (13, 2), (23, 11), (19, 16)], fill=cor(e[2]))
    d.line([(9, 5), (13, 2), (22, 10)], fill=cor(e[3]))
    d.line([(10, 6), (19, 15)], fill=cor(e[1]), width=2)
    ic["martelo"] = img
    # Mais (+) e seta.
    img = nova(26, 26)
    d = ImageDraw.Draw(img)
    d.rectangle([10, 4, 15, 21], fill=cor(rgb("#6fb548")))
    d.rectangle([4, 10, 21, 15], fill=cor(rgb("#6fb548")))
    d.line([(10, 4), (15, 4)], fill=cor(rgb("#c7ee7c")))
    d.line([(4, 10), (9, 10)], fill=cor(rgb("#c7ee7c")))
    d.line([(16, 10), (21, 10)], fill=cor(rgb("#c7ee7c")))
    ic["mais"] = img
    ic["seta"] = poligonal([(6, 3), (19, 12), (19, 13), (6, 22)], o[3], o[2], o[1])
    ic["seta_esq"] = ic["seta"].transpose(Image.FLIP_LEFT_RIGHT)
    # Chave: argola e dentes.
    img = nova(26, 26)
    d = ImageDraw.Draw(img)
    d.ellipse([3, 3, 13, 13], outline=cor(o[2]), width=3)
    d.arc([3, 3, 13, 13], 170, 290, fill=cor(o[3]))
    d.line([(12, 11), (22, 21)], fill=cor(o[2]), width=3)
    d.line([(17, 21), (20, 18)], fill=cor(o[1]), width=2)
    d.line([(14, 18), (17, 15)], fill=cor(o[1]), width=2)
    ic["chave"] = img
    # Moedas de ouro.
    img = nova(26, 26)
    d = ImageDraw.Draw(img)
    for x, y in ((9, 15), (4, 11), (10, 6)):
        d.ellipse([x, y + 2, x + 12, y + 8], fill=cor(o[1]))
        d.ellipse([x, y, x + 12, y + 6], fill=cor(o[2]))
        d.arc([x + 1, y, x + 11, y + 5], 180, 330, fill=cor(o[3]))
        d.line([(x + 4, y + 3), (x + 8, y + 3)], fill=cor(o[1]))
    ic["ouro"] = img
    # Gema.
    img = poligonal([(7, 4), (18, 4), (23, 10), (12, 22), (2, 10)], rgb("#ff9fb0"), rgb("#d92f52"), rgb("#8d1836"))
    d = ImageDraw.Draw(img)
    d.polygon([(8, 5), (12, 5), (9, 10), (4, 10)], fill=cor(rgb("#ffc6cf")))
    d.line([(3, 10), (22, 10)], fill=cor(rgb("#a3203f")))
    d.polygon([(9, 11), (16, 11), (12, 20)], fill=cor(rgb("#ee5a76")))
    ic["gema"] = img
    # Renome: louros.
    img = nova(26, 26)
    d = ImageDraw.Draw(img)
    d.arc([4, 3, 21, 22], 60, 250, fill=cor(rgb("#418034")), width=2)
    d.arc([4, 3, 21, 22], 290, 120, fill=cor(rgb("#418034")), width=2)
    for lado in (0, 1):
        for x, y in ((3, 6), (2, 10), (2, 14), (4, 18), (8, 21), (6, 3)):
            x2 = x if lado == 0 else 21 - x
            d.ellipse([x2, y, x2 + 3, y + 2], fill=cor(rgb("#86c352")))
            d.point((x2 + 1, y), fill=cor(rgb("#c7ee7c")))
    d.polygon([(12, 7), (13, 7), (15, 11), (19, 11), (16, 14), (17, 18), (12, 16), (8, 18), (9, 14), (6, 11), (10, 11)], fill=cor(o[2]))
    ic["renome"] = img
    # Fragmentos: três lascas de aço.
    img = nova(26, 26)
    d = ImageDraw.Draw(img)
    d.polygon([(4, 9), (10, 2), (13, 8), (8, 13)], fill=cor(e[3]))
    d.polygon([(8, 13), (13, 8), (12, 12)], fill=cor(e[1]))
    d.polygon([(13, 11), (20, 5), (23, 13), (16, 16)], fill=cor(e[2]))
    d.line([(13, 11), (20, 5)], fill=cor(e[3]))
    d.polygon([(5, 17), (13, 15), (17, 21), (9, 23)], fill=cor(e[2]))
    d.line([(5, 17), (13, 15)], fill=cor(e[3]))
    ic["fragmentos"] = img
    # Lingotes de ferro e de aço (barra em perspectiva) e sucata.
    for nome, cs in (("ferro", ("#8d8f99", "#63656f", "#44454e")), ("aco", ("#f2f9ff", "#b4cbdc", "#6f8da6"))):
        img = nova(26, 26)
        d = ImageDraw.Draw(img)
        a, b, c = [rgb(x) for x in cs]
        for x, y in ((7, 5), (2, 12), (11, 12)):
            d.polygon([(x + 2, y), (x + 9, y), (x + 11, y + 3), (x, y + 3)], fill=cor(a))
            d.polygon([(x, y + 3), (x + 11, y + 3), (x + 12, y + 8), (x - 1, y + 8)], fill=cor(b))
            d.line([(x - 1, y + 8), (x + 12, y + 8)], fill=cor(c))
            d.line([(x + 11, y + 4), (x + 12, y + 7)], fill=cor(c))
        ic[nome] = img
    return ic


# Ícones antigos do PixelLab que ficam, sem a moldura quadrada (o botão e a
# etiqueta já são a moldura): recorta por dentro e tira o fundo ligado à borda.
SEM_MOLDURA = {"icone_missoes": 3, "icone_config": 3, "icone_ordem": 5, "icone_bau": 0, "icone_sucata": 0}


def oficina():
    """Bigorna (com a peça em brasa) e martelo da oficina, em separado: o jogo gira o martelo."""
    e = FERRO
    img = nova(84, 46)
    d = ImageDraw.Draw(img)
    d.rectangle([22, 36, 64, 44], fill=cor(rgb("#5b3a24")))     # cepo
    d.rectangle([22, 36, 64, 37], fill=cor(rgb("#8a5d3a")))
    for x in (32, 46, 56):
        d.line([(x, 38), (x, 44)], fill=cor(rgb("#432918")))
    d.polygon([(30, 35), (56, 35), (51, 28), (35, 28)], fill=cor(e[1]))
    d.rectangle([36, 24, 50, 29], fill=cor(e[1]))
    d.polygon([(4, 15), (22, 14), (70, 14), (70, 20), (56, 24), (30, 24), (18, 20)], fill=cor(e[2]))
    d.line([(6, 15), (70, 14)], fill=cor(e[3]), width=2)
    d.line([(32, 24), (55, 24)], fill=cor(e[0]))
    d.rectangle([34, 9, 58, 13], fill=cor(rgb("#e8762c")))      # peça em brasa
    d.rectangle([36, 9, 56, 10], fill=cor(rgb("#ffd76a")))
    bigorna = contornar(img)
    img = nova(30, 44)
    d = ImageDraw.Draw(img)
    d.rectangle([13, 12, 16, 41], fill=cor(rgb("#8a5d3a")))
    d.line([(13, 12), (13, 41)], fill=cor(rgb("#b98553")))
    d.rectangle([3, 3, 24, 13], fill=cor(e[2]))
    d.rectangle([3, 3, 24, 4], fill=cor(e[3]))
    d.rectangle([3, 11, 24, 13], fill=cor(e[1]))
    d.rectangle([24, 5, 27, 11], fill=cor(e[1]))
    return {"bigorna": bigorna, "martelo": contornar(img)}


# Recortes escuros demais no tamanho de ícone: quanto clarear cada um.
CLAREAR = {"icone_config": 1.75, "icone_bau": 1.45, "icone_sucata": 1.6, "icone_ordem": 1.4}


def sem_moldura(nome, margem, limite=60):
    img = Image.open(os.path.join(FONTE, nome + ".png")).convert("RGBA")
    if margem == 0:
        return img
    img = img.crop((margem, margem, img.width - margem, img.height - margem))
    p = img.load()
    w, h = img.size
    fila = deque([(x, y) for x in range(w) for y in (0, h - 1)] + [(x, y) for y in range(h) for x in (0, w - 1)])
    vistos = set(fila)
    fundo = max(((p[x, y][:3]) for x, y in fila), key=[p[x, y][:3] for x, y in fila].count)
    while fila:
        x, y = fila.popleft()
        if sum(abs(p[x, y][i] - fundo[i]) for i in range(3)) > limite:
            continue
        p[x, y] = (0, 0, 0, 0)
        for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
            if 0 <= nx < w and 0 <= ny < h and (nx, ny) not in vistos:
                vistos.add((nx, ny))
                fila.append((nx, ny))
    return img


def prancha(pecas, pasta):
    W = 1500
    im = Image.new("RGBA", (W, 1500), rgb("#5a6b3a") + (255,))
    x = y = alt = 0
    for nome, (img, _b) in pecas.items():
        k = 3
        a = img.resize((img.width * k, img.height * k), Image.NEAREST)
        if x + a.width > W:
            x, y, alt = 0, y + alt + 8, 0
        im.alpha_composite(a, (x, y))
        x += a.width + 8
        alt = max(alt, a.height)
    im.crop((0, 0, W, y + alt)).save(os.path.join(pasta, "prancha_ui.png"))


def main():
    pecas = {}
    botoes(pecas)
    painel(pecas)
    cartoes(pecas)
    quadros(pecas)
    abas(pecas)
    campo(pecas)
    trilhos(pecas)
    chaves(pecas)
    faixa(pecas)
    for nome, img in icones(pecas).items():
        pecas["icone_" + nome] = (contornar(centrar(img)), 0)
    for nome, img in oficina().items():
        pecas[nome] = (img, 0)
    for nome, margem in SEM_MOLDURA.items():
        img = sem_moldura(nome, margem)
        if nome in CLAREAR:
            img = img.point([min(255, int(v * CLAREAR[nome] + 8)) for v in range(256)] * 3 + list(range(256)))
        pecas[nome] = (centrar(contornar(centrar(img, img.width + 2, img.height + 2)), 28, 26), 0)
    arq = os.path.join(SAIDA, "ui.json")
    info = json.load(open(arq, encoding="utf-8"))
    for nome, (img, borda) in pecas.items():
        img.save(os.path.join(SAIDA, nome + ".png"))
        if not nome.endswith(("_sob", "_apertado", "_desligado")):
            info[nome] = {"tamanho": [img.width, img.height], "borda": borda}
    json.dump(info, open(arq, "w", encoding="utf-8", newline="\n"), indent=1, ensure_ascii=False)
    if len(sys.argv) > 1:
        prancha(pecas, sys.argv[1])
    print("DESENHO %d pecas" % len(pecas))


if __name__ == "__main__":
    main()
