# Escreve game/scenes/ui/tema_jogo.tres (tema de toda a interface) a partir das
# peças de game/art/ui/ (tools/desenhar_ui.py) e das fontes de game/fonts/.
# Rodar com `python -I tools/gerar_tema.py`. Editar aqui, não no .tres.
# Variações (theme_type_variation):
#   Button: BotaoVerde (ação principal), BotaoOuro (prêmio/compra), BotaoVermelho
#     (perigo), BotaoFechar (o X), BotaoIcone (ícone sozinho), Aba, AbaAtiva
#   PanelContainer: Cartao, CartaoDestaque, CartaoPronto, CartaoApagado, Chip,
#     Selo, Faixa, PainelTela (tela inteira com cabeçalho sobre a moldura)
#   Label: Titulo (faixa), Destaque, Suave, Certo, Erro, Selo
#   ProgressBar: BarraVerde, BarraAzul, BarraVermelha
import json
import os

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ARTE = os.path.join(RAIZ, "game", "art", "ui")
SAIDA = os.path.join(RAIZ, "game", "scenes", "ui", "tema_jogo.tres")
INFO = json.load(open(os.path.join(ARTE, "ui.json"), encoding="utf-8"))

ext, sub, prop = [], [], []


def textura(nome):
    linha = '[ext_resource type="Texture2D" path="res://game/art/ui/%s.png" id="%s"]' % (nome, nome)
    if linha not in ext:
        ext.append(linha)
    return 'ExtResource("%s")' % nome


def caixa(ident, nome, margem, borda=None, estica=True):
    """StyleBoxTexture; margem = (esq, cima, dir, baixo). As peças novas têm o meio liso: esticam."""
    if borda is None:
        base = nome
        for s in ("_sob", "_apertado", "_desligado"):
            base = base.replace(s, "")
        borda = INFO[base]["borda"]
    b = borda if isinstance(borda, tuple) else (borda,) * 4
    eixo = "" if estica else "axis_stretch_horizontal = 2\naxis_stretch_vertical = 2\n"
    sub.append('[sub_resource type="StyleBoxTexture" id="%s"]\n' % ident
               + "content_margin_left = %.1f\ncontent_margin_top = %.1f\ncontent_margin_right = %.1f\ncontent_margin_bottom = %.1f\n" % margem
               + "texture = %s\n" % textura(nome)
               + "texture_margin_left = %.1f\ntexture_margin_top = %.1f\ntexture_margin_right = %.1f\ntexture_margin_bottom = %.1f\n" % b
               + eixo)
    return 'SubResource("%s")' % ident


def plana(ident, cor, extra=""):
    sub.append('[sub_resource type="StyleBoxFlat" id="%s"]\nbg_color = %s\n%s' % (ident, cor, extra))
    return 'SubResource("%s")' % ident


def vazia(ident, m=(0, 0, 0, 0)):
    sub.append('[sub_resource type="StyleBoxEmpty" id="%s"]\n' % ident
               + "content_margin_left = %.1f\ncontent_margin_top = %.1f\ncontent_margin_right = %.1f\ncontent_margin_bottom = %.1f\n" % m)
    return 'SubResource("%s")' % ident


def cor(h, a=1.0):
    h = h.lstrip("#")
    return "Color(%s, %s)" % (", ".join("%.4g" % (int(h[i:i + 2], 16) / 255) for i in (0, 2, 4)), "%.4g" % a)


def p(chave, valor):
    prop.append("%s = %s" % (chave, valor))


TINTA = cor("#160c0b")
CREME, OURO, SUAVE = cor("#f3e6c8"), cor("#ffd86b"), cor("#bfa98c")

# --- Fontes: corpo em pixel (Jersey 25) e títulos góticos (Grenze Gotisch) ---
for ident, arq in (("jersey", "jersey_25"), ("jersey_ext", "jersey_25_ext"), ("gotica", "grenze_gotisch_bold")):
    ext.append('[ext_resource type="FontFile" path="res://game/fonts/%s.woff2" id="%s"]' % (arq, ident))
