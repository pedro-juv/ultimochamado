"""Gera os sprites do herói do jogo (res://sprites/protagonista/) a partir de quadros em alta
resolução recortados por tools/recortar_por_regioes.py (pasta com _indice.txt e uma subpasta
por animação, com quadro_01.png, quadro_02.png...).

- Mapeia as animações da folha para os nomes que o hero.gd usa (idle, run, jump, atk1...).
- Reduz tudo com a mesma escala, para o personagem em pé ficar com --altura px.
- Põe os pés no centro horizontal do canvas (necessário para o flip_h do Godot não deslocar o boneco).
- Escreve info.json com âncora, tamanho, fps e repetição de cada animação (lido por ProtagonistArt).

Uso:
  python tools/montar_heroi_jogo.py <pasta_dos_quadros> [--altura 58]
"""

import argparse
import json
import math
import re
import shutil
from pathlib import Path

import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent

DST = ROOT / "sprites" / "protagonista"

# animação do jogo: (animação da folha, quadros usados [1 = primeiro], fps, repete)
# Folha v4 (protagonista_v4). Quadros com recorte errado na folha (dois bonecos no mesmo quadro)
# ficam de fora: aereo_dash 6, tomando_dano 6 e 7, agachado_chute 1.
# Nos golpes o jogo distribui os quadros pela duração do golpe; o fps só vale para o resto.
# A idle e a crouch não vêm da folha: a idle veio pronta de tools/testar_animacoes.py (pack "new_idle")
# e a crouch veio pronta da pasta TESTE/crouch. As duas ficam em PRONTAS, que o script preserva
# (pasta e entrada no info.json) ao regerar o resto.
PRONTAS = ["idle", "crouch"]

MAP = {
    "run": ("correndo", [1, 2, 3, 4, 5, 6, 7], 14, True),
    "jump": ("pulo", [2, 3], 10, False),
    "fall": ("pulo", [4, 5], 8, False),
    "dash": ("aereo_dash", [7, 8], 16, True),       # investida com rastro azul
    "hurt": ("tomando_dano", [1, 2, 3], 10, False),
    "hurt_air": ("tomando_dano", [3, 4], 8, False),
    "dead": ("tomando_dano", [3, 4, 5], 6, False),
    "atk1": ("combo_hit2", [1, 2, 3], 1, False),    # CTRL: corte lateral
    "atk2": ("combo_hit1", [1, 2, 3], 1, False),    # ALT: arco para cima
    "atk3": ("combo_hit4", [1, 2, 3], 1, False),    # DEL: rajada forte para a frente
    "air": ("aereo_dash", [2, 3, 4], 1, False),     # giro no ar
}

# Manchas soltas menores que isto (px, na resolução da folha) e longe do boneco são sobra de
# rótulo/recorte da folha e são apagadas.
SPECK_MAX = 40
SPECK_DIST = 12

# Áreas apagadas à mão em quadros específicos da folha: (animação, quadro) -> [(x0, y0, x1, y1)].
ERASE = {
    ("combo_hit2", 1): [(176, 30, 194, 53)],   # letra "t" de rótulo da folha
}


def _components(mask: np.ndarray) -> list[np.ndarray]:
    """Componentes conectados (8 vizinhos) de uma máscara; cada um como array de (y, x)."""
    seen = np.zeros_like(mask, dtype=bool)
    h, w = mask.shape
    out = []
    for y0, x0 in zip(*np.nonzero(mask)):
        if seen[y0, x0]:
            continue
        stack = [(y0, x0)]
        seen[y0, x0] = True
        pts = []
        while stack:
            y, x = stack.pop()
            pts.append((y, x))
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    ny, nx = y + dy, x + dx
                    if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not seen[ny, nx]:
                        seen[ny, nx] = True
                        stack.append((ny, nx))
        out.append(np.array(pts))
    return out


