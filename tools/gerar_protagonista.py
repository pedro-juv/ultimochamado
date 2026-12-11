"""Gera as animações do protagonista (técnico de TI) em pixel art 64x64.

Cada quadro é pintado a partir de uma pose: quadril, pés, mãos, inclinação, notebook,
aba do jaleco e expressão. As poses ficam em ANIMS, no fim do arquivo.

Saída (pasta passada como argumento):
  <animacao>/quadro_NN.png   quadro 64x64, fundo transparente, pés no ponto (32, 62)
  <animacao>/tira.png        todos os quadros lado a lado
  <animacao>/previa.gif      prévia animada ampliada 4x
  folha_completa.png         todas as animações, com nome, ampliada 2x

Uso:
  python tools/gerar_protagonista.py pasta_de_saida
"""

import argparse
import math
import shutil
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

S = 64
YY, XX = np.mgrid[0:S, 0:S].astype(float)

PAL = {
    "out": "#0e0a12",
    "hair": "#5a311f", "hair_l": "#80502f", "hair_d": "#381c11",
    "skin": "#fdc08f", "skin_l": "#ffdab2", "skin_d": "#d68f68",
    "coat": "#2a46de", "coat_l": "#5c7aff", "coat_d": "#1b279e", "coat_dd": "#121a6c",
    "shirt": "#17121c", "shirt_l": "#302a3a", "shirt_d": "#0b080e",
    "pants": "#d9b088", "pants_l": "#efcda2", "pants_d": "#b28862", "pants_dd": "#8a6748",
    "shoe": "#241a24", "shoe_l": "#4a3d4e", "sole": "#e8e4ec",
    "lap": "#3a3440", "lap_l": "#5d5568", "lap_d": "#221c27", "key": "#120e15",
    "screen": "#6ff3ff", "bsod": "#2350e6",
    "eye_w": "#ffffff", "eye": "#1a0f0c", "mouth": "#6b2a24", "teeth": "#ffffff",
}
C = {k: np.array([int(v[i:i + 2], 16) for i in (1, 3, 5)] + [255], dtype=np.uint8) for k, v in PAL.items()}


# ------------------------------------------------------------------ geometria

def V(*a):
    return np.array(a[0] if len(a) == 1 else a, dtype=float)


def rot(v, deg):
    r = math.radians(deg)
    c, s = math.cos(r), math.sin(r)
    return V(v[0] * c - v[1] * s, v[0] * s + v[1] * c)


def unit(deg):
    return V(math.cos(math.radians(deg)), math.sin(math.radians(deg)))


def capsule(a, b, r):
    a, b = V(a), V(b)
    d = b - a
    l2 = float(d @ d)
    t = np.zeros_like(XX) if l2 < 1e-6 else np.clip(((XX - a[0]) * d[0] + (YY - a[1]) * d[1]) / l2, 0, 1)
    return (XX - (a[0] + t * d[0])) ** 2 + (YY - (a[1] + t * d[1])) ** 2 <= r * r + 0.2


def ellipse(c, rx, ry):
    return ((XX - c[0]) / rx) ** 2 + ((YY - c[1]) / ry) ** 2 <= 1.0


def poly(pts):
    im = Image.new("L", (S, S))
    ImageDraw.Draw(im).polygon([(float(p[0]), float(p[1])) for p in pts], fill=255, outline=255)
    return np.array(im) > 0


def shift(m, dx, dy):
    out = np.zeros_like(m)
    ys, yd = slice(max(-dy, 0), S - max(dy, 0)), slice(max(dy, 0), S - max(-dy, 0))
    xs, xd = slice(max(-dx, 0), S - max(dx, 0)), slice(max(dx, 0), S - max(-dx, 0))
    out[yd, xd] = m[ys, xs]
    return out


def dilate(m):
    return m | shift(m, 1, 0) | shift(m, -1, 0) | shift(m, 0, 1) | shift(m, 0, -1)


def limb(a, b, l1, l2, prefer):
    """Junta do meio (joelho/cotovelo) e a ponta alcançável."""
    a, b = V(a), V(b)
    dist = float(np.linalg.norm(b - a))
    u = (b - a) / max(dist, 0.01)
    d = min(max(dist, 0.5), l1 + l2 - 0.05)
    end = a + u * d
    along = (l1 * l1 - l2 * l2 + d * d) / (2 * d)
    off = math.sqrt(max(l1 * l1 - along * along, 0.0))
    perp = V(-u[1], u[0])
    c1, c2 = a + u * along + perp * off, a + u * along - perp * off
    pref = V(prefer)
    return (c1 if (c1 - a) @ pref >= (c2 - a) @ pref else c2), end