sub.append('[sub_resource type="FontVariation" id="corpo"]\nbase_font = ExtResource("jersey")\nfallbacks = Array[Font]([ExtResource("jersey_ext")])\n')
sub.append('[sub_resource type="FontVariation" id="titulo"]\nbase_font = ExtResource("gotica")\nfallbacks = Array[Font]([ExtResource("jersey")])\n')

p("default_font", 'SubResource("corpo")')
p("default_font_size", 24)

# --- Botões ---
M = (18, 10, 18, 14)
AP = (18, 14, 18, 10)
desl = caixa("botao_desligado", "botao_desligado", M)


def botao(tipo, suf, margem=M, apertado=AP, fonte=CREME, sob=cor("#fff8e2"), ap=cor("#f6e2b0"), contorno=TINTA):
    n = tipo or "Button"
    ident = "botao" + suf + ("_i" if tipo in ("BotaoIcone", "BotaoFechar") else "")
    if tipo:
        p(n + "/base_type", '&"Button"')
    p(n + "/styles/normal", caixa(ident, "botao" + suf, margem))
    p(n + "/styles/hover", caixa(ident + "_sob", "botao" + suf + "_sob", margem))
    p(n + "/styles/pressed", caixa(ident + "_apertado", "botao" + suf + "_apertado", apertado))
    p(n + "/styles/hover_pressed", 'SubResource("%s_apertado")' % ident)
    p(n + "/styles/disabled", desl if margem == M else caixa(ident + "_desligado", "botao_desligado", margem))
    p(n + "/styles/focus", 'SubResource("sem_foco")')
    p(n + "/colors/font_color", fonte)
    p(n + "/colors/font_hover_color", sob)
    p(n + "/colors/font_focus_color", fonte)
    p(n + "/colors/font_pressed_color", ap)
    p(n + "/colors/font_hover_pressed_color", ap)
    p(n + "/colors/font_disabled_color", cor("#a0948a"))
    p(n + "/colors/font_outline_color", contorno)
    p(n + "/colors/icon_disabled_color", "Color(0.62, 0.6, 0.58, 0.8)")
    p(n + "/constants/outline_size", 6)
    p(n + "/constants/h_separation", 8)
    p(n + "/font_sizes/font_size", 24)


sub.append('[sub_resource type="StyleBoxEmpty" id="sem_foco"]\n')
botao("", "")
botao("BotaoVerde", "_verde", fonte=cor("#fbffe6"))
botao("BotaoOuro", "_ouro", fonte=cor("#fff8dc"))
botao("BotaoVermelho", "_vermelho", fonte=cor("#fff0e2"))
I, IA = (8, 6, 8, 10), (8, 10, 8, 6)
botao("BotaoIcone", "", I, IA)
botao("BotaoFechar", "_vermelho", I, IA)

for tipo, ativa in (("Aba", False), ("AbaAtiva", True)):
    b = (10, 10, 10, 4)
    normal = caixa("aba_ativa" if ativa else "aba", "aba_apertado" if ativa else "aba", (14, 10, 14, 10), b)
    p(tipo + "/base_type", '&"Button"')
    p(tipo + "/styles/normal", normal)
    p(tipo + "/styles/hover", normal if ativa else caixa("aba_sob", "aba_sob", (14, 10, 14, 10), b))
    p(tipo + "/styles/pressed", normal if ativa else caixa("aba_apertada", "aba_apertado", (14, 10, 14, 10), b))
    p(tipo + "/styles/hover_pressed", 'SubResource("%s")' % ("aba_ativa" if ativa else "aba_apertada"))
    p(tipo + "/styles/disabled", caixa("aba_desligado_" + tipo, "aba_desligado", (14, 10, 14, 10), b))
    p(tipo + "/styles/focus", 'SubResource("sem_foco")')
    p(tipo + "/colors/font_color", cor("#ffe9a8") if ativa else cor("#cdb797"))
    p(tipo + "/colors/font_hover_color", cor("#ffe9a8") if ativa else CREME)
    p(tipo + "/colors/font_pressed_color", cor("#ffe9a8"))
    p(tipo + "/colors/font_hover_pressed_color", cor("#ffe9a8"))
    p(tipo + "/colors/font_outline_color", TINTA)
    p(tipo + "/constants/outline_size", 6)
    p(tipo + "/constants/h_separation", 6)
    p(tipo + "/font_sizes/font_size", 24)