def clean(img: Image.Image) -> Image.Image:
    """Apaga manchas pequenas e isoladas (ex.: letra de rótulo que entrou no recorte)."""
    arr = np.array(img.convert("RGBA"))
    comps = _components(arr[..., 3] > 0)
    if len(comps) < 2:
        return img
    big = [c for c in comps if len(c) > SPECK_MAX]
    if not big:
        return img
    keep = np.zeros(arr.shape[:2], dtype=bool)
    for c in big:
        keep[c[:, 0], c[:, 1]] = True
    ky, kx = np.nonzero(keep)
    for c in comps:
        if len(c) > SPECK_MAX:
            continue
        cy, cx = c[:, 0].mean(), c[:, 1].mean()
        d = np.min(np.maximum(np.abs(ky - cy), np.abs(kx - cx)))
        if d > SPECK_DIST:
            arr[c[:, 0], c[:, 1], 3] = 0
    return Image.fromarray(arr)


def shrink(img: Image.Image, s: float) -> Image.Image:
    small = img.resize((max(1, round(img.width * s)), max(1, round(img.height * s))), Image.BOX)
    arr = np.array(small)
    solid = arr[..., 3] >= 128
    rgb = Image.fromarray(arr[..., :3]).quantize(48, method=Image.Quantize.MEDIANCUT).convert("RGB")
    out = np.zeros_like(arr)
    out[..., :3] = np.array(rgb)
    out[..., 3] = np.where(solid, 255, 0)
    return Image.fromarray(out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("origem", type=Path, help="pasta com os quadros recortados (tem _indice.txt)")
    ap.add_argument("--altura", type=int, default=58, help="altura do personagem em pé no jogo (px)")
    args = ap.parse_args()
    src = args.origem

    m = re.search(r"x=(\d+), y=(\d+)", (src / "_indice.txt").read_text(encoding="utf-8"))
    ax, ay = int(m.group(1)), int(m.group(2))
    idle = np.array(Image.open(src / "idle" / "quadro_01.png"))[..., 3] > 0
    rows = np.flatnonzero(idle.any(axis=1))
    s = args.altura / (rows.max() - rows.min() + 1)
    cw, ch = Image.open(src / "idle" / "quadro_01.png").size

    sax, say = ax * s, ay * s
    half = math.ceil(max(sax, cw * s - sax)) + 1
    W, AY = 2 * half, math.ceil(say)
    H = AY + 2

    old = json.loads((DST / "info.json").read_text(encoding="utf-8")) if (DST / "info.json").exists() else {}
    kept = {}
    for name in PRONTAS:
        if (DST / name).is_dir() and name in old.get("animacoes", {}):
            if old["ancora"] != [half, AY] or old["tamanho"] != [W, H]:
                raise SystemExit(f"'{name}' foi feita para âncora {old['ancora']} / tamanho {old['tamanho']}; "
                                 f"refaça-a com tools/testar_animacoes.py para ({half}, {AY}) / {W}x{H}")
            kept[name] = (old["animacoes"][name], {f.name: f.read_bytes() for f in (DST / name).glob("*.png")})
        else:
            print(f"aviso: animação pronta '{name}' não encontrada em {DST}")
    if DST.exists():
        shutil.rmtree(DST)
    info = {"ancora": [half, AY], "tamanho": [W, H], "escala": round(s, 4), "animacoes": {}}
    for name, (spec, files) in kept.items():
        (DST / name).mkdir(parents=True)
        for fname, data in files.items():
            (DST / name / fname).write_bytes(data)
        info["animacoes"][name] = spec
    for name, (src_anim, frames, fps, loop) in MAP.items():
        d = DST / name
        d.mkdir(parents=True)
        for i, q in enumerate(frames):
            raw = Image.open(src / src_anim / f"quadro_{q:02d}.png").convert("RGBA")
            for box in ERASE.get((src_anim, q), []):
                raw.paste((0, 0, 0, 0), box)
            small = shrink(clean(raw), s)
            canvas = Image.new("RGBA", (W, H))
            canvas.paste(small, (half - round(sax), AY - round(say)), small)
            canvas.save(d / f"{i}.png")
        info["animacoes"][name] = {"fps": fps, "repete": loop, "quadros": len(frames)}
    (DST / "info.json").write_text(json.dumps(info, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"escala {s:.3f}, canvas {W}x{H}, âncora ({half}, {AY}), {len(MAP)} animações da folha + {len(kept)} prontas")


if __name__ == "__main__":
    main()
