"""Monta animações de jogo a partir de uma folha de sprites com uma animação por linha.

Recorta cada linha (usando tools/fatiar_folha.py), dá o nome de cada animação, reduz todos os
quadros com a MESMA escala (definida pela altura do 1º quadro da 1ª linha) e encaixa cada quadro
num canvas fixo (padrão 64x64) com os pés na linha 62 e o corpo centralizado em x = 32.

Saída:
  <nome>/quadro_NN.png        quadro final (64x64)
  <nome>/tira.png             quadros lado a lado
  <nome>/previa.gif           prévia animada ampliada 4x
  <nome>/original/quadro_NN.png   recorte na resolução da folha
  folha_completa.png          todas as animações com nome, ampliada 2x

Uso:
  python tools/montar_animacoes.py folha.png saida --nomes idle,andando,correndo,pulo --cortar-esquerda 205
"""

import argparse
import shutil
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, str(Path(__file__).parent))
from fatiar_folha import extract_groups  # noqa: E402

FPS = {"idle": 6, "andando": 8, "correndo": 12, "pulo": 8, "queda": 8, "esquiva": 14, "dano": 10, "morte": 8}
BG = (38, 36, 58, 255)


def anchor_x(img: Image.Image) -> float:
    """Meio do corpo: média entre o centro da cabeça (topo) e o centro dos pés (base)."""
    a = np.array(img)[..., 3] > 127
    ys, xs = np.nonzero(a)
    top, bot = ys.min(), ys.max()
    h = bot - top + 1
    head = xs[ys <= top + h * 0.25]
    feet = xs[ys >= bot - h * 0.12]
    return 0.5 * (head.mean() + feet.mean())


def shrink(img: Image.Image, s: float, colors: int) -> Image.Image:
    w, h = max(1, round(img.width * s)), max(1, round(img.height * s))
    small = img.resize((w, h), Image.BOX)
    arr = np.array(small)
    solid = arr[..., 3] >= 128
    rgb = Image.fromarray(arr[..., :3]).quantize(colors, method=Image.Quantize.MEDIANCUT).convert("RGB")
    out = np.zeros_like(arr)
    out[..., :3] = np.array(rgb)
    out[..., 3] = np.where(solid, 255, 0)
    return Image.fromarray(out)


def save_preview(frames, fps, path, scale=4):
    out = []
    for f in frames:
        c = Image.new("RGBA", f.size, BG)
        c.alpha_composite(f)
        out.append(c.resize((f.width * scale, f.height * scale), Image.NEAREST).convert("RGB"))
    out[0].save(path, save_all=True, append_images=out[1:], duration=int(1000 / fps), loop=0)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("folha")
    ap.add_argument("saida")
    ap.add_argument("--nomes", required=True, help="nomes das animações, em ordem de linha, separados por vírgula")
    ap.add_argument("--cortar-esquerda", type=int, default=0, help="ignora esta largura à esquerda (rótulos)")
    ap.add_argument("--tamanho", type=int, default=64)
    ap.add_argument("--altura", type=int, default=58, help="altura do personagem em pé no quadro final")
    ap.add_argument("--cores", type=int, default=40, help="máximo de cores por quadro")
    args = ap.parse_args()

    S = args.tamanho
    names = [n.strip() for n in args.nomes.split(",")]
    src = Image.open(args.folha).convert("RGBA")
    if args.cortar_esquerda:
        src = src.crop((args.cortar_esquerda, 0, src.width, src.height))
    groups = extract_groups(src)
    if len(groups) != len(names):
        sys.exit(f"a folha tem {len(groups)} linhas, mas foram dados {len(names)} nomes")

    scale = args.altura / groups[0][0]["img"].height
    print(f"escala {scale:.3f} (altura do 1º quadro: {groups[0][0]['img'].height}px)")
    out_dir = Path(args.saida)
    out_dir.mkdir(parents=True, exist_ok=True)

    rows = []
    for name, frames in zip(names, groups):
        d = out_dir / name
        if d.exists():
            shutil.rmtree(d)
        (d / "original").mkdir(parents=True)
        finals = []
        for i, f in enumerate(frames, 1):
            f["img"].save(d / "original" / f"quadro_{i:02d}.png")
            small = shrink(f["img"], scale, args.cores)
            canvas = Image.new("RGBA", (S, S))
            x = round(S / 2 - anchor_x(small))
            if small.width <= S:
                x = min(max(x, 0), S - small.width)   # empurra para dentro em vez de cortar
            y = (S - 1) - small.height
            if x < 0 or y < 0 or x + small.width > S:
                print(f"  aviso: {name} quadro {i} passou do canvas e foi cortado")
            canvas.paste(small, (x, y), small)
            canvas.save(d / f"quadro_{i:02d}.png")
            finals.append(canvas)
        strip = Image.new("RGBA", (S * len(finals), S))
        for i, c in enumerate(finals):
            strip.alpha_composite(c, (i * S, 0))
        strip.save(d / "tira.png")
        fps = FPS.get(name, 8)
        save_preview(finals, fps, d / "previa.gif")
        rows.append((name, finals, fps))
        print(f"{name}: {len(finals)} quadros, {fps} fps")

    label_w, gap = 90, 2
    cols = max(len(r[1]) for r in rows)
    sheet = Image.new("RGBA", (label_w + cols * (S + gap), len(rows) * (S + gap)), BG)
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default()
    for r, (name, imgs, fps) in enumerate(rows):
        y = r * (S + gap)
        draw.text((4, y + S // 2 - 10), name, fill=(242, 240, 255), font=font)
        draw.text((4, y + S // 2 + 2), f"{len(imgs)} q, {fps} fps", fill=(141, 138, 168), font=font)
        for i, im in enumerate(imgs):
            sheet.alpha_composite(im, (label_w + i * (S + gap), y))
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(out_dir / "folha_completa.png")


if __name__ == "__main__":
    main()