# ------------------------------------------------------------------ tela

class Canvas:
    def __init__(self):
        self.rgba = np.zeros((S, S, 4), dtype=np.uint8)

    def part(self, m, base, light=None, dark=None, outline=True):
        """Pinta uma peça com contorno próprio, sombra embaixo/atrás e luz em cima/frente."""
        if not m.any():
            return
        if outline:
            self.rgba[dilate(m) & ~m] = C["out"]
        self.rgba[m] = C[base]
        if dark:
            self.rgba[m & ~shift(m, 2, -2)] = C[dark]
        if light:
            self.rgba[m & ~shift(m, -1, 1) & shift(m, 1, 0)] = C[light]

    def px(self, x, y, col):
        x, y = int(round(x)), int(round(y))
        if 0 <= x < S and 0 <= y < S:
            self.rgba[y, x] = C[col]

    def image(self):
        return Image.fromarray(self.rgba)


# ------------------------------------------------------------------ partes do corpo

THIGH, SHIN = 9.5, 9.0
UPPER, FORE = 7.0, 7.0
LAP_LEN = 15

HAIR_SPIKES = [(-178, 4), (-155, 5), (-132, 5), (-108, 5), (-84, 4), (-60, 3), (-38, 2), (160, 4), (140, 3)]


def shoe(cv, ankle, ang):
    pts = [V(-3, -1), V(1, -1), V(4, 0.5), V(6, 1.5), V(6.5, 3), V(-3, 3)]
    m = poly([ankle + rot(p, ang) for p in pts])
    cv.part(m, "shoe", "shoe_l")
    sole = m & ~shift(m, 0, -1)
    cv.rgba[sole] = C["sole"]


def leg(cv, hip, foot, front, ang):
    knee, ankle = limb(hip, foot, THIGH, SHIN, prefer=(1, 0.15))
    pal = ("pants", "pants_l", "pants_d") if front else ("pants_d", "pants", "pants_dd")
    cv.part(capsule(hip, knee, 3.3) | capsule(knee, ankle, 3.0), *pal)
    shoe(cv, ankle, ang)


def arm(cv, shoulder, hand, front):
    elbow, wrist = limb(shoulder, hand, UPPER, FORE, prefer=(-0.5, 1))
    cuff = elbow + (wrist - elbow) * 0.6
    skin = ("skin", "skin_l", "skin_d") if front else ("skin_d", "skin", None)
    cv.part(capsule(cuff, wrist, 1.8), *skin)
    pal = ("coat", "coat_l", "coat_d") if front else ("coat_d", "coat", "coat_dd")
    cv.part(capsule(shoulder, elbow, 3.0) | capsule(elbow, cuff, 2.8), *pal)
    return wrist


def hand(cv, wrist, front):
    cv.part(ellipse(wrist, 2.3, 2.1), *(("skin", "skin_l", "skin_d") if front else ("skin_d", "skin", None)))


def coat_back(cv, hip, p):
    hem = hip + V(-8 + p["tail"] * 0.8, 12 + p["hem"])
    m = poly([hip + V(-6, -4), hip + V(1, -2), hem + V(6, -2), hem + V(3, 0), hem + V(1.5, -1.5), hem, hem + V(-1, -4)])
    cv.part(m, "coat_d", "coat", "coat_dd")


def coat_front(cv, hip, p):
    hem = hip + V(7 + p["tail"] * 0.3, 10 + p["hem"] * 0.6)
    m = poly([hip + V(1, -3), hip + V(6, -3), hem + V(1, -1), hem, hem + V(-3, 1)])
    cv.part(m, "coat", "coat_l", "coat_d")


def torso(cv, hip, neck):
    cv.part(capsule(neck, neck + V(0.5, -3), 2.0), "skin_d")
    body = poly([neck + V(-6, -1), neck + V(5, -1), hip + V(6, 0), hip + V(-6, 0)])
    cv.part(body, "coat", "coat_l", "coat_d")
    shirt = poly([neck + V(-1, -1), neck + V(4, -1), hip + V(4, -1), hip + V(-1, -1)])
    cv.part(shirt, "shirt", "shirt_l", None)
    cv.part(poly([neck + V(0, -1), neck + V(3, -1), neck + V(1.5, 2)]), "skin_d", outline=False)
    # dobra da lapela
    for t in np.linspace(0, 1, 12):
        q = neck + V(-1, 0) + (hip + V(-1, -1) - neck - V(-1, 0)) * t
        cv.px(q[0] - 1, q[1], "coat_l")