for estado, ident in (("normal", "botao"), ("hover", "botao_sob"), ("pressed", "botao_apertado"), ("disabled", "botao_desligado")):
    p("OptionButton/styles/" + estado, 'SubResource("%s")' % ident)
p("OptionButton/styles/focus", 'SubResource("sem_foco")')
p("OptionButton/constants/arrow_margin", 12)

# Chave liga/desliga: sem moldura de botão, dentro do cartão.
plano = vazia("chave", (4, 14, 4, 14))
for estado in ("normal", "hover", "pressed", "hover_pressed", "disabled", "focus"):
    p("CheckButton/styles/" + estado, plano)
p("CheckButton/colors/font_color", CREME)
p("CheckButton/colors/font_pressed_color", CREME)
p("CheckButton/colors/font_hover_color", CREME)
p("CheckButton/colors/font_hover_pressed_color", CREME)
p("CheckButton/icons/checked", textura("chave_ligada"))
p("CheckButton/icons/unchecked", textura("chave_desligada"))
p("CheckButton/icons/checked_disabled", textura("chave_ligada_desligado"))
p("CheckButton/icons/unchecked_disabled", textura("chave_desligada_desligado"))

# --- Caixas ---
PAINEIS = {
    "PanelContainer": ("painel", (24, 20, 24, 20), None, False),
    "PainelTela": ("painel", (24, 4, 24, 20), None, False),
    "Cartao": ("cartao", (12, 8, 12, 9), None, True),
    "CartaoDestaque": ("cartao_destaque", (12, 8, 12, 9), None, True),
    "CartaoPronto": ("cartao_pronto", (12, 8, 12, 9), None, True),
    "CartaoApagado": ("cartao_apagado", (12, 8, 12, 9), None, True),
    "Chip": ("chip", (8, 2, 10, 3), None, True),
    "Selo": ("selo", (8, 0, 8, 3), None, True),
    "Faixa": ("faixa", (42, 0, 42, 7), (32, 8, 32, 14), True),
}
for tipo, (arte, m, b, estica) in PAINEIS.items():
    if tipo != "PanelContainer":
        p(tipo + "/base_type", '&"PanelContainer"')
    p(tipo + "/styles/panel", caixa("p_" + tipo.lower(), arte, m, b, estica))
p("Panel/styles/panel", plana("fundo", cor("#241813")))
p("Nicho/base_type", '&"Panel"')  # nicho escuro atrás de um retrato ou de uma cena
p("Nicho/styles/panel", caixa("p_nicho", "campo", (6, 6, 6, 6), None, False))

# --- Textos ---
p("Label/colors/font_color", CREME)
for tipo, c in (("Destaque", OURO), ("Suave", SUAVE), ("Certo", cor("#b4e07a")), ("Erro", cor("#ff9a7a"))):
    p(tipo + "/base_type", '&"Label"')
    p(tipo + "/colors/font_color", c)
p("Titulo/base_type", '&"Label"')
p("Titulo/fonts/font", 'SubResource("titulo")')
p("Titulo/font_sizes/font_size", 32)
p("Titulo/colors/font_color", cor("#ffe9b0"))
p("Titulo/colors/font_outline_color", cor("#2a0d0d"))
p("Titulo/constants/outline_size", 8)

