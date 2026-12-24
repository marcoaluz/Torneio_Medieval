"""Arte de abertura: parte de game/art/fontes/titulo/arte_1.png, completa o ceu
na faixa preta do topo e clareia para o tom da vila e da arena (por do sol
dourado, ceu azulado, panos vivos). python -E -P tools/ajustar_titulo.py
"""
import os

import numpy as np
from PIL import Image

RAIZ = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
FAIXA = 26  # linhas pretas no topo do original

a = np.asarray(Image.open(os.path.join(RAIZ, "game/art/fontes/titulo/arte_1.png")).convert("RGB")).astype(float) / 255
h, w, _ = a.shape
# ceu do topo: as 14 linhas logo abaixo (so nuvem, sem lanca), espelhadas e esticadas; emenda sem costura
linhas = FAIXA + ((FAIXA - 1 - np.arange(FAIXA)) * 14 // FAIXA)
a[:FAIXA] = a[linhas]
a[:FAIXA, :14] = a[:FAIXA, 14:28][:, ::-1]  # tira a ponta do mastro da esquerda
y, x = np.mgrid[0:h, 0:w]
lum = a @ np.array([0.299, 0.587, 0.114])
sat = a.max(-1) - a.min(-1)
c = np.clip(a, 0, 1) ** 0.74 * 1.12
l2 = (c @ np.array([0.299, 0.587, 0.114]))[..., None]
c = l2 + (c - l2) * 1.5
# cinzas do ceu ganham azul no alto e rosa perto do sol; o resto fica
perto = np.clip(1 - np.hypot((x - 226) / 210.0, (y - 135) / 110.0), 0, 1)[..., None]
tinta = np.array([0.72, 0.92, 1.38]) * (1 - perto) + np.array([1.28, 0.98, 0.92]) * perto
forca = (np.clip((0.16 - sat) / 0.1, 0, 1) * (lum > 0.2) * np.clip((150 - y) / 40.0, 0, 1))[..., None]
c = c * (1 + (tinta - 1) * forca * 0.85)
img = Image.fromarray((np.clip(c, 0, 1) * 255).astype(np.uint8)).quantize(96, dither=Image.Dither.NONE).convert("RGB")
img.save(os.path.join(RAIZ, "game/art/sprites/titulo/arte.png"), optimize=True)
print("titulo:", img.size)