def head(cv, hc, p):
    hm = hc + V(-1, -2)
    hair = ellipse(hm, 7.5, 6.8)
    for ang, ln in HAIR_SPIKES:
        a = ang + p["hair"]
        base = hm + V(math.cos(math.radians(ang)) * 6.0, math.sin(math.radians(ang)) * 5.5)
        tip = hm + V(math.cos(math.radians(a)) * (7.5 + ln), math.sin(math.radians(a)) * (6.8 + ln))
        side = rot(unit(ang), 90) * 3.4
        hair |= poly([base + side, tip, base - side])
    hair |= poly([hc + V(-7, -1), hc + V(-3, -1), hc + V(-3, 6), hc + V(-6, 4)])  # mecha atrás da orelha
    cv.part(hair, "hair", "hair_l", "hair_d")
    # mechas internas (textura)
    for a0, a1 in [((-5, -7), (-2, -4)), ((-1, -9), (1, -5)), ((-7, -3), (-4, -1))]:
        for t in np.linspace(0, 1, 5):
            q = hc + V(a0) + (V(a1) - V(a0)) * t
            cv.px(q[0], q[1], "hair_d")
    face = ellipse(hc + V(1.5, 1), 5.6, 6.3) | poly([hc + V(-3, 3), hc + V(7, 2), hc + V(6, 5), hc + V(3, 8), hc + V(-2, 6)])
    face |= poly([hc + V(6, 1), hc + V(8, 3), hc + V(6, 4)])  # nariz
    cv.part(face, "skin", "skin_l", "skin_d")
    # tira o contorno do rosto que caiu em cima do cabelo (no alto da cabeça)
    cv.rgba[hair & ~face & dilate(face) & (YY < hc[1] - 3)] = C["hair"]
    cv.part(ellipse(hc + V(-2.5, 2), 1.6, 2.2), "skin_d")  # orelha
    # franja: sem contorno em cima (emenda com o cabelo), contorno só onde encosta no rosto
    fringe = poly([hc + V(-4, -7), hc + V(8, -6), hc + V(8.5, -2), hc + V(7, -3), hc + V(6, 0),
                   hc + V(4.5, -3), hc + V(3, 1), hc + V(1.5, -3), hc + V(-0.5, 0), hc + V(-2, -3)])
    edge = dilate(fringe) & ~fringe & face
    cv.rgba[edge] = C["out"]
    cv.rgba[fringe] = C["hair"]
    cv.rgba[fringe & ~shift(fringe, 0, -1)] = C["hair_d"]
    cv.px(hc[0] + 5, hc[1] - 5, "hair_l"); cv.px(hc[0] + 6, hc[1] - 5, "hair_l"); cv.px(hc[0] + 1, hc[1] - 6, "hair_l")
    face_details(cv, hc, p)


def face_details(cv, hc, p):
    ex, ey = hc[0] + 4, hc[1] + 1     # olho da frente
    bx = hc[0] + 0.5                   # olho de trás
    e = p["eye"]
    if e == "x":
        for x0 in (ex, bx):
            cv.px(x0, ey, "eye"); cv.px(x0 + 1, ey + 1, "eye"); cv.px(x0, ey + 2, "eye")
    elif e == "c":
        for x0 in (ex, bx):
            cv.px(x0, ey + 1, "eye"); cv.px(x0 + 1, ey + 1, "eye")
    else:
        dy = 1 if e == "d" else 0      # "d": olhando para baixo
        for x0, w in ((ex, 2), (bx, 2)):
            cv.px(x0 - 1, ey - 1, "eye")                       # sobrancelha brava
            cv.px(x0, ey, "eye"); cv.px(x0 + 1, ey, "eye")     # cílio
            cv.px(x0, ey + 1, "eye_w"); cv.px(x0 + 1, ey + 1, "eye")
            cv.px(x0, ey + 2, "eye_w" if dy == 0 else "eye"); cv.px(x0 + 1, ey + 2, "eye")
    m = p["mouth"]
    mx, my = hc[0] + 4, hc[1] + 5
    if m == "g":       # dentes cerrados
        for dx in range(3):
            cv.px(mx + dx, my, "teeth")
        cv.px(mx - 1, my, "mouth"); cv.px(mx + 3, my, "mouth")
    elif m == "s":     # sorriso
        cv.px(mx, my, "mouth"); cv.px(mx + 1, my + 1, "mouth"); cv.px(mx + 2, my + 1, "mouth"); cv.px(mx + 3, my, "mouth")
    elif m == "o":     # boca aberta (dor)
        cv.px(mx + 1, my, "mouth"); cv.px(mx + 2, my, "mouth"); cv.px(mx + 1, my + 1, "mouth"); cv.px(mx + 2, my + 1, "mouth")
    else:
        cv.px(mx + 1, my, "mouth"); cv.px(mx + 2, my, "mouth")


