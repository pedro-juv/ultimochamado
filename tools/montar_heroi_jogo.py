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
MAP = {
    "idle": ("idle", [1, 2, 3, 4], 6, True),
    "run": ("correndo", [1, 2, 3, 4], 12, True),
    "jump": ("pulo", [2, 3], 10, False),
    "fall": ("pulo", [4], 1, False),
    "dash": ("correndo", [4], 1, False),
    "hurt": ("tomando_dano", [1, 2, 3], 10, False),
    "hurt_air": ("hit_aereo", [2, 3], 8, False),
    "dead": ("tomando_dano", [3, 4, 5], 6, False),
    "atk1": ("ataque_combo", [2], 1, False),   # golpe lateral (CTRL)
    "atk2": ("ataque_combo", [3], 1, False),   # para cima (ALT)
    "atk3": ("ataque_combo", [4], 1, False),   # golpe forte (DEL)
    "air": ("ataque_aereo", [1, 2, 3], 10, False),
}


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

    if DST.exists():
        shutil.rmtree(DST)
    info = {"ancora": [half, AY], "tamanho": [W, H], "escala": round(s, 4), "animacoes": {}}
    for name, (src_anim, frames, fps, loop) in MAP.items():
        d = DST / name
        d.mkdir(parents=True)
        for i, q in enumerate(frames):
            small = shrink(Image.open(src / src_anim / f"quadro_{q:02d}.png"), s)
            canvas = Image.new("RGBA", (W, H))
            canvas.paste(small, (half - round(sax), AY - round(say)), small)
            canvas.save(d / f"{i}.png")
        info["animacoes"][name] = {"fps": fps, "repete": loop, "quadros": len(frames)}
    (DST / "info.json").write_text(json.dumps(info, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"escala {s:.3f}, canvas {W}x{H}, âncora ({half}, {AY}), {len(MAP)} animações")


if __name__ == "__main__":
    main()