# --- Campo de texto, barras, rolagem, régua e menu ---
campo = caixa("campo", "campo", (12, 8, 12, 8))
p("LineEdit/styles/normal", campo)
p("LineEdit/styles/focus", campo)
p("LineEdit/styles/read_only", campo)
p("LineEdit/colors/font_color", CREME)
p("LineEdit/colors/font_placeholder_color", cor("#8d7a66"))
p("LineEdit/colors/caret_color", OURO)
trilho = caixa("trilho", "trilho", (0, 0, 0, 0))
for tipo, enche in (("ProgressBar", "ouro"), ("BarraVerde", "verde"), ("BarraAzul", "azul"), ("BarraVermelha", "vermelho")):
    if tipo != "ProgressBar":
        p(tipo + "/base_type", '&"ProgressBar"')
    p(tipo + "/styles/background", trilho)
    p(tipo + "/styles/fill", caixa("cheio_" + enche, "cheio_" + enche, (0, 0, 0, 0)))
    p(tipo + "/font_sizes/font_size", 22)
    p(tipo + "/colors/font_color", cor("#fff8e2"))
    p(tipo + "/colors/font_outline_color", TINTA)
    p(tipo + "/constants/outline_size", 6)
CANTOS = "corner_radius_top_left = 4\ncorner_radius_top_right = 4\ncorner_radius_bottom_right = 4\ncorner_radius_bottom_left = 4\n"
MARG = "content_margin_left = 5.0\ncontent_margin_right = 5.0\ncontent_margin_top = 5.0\ncontent_margin_bottom = 5.0\n"
fundo_r = plana("rolagem_fundo", cor("#150c0b", 0.55), MARG + CANTOS)
puxador = plana("rolagem", cor("#a56d3f"), MARG + CANTOS)
puxador2 = plana("rolagem_sob", cor("#e2ab45"), MARG + CANTOS)
for t in ("VScrollBar", "HScrollBar"):
    p(t + "/styles/scroll", fundo_r)
    p(t + "/styles/scroll_focus", fundo_r)
    p(t + "/styles/grabber", puxador)
    p(t + "/styles/grabber_highlight", puxador2)
    p(t + "/styles/grabber_pressed", puxador2)
p("ScrollContainer/constants/scrollbar_h_separation", 6)
p("HSlider/styles/slider", caixa("regua", "trilho", (0, 9, 0, 9)))
p("HSlider/styles/grabber_area", caixa("regua_cheia", "cheio_ouro", (0, 9, 0, 9)))
p("HSlider/styles/grabber_area_highlight", 'SubResource("regua_cheia")')
for g in ("grabber", "grabber_highlight", "grabber_disabled"):
    p("HSlider/icons/" + g, textura("puxador"))
p("PopupMenu/styles/panel", caixa("menu", "cartao", (10, 8, 10, 8)))
p("PopupMenu/styles/hover", caixa("menu_sob", "cartao_destaque", (10, 8, 10, 8)))
p("PopupMenu/font_sizes/font_size", 24)
p("PopupMenu/constants/v_separation", 24)
p("PopupMenu/colors/font_color", CREME)
p("PopupMenu/colors/font_hover_color", OURO)

for t, v in (("VBoxContainer", 8), ("HBoxContainer", 8)):
    p(t + "/constants/separation", v)
for eixo in ("h", "v"):
    p("HFlowContainer/constants/%s_separation" % eixo, 6)
    p("GridContainer/constants/%s_separation" % eixo, 8)

with open(SAIDA, "w", encoding="utf-8", newline="\n") as f:
    f.write("[gd_resource type=\"Theme\" load_steps=%d format=3]\n\n" % (len(ext) + len(sub) + 1))
    f.write("\n".join(ext) + "\n\n")
    f.write("\n".join(sub) + "\n[resource]\n" + "\n".join(prop) + "\n")
print("TEMA %d texturas, %d caixas, %d propriedades" % (len(ext), len(sub), len(prop)))