LAP_W = 7


def laptop(cv, anchor, ang, opn, screen="screen"):
    """Notebook visto de frente (placa larga). Fechado: tampa com logo. Aberto: tela + teclado.
    A mão segura no meio da borda curta; d aponta para a outra ponta."""
    d = unit(ang)
    n = rot(d, -90)
    a = V(anchor) - d * 2
    L, W = LAP_LEN, LAP_W
    if opn < 0.2:
        lo, hi = a - n * (W / 2), a + n * (W / 2)
        lid = poly([lo, lo + d * L, hi + d * L, hi])
        cv.part(lid, "lap", "lap_l", "lap_d")
        for t in np.linspace(1, L - 1, 24):                     # junta tampa/base
            q = lo + d * t + n * 1.2
            cv.px(q[0], q[1], "lap_d")
        c = a + d * (L * 0.55)
        cv.px(c[0], c[1], "lap_l")                               # logo
        return
    # aberto: dobradiça na linha da mão; tela para um lado, teclado para o outro
    kb = poly([a, a + d * L, a + d * L - n * (W * opn), a - n * (W * opn)])
    cv.part(kb, "lap", "lap_l", "lap_d")
    for t in np.arange(2.5, L - 1.5, 2):
        for s in np.arange(1.5, W * opn - 0.5, 2):
            q = a + d * t - n * s
            cv.px(q[0], q[1], "key")
    lid = poly([a, a + d * L, a + d * L + n * W, a + n * W])
    cv.part(lid, "lap", "lap_l", "lap_d")
    inset = poly([a + d * 1.6 + n * 1.6, a + d * (L - 1.6) + n * 1.6, a + d * (L - 1.6) + n * (W - 1.6), a + d * 1.6 + n * (W - 1.6)])
    cv.rgba[inset] = C[screen]
    for k, frac in enumerate((0.35, 0.6)):                      # linhas de texto na tela
        for t in np.linspace(3, L * frac + 2, 8):
            q = a + d * t + n * (2.6 + k * 2)
            cv.px(q[0], q[1], "eye_w" if screen == "bsod" else "lap_d")


# ------------------------------------------------------------------ pose

DEF = dict(
    hip=(31, 45), lean=0.0, bf=(23, 59), ff=(40, 59), bh=(35, 41), fh=(43, 37),
    tail=0.0, hem=0.0, head=(0, 0), lap=-25.0, open=0.0, anchor="f",
    screen="screen", eye="n", mouth="n", two=False, hair=0.0, bfa=0.0, ffa=0.0,
)


def P(**over):
    p = dict(DEF)
    p.update(over)
    return p


def paint(p):
    cv = Canvas()
    hip = V(p["hip"])
    neck = hip + V(p["lean"], -16)
    sh_b, sh_f = neck + V(-3, 2), neck + V(2.5, 2)
    hc = neck + V(2, -8) + V(p["head"])

    bw = arm(cv, sh_b, p["bh"], front=False)
    if not p["two"] and p["anchor"] != "b":
        hand(cv, bw, False)
    coat_back(cv, hip, p)
    leg(cv, hip + V(-1.5, 0), p["bf"], False, p["bfa"])
    leg(cv, hip + V(1.5, 0), p["ff"], True, p["ffa"])
    torso(cv, hip, neck)
    coat_front(cv, hip, p)
    head(cv, hc, p)
    fw = arm(cv, sh_f, p["fh"], front=True)
    if p["lap"] is not None:
        laptop(cv, fw if p["anchor"] == "f" else bw, p["lap"], p["open"], p["screen"])
    if p["two"] or p["anchor"] == "b":
        hand(cv, bw, False)
    hand(cv, fw, True)
    return cv.image()


def lying(p, laptop_at=None):
    """Personagem caído de costas: pinta a pose em pé e gira 90 graus."""
    body = paint(p).rotate(90)
    bbox = body.getbbox()
    body = body.crop(bbox)
    out = Canvas()
    if laptop_at is not None:
        laptop(out, laptop_at, 0, 1.0, "bsod")
    img = out.image()
    img.alpha_composite(body, ((S - body.width) // 2 - 4, 63 - body.height))
    return img


# ------------------------------------------------------------------ animações

def walk(i, n=8):
    t = 2 * math.pi * i / n
    def foot(ph):
        return (31 + 6 * math.cos(ph), 59 - 3 * max(0.0, -math.sin(ph)))
    return P(
        hip=(31, 45 - round(abs(math.sin(t)))), lean=1, ff=foot(t), bf=foot(t + math.pi),
        fh=(34 - 3 * math.cos(t), 49), bh=(28 + 3 * math.cos(t), 47), lap=80 - 10 * math.cos(t),
        tail=-1.5 - 0.8 * math.sin(2 * t), hair=-4,
    )


def run(i, n=8):
    t = 2 * math.pi * i / n
    def foot(ph):
        lift = max(0.0, -math.sin(ph))
        back = max(0.0, -math.cos(ph))
        return (33 + 9 * math.cos(ph), 59 - 6 * lift - 4 * lift * back), 40 * lift * back
    f, fa = foot(t)
    b, ba = foot(t + math.pi)
    return P(
        hip=(31, 44 + round(abs(math.cos(t)))), lean=5, ff=f, bf=b, ffa=fa, bfa=ba,
        fh=(37 - 5 * math.cos(t), 41 + 2 * math.sin(t)), bh=(27 + 5 * math.cos(t), 40),
        lap=165 + 12 * math.cos(t), tail=-4.5 + 1.2 * math.sin(2 * t), hem=-1, hair=-14, head=(1, 0),
    )


def air_spin(i):
    ang = [-20, 70, 160, 250][i]
    hand_pos = V(31, 33) + unit(ang) * 10
    return P(hip=(31, 42), lean=1, bf=(26, 55), ff=(36, 53), bfa=30, ffa=20, fh=tuple(hand_pos),
             bh=(24, 36), lap=ang, open=0.15, tail=[-2, -3, 1, 2][i], hem=-1, mouth="g", hair=-6)


ST_CTRL = dict(hip=(31, 46), bf=(21, 59), ff=(42, 59))
ST_ALT = dict(bf=(23, 59), ff=(40, 59))

ANIMS = {
    # nome: (quadros, fps, repete)
    "idle": ([P(hip=(31, 45 + dy), fh=(43, 37 + dy), bh=(35, 41 + dy), tail=t, hem=-t * 0.5)
              for dy, t in zip([0, 0, 1, 1, 1, 0], [0, -0.5, -1, -1.5, -1, -0.5])], 6, True),
    "andando": ([walk(i) for i in range(8)], 10, True),
    "correndo": ([run(i) for i in range(8)], 14, True),
    "pulo": ([
        P(hip=(31, 49), lean=2, bf=(24, 59), ff=(38, 59), fh=(38, 48), bh=(24, 46), lap=100, tail=-1, hem=1),
        P(hip=(31, 41), lean=1, bf=(27, 56), ff=(36, 52), bfa=30, ffa=20, fh=(41, 32), bh=(24, 33), lap=-40, hem=3, hair=8),
        P(hip=(31, 40), bf=(26, 54), ff=(37, 54), bfa=25, ffa=15, fh=(42, 36), bh=(23, 36), lap=-10, hem=2, hair=4),
    ], 10, False),
    "queda": ([
        P(hip=(31, 41), bf=(27, 58), ff=(36, 57), bfa=15, ffa=25, fh=(44, 33), bh=(20, 32), lap=-60, hem=-4, tail=2, hair=10),
        P(hip=(31, 41), bf=(27, 58), ff=(36, 57), bfa=15, ffa=25, fh=(44, 32), bh=(20, 31), lap=-62, hem=-5, tail=3, hair=12),
    ], 8, True),
    "aterrissagem": ([
        P(hip=(31, 51), lean=4, bf=(24, 59), ff=(39, 59), fh=(42, 46), bh=(25, 48), lap=60, hem=3, tail=1),
        P(hip=(31, 47), lean=2, bf=(24, 59), ff=(39, 59), fh=(42, 42), bh=(30, 44), lap=20, hem=1),
    ], 12, False),
    "esquiva": ([
        P(hip=(30, 48), lean=6, bf=(19, 59), ff=(41, 59), fh=(25, 44), bh=(20, 42), lap=170, tail=-9, hem=-3, hair=-15, head=(1, 1)),
        P(hip=(30, 49), lean=8, bf=(16, 58), ff=(44, 59), fh=(22, 45), bh=(18, 44), lap=175, tail=-12, hem=-4, hair=-20, head=(1, 1)),
        P(hip=(31, 47), lean=4, bf=(22, 59), ff=(40, 59), fh=(35, 44), bh=(26, 44), lap=120, tail=-5, hair=-6),
    ], 14, False),
    "golpe_ctrl": ([
        P(**ST_CTRL, lean=-2, fh=(22, 32), bh=(30, 42), lap=215, tail=2),
        P(**ST_CTRL, lean=1, fh=(31, 28), bh=(28, 42), lap=275, mouth="g"),
        P(**ST_CTRL, lean=4, fh=(47, 37), bh=(27, 42), lap=355, tail=-3, mouth="g"),
        P(**ST_CTRL, lean=4, fh=(47, 43), bh=(28, 43), lap=40, tail=-4, mouth="g"),
        P(**ST_CTRL, lean=1, fh=(42, 42), bh=(32, 42), lap=60, tail=-1),
    ], 16, False),
    "golpe_alt": ([
        P(**ST_ALT, hip=(31, 48), lean=3, fh=(40, 51), bh=(27, 44), lap=30),
        P(**ST_ALT, hip=(31, 46), lean=2, fh=(45, 40), bh=(27, 43), lap=330, open=0.45, mouth="g"),
        P(**ST_ALT, hip=(31, 44), fh=(47, 28), bh=(27, 42), lap=300, open=0.9, head=(0, -1), mouth="g"),
        P(**ST_ALT, hip=(31, 44), fh=(43, 24), bh=(27, 42), lap=280, open=0.0, head=(0, -1), mouth="g"),
        P(**ST_ALT, hip=(31, 45), fh=(41, 40), bh=(29, 43), lap=50),
    ], 16, False),
    "golpe_del": ([
        P(hip=(31, 46), lean=-3, bf=(22, 59), ff=(40, 59), fh=(28, 22), bh=(27, 23), lap=240, tail=2, two=True),
        P(hip=(31, 42), lean=-2, bf=(24, 57), ff=(39, 57), fh=(33, 16), bh=(32, 17), lap=265, open=0.25, hem=1, two=True),
        P(hip=(31, 45), lean=4, bf=(22, 59), ff=(41, 59), fh=(45, 30), bh=(44, 31), lap=15, open=0.5, mouth="g", tail=-3, two=True),
        P(hip=(31, 49), lean=7, bf=(20, 59), ff=(43, 59), fh=(46, 44), bh=(45, 45), lap=80, open=0.85, mouth="g", tail=-5, hem=-2, head=(1, 1), two=True),
        P(hip=(31, 50), lean=7, bf=(20, 59), ff=(43, 59), fh=(46, 45), bh=(45, 46), lap=82, open=0.85, mouth="g", tail=-4, hem=-1, head=(1, 1), two=True),
        P(hip=(31, 46), lean=2, bf=(22, 59), ff=(40, 59), fh=(41, 43), bh=(39, 43), lap=60, two=True),
    ], 14, False),
    "golpe_aereo": ([air_spin(i) for i in range(4)], 16, False),
    "dano": ([
        P(hip=(30, 45), lean=-4, bf=(25, 59), ff=(37, 59), fh=(40, 31), bh=(22, 33), lap=235, open=0.4, head=(-1, 0), eye="x", mouth="o", tail=2, hair=8),
        P(hip=(29, 46), lean=-5, bf=(25, 59), ff=(37, 59), fh=(41, 33), bh=(21, 35), lap=245, open=0.3, head=(-1, 0), eye="x", mouth="o", tail=3, hair=8),
    ], 10, False),
    "morte": ([
        P(hip=(30, 45), lean=-4, bf=(25, 59), ff=(37, 59), fh=(40, 31), bh=(22, 33), lap=235, open=0.4, head=(-1, 0), eye="x", mouth="o", tail=2, hair=8),
        P(hip=(29, 50), lean=-6, bf=(24, 59), ff=(36, 59), fh=(40, 40), bh=(20, 41), lap=250, open=0.5, eye="x", mouth="o", tail=3),
        "kneel",
        "lying_x",
        "lying_c",
    ], 8, False),
    "digitando": ([
        P(hip=(31, 45), bf=(25, 59), ff=(38, 59), bh=(31, 43), fh=(37 + dx, 46 + dy), anchor="b", lap=0, open=0.6,
          two=True, head=(1, 1), eye="d", tail=-0.5 * dy)
        for dx, dy in [(0, 0), (2, -1), (-1, 0), (1, -1)]
    ], 8, True),
    "vitoria": ([
        P(hip=(31, 45 - b), bf=(25, 59), ff=(37, 59), fh=(43, 19 - b), bh=(25, 47 - b), lap=-40, open=0.9, mouth="s", hair=h, tail=-b)
        for b, h in [(0, 0), (1, 4), (1, 6), (0, 2)]
    ], 8, True),
}

SPECIAL = {
    "kneel": lambda: paint(P(hip=(30, 53), lean=-3, bf=(22, 59), ff=(36, 58), fh=(38, 50), bh=(23, 50), lap=None, eye="x", head=(0, 2), tail=2, hem=-2)),
    "lying_x": lambda: lying(P(hip=(31, 44), bf=(29, 59), ff=(34, 59), fh=(36, 50), bh=(26, 50), lap=None, eye="x", mouth="o"), laptop_at=(48, 62)),
    "lying_c": lambda: lying(P(hip=(31, 44), bf=(29, 59), ff=(34, 59), fh=(36, 50), bh=(26, 50), lap=None, eye="c"), laptop_at=(48, 62)),
}


# ------------------------------------------------------------------ saída

def render(frames):
    return [SPECIAL[f]() if isinstance(f, str) else paint(f) for f in frames]


def save_preview(frames, fps, path, scale=4):
    bg = (38, 36, 58, 255)
    out = []
    for f in frames:
        c = Image.new("RGBA", f.size, bg)
        c.alpha_composite(f)
        out.append(c.resize((S * scale, S * scale), Image.NEAREST).convert("RGB"))
    out[0].save(path, save_all=True, append_images=out[1:], duration=int(1000 / fps), loop=0)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("saida")
    ap.add_argument("--so", help="gera só esta animação (para testar)")
    args = ap.parse_args()
    out = Path(args.saida)
    out.mkdir(parents=True, exist_ok=True)

    rows = []
    for name, (frames, fps, loop) in ANIMS.items():
        if args.so and name != args.so:
            continue
        imgs = render(frames)
        d = out / name
        if d.exists():
            shutil.rmtree(d)
        d.mkdir()
        strip = Image.new("RGBA", (S * len(imgs), S))
        for i, im in enumerate(imgs):
            im.save(d / f"quadro_{i + 1:02d}.png")
            strip.alpha_composite(im, (i * S, 0))
        strip.save(d / "tira.png")
        save_preview(imgs, fps, d / "previa.gif")
        rows.append((name, imgs, fps, loop))
        print(f"{name}: {len(imgs)} quadros, {fps} fps{'' if loop else ', não repete'}")

    if args.so:
        return
    label_w, gap = 90, 2
    cols = max(len(r[1]) for r in rows)
    sheet = Image.new("RGBA", (label_w + cols * (S + gap), len(rows) * (S + gap)), (38, 36, 58, 255))
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default()
    for r, (name, imgs, fps, loop) in enumerate(rows):
        y = r * (S + gap)
        draw.text((4, y + S // 2 - 10), name, fill=(242, 240, 255), font=font)
        draw.text((4, y + S // 2 + 2), f"{len(imgs)} q, {fps} fps", fill=(141, 138, 168), font=font)
        for i, im in enumerate(imgs):
            sheet.alpha_composite(im, (label_w + i * (S + gap), y))
    sheet = sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST)
    sheet.save(out / "folha_completa.png")


if __name__ == "__main__":
    main()
