"""Separa uma folha de sprites (sprite sheet) em animações e quadros.

Cada linha da folha vira uma pasta com:
  tira.png       a linha inteira, fundo transparente
  quadro_NN.png  cada quadro recortado
  previa.gif     prévia animada (ampliada 3x, quadros alinhados pelos pés)

Quadros que se encostam (espada, rastro, pé no vizinho) são separados pelo "vale" de menor
quantidade de tinta entre dois corpos.

Uso:
  python tools/fatiar_folha.py folha.png pasta_de_saida [--debug cortes.png]
"""

import argparse
import shutil
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROW_GAP = 2          # linhas vazias que separam duas animações
MIN_FRAME_W = 10     # quadro mais estreito aceito (px)
PAD = 1
PREVIEW_SCALE = 3
PREVIEW_BG = (38, 36, 58)
PREVIEW_MS = 110


def ink_mask(img: np.ndarray) -> np.ndarray:
    bg = img[0, 0].astype(int)
    alpha = img[..., 3]
    if bg[3] < 128:
        return alpha > 128
    diff = np.abs(img[..., :3].astype(int) - bg[:3]).sum(axis=2)
    return (alpha > 128) & (diff > 30)


def runs(flags: np.ndarray, max_gap: int):
    """Faixas de True, unindo buracos menores que max_gap."""
    out = []
    start = None
    gap = 0
    for i, f in enumerate(flags):
        if f:
            if start is None:
                start = i
            end = i
            gap = 0
        elif start is not None:
            gap += 1
            if gap >= max_gap:
                out.append((start, end))
                start = None
    if start is not None:
        out.append((start, end))
    return out


def split_band(cols: np.ndarray) -> list:
    """Divide a faixa em intervalos de colunas, um por quadro."""
    nz = cols[cols > 0]
    thr = max(2, int(np.percentile(nz, 90) * 0.18))
    segs = [list(s) for s in runs(cols > thr, 2)]
    # junta pedaços estreitos (braço, ponta de arma) ao vizinho mais perto
    changed = True
    while changed and len(segs) > 1:
        changed = False
        for i, (a, b) in enumerate(segs):
            if b - a + 1 >= MIN_FRAME_W:
                continue
            left = a - segs[i - 1][1] if i > 0 else 10**9
            right = segs[i + 1][0] - b if i < len(segs) - 1 else 10**9
            j = i - 1 if left <= right else i + 1
            lo, hi = sorted((i, j))
            segs[lo] = [segs[lo][0], segs[hi][1]]
            del segs[hi]
            changed = True
            break
    # fronteira entre dois corpos: coluna de menos tinta no espaço entre eles
    cuts = []
    for (a0, a1), (b0, b1) in zip(segs, segs[1:]):
        window = cols[a1 + 1:b0]
        if window.size == 0:
            cuts.append((a1 + b0) // 2)
            continue
        m = window.min()
        idx = np.flatnonzero(window == m)
        cuts.append(a1 + 1 + int(idx[len(idx) // 2]))
    ink_cols = np.flatnonzero(cols > 0)
    edges = [int(ink_cols[0])] + cuts + [int(ink_cols[-1]) + 1]
    return [(edges[i], edges[i + 1]) for i in range(len(edges) - 1)]


def components(mask: np.ndarray):
    """Componentes conectados (8 vizinhos). Retorna mapa de rótulos."""
    h, w = mask.shape
    labels = np.zeros((h, w), dtype=np.int32)
    n = 0
    for y, x in zip(*np.nonzero(mask)):
        if labels[y, x]:
            continue
        n += 1
        labels[y, x] = n
        q = deque([(y, x)])
        while q:
            cy, cx = q.popleft()
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    ny, nx = cy + dy, cx + dx
                    if 0 <= ny < h and 0 <= nx < w and mask[ny, nx] and not labels[ny, nx]:
                        labels[ny, nx] = n
                        q.append((ny, nx))
    return labels, n


def assign(mask: np.ndarray, slices: list) -> np.ndarray:
    """Para cada pixel, o índice do quadro. Pedaços soltos vão inteiros para o quadro onde estão."""
    h, w = mask.shape
    col_owner = np.zeros(w, dtype=np.int32)
    for i, (a, b) in enumerate(slices):
        col_owner[a:b] = i
    owner = np.broadcast_to(col_owner, (h, w)).copy()
    labels, n = components(mask)
    for k in range(1, n + 1):
        ys, xs = np.nonzero(labels == k)
        votes = np.bincount(col_owner[xs], minlength=len(slices))
        best = int(votes.argmax())
        if votes[best] >= 0.85 * len(xs):
            owner[ys, xs] = best
    return owner


def save_preview(frames: list, path: Path) -> None:
    fw = max(f.width for f in frames)
    fh = max(f.height for f in frames)
    out = []
    for f in frames:
        canvas = Image.new("RGBA", (fw, fh), PREVIEW_BG + (255,))
        canvas.alpha_composite(f, ((fw - f.width) // 2, fh - f.height))
        canvas = canvas.resize((fw * PREVIEW_SCALE, fh * PREVIEW_SCALE), Image.NEAREST)
        out.append(canvas.convert("RGB"))
    out[0].save(path, save_all=True, append_images=out[1:], duration=PREVIEW_MS, loop=0)


def extract_groups(src: Image.Image) -> list:
    """Uma lista por animação (linha da folha); cada quadro = {"img", "x", "y"} (posição na folha)."""
    img = np.array(src.convert("RGBA"))
    mask = ink_mask(img)
    groups = []
    for y0, y1 in runs(mask.any(axis=1), ROW_GAP):
        band = mask[y0:y1 + 1]
        slices = split_band(band.sum(axis=0))
        owner = assign(band, slices)
        frames = []
        for fi in range(len(slices)):
            sel = band & (owner == fi)
            ys, xs = np.nonzero(sel)
            if len(xs) == 0:
                continue
            fx0, fx1 = max(xs.min() - PAD, 0), min(xs.max() + PAD + 1, band.shape[1])
            fy0, fy1 = max(ys.min() - PAD, 0), min(ys.max() + PAD + 1, band.shape[0])
            frame = np.zeros((fy1 - fy0, fx1 - fx0, 4), dtype=np.uint8)
            region = sel[fy0:fy1, fx0:fx1]
            frame[region] = img[y0 + fy0:y0 + fy1, fx0:fx1][region]
            frames.append({"img": Image.fromarray(frame), "x": fx0, "y": y0 + fy0})
        # quadro fora da altura da linha (ex.: pose solta embaixo) vira animação própria
        main, loose = frames, []
        if len(frames) > 2:
            top = np.median([f["y"] for f in frames])
            bot = np.median([f["y"] + f["img"].height for f in frames])
            def inside(f):
                a, b = f["y"], f["y"] + f["img"].height
                return max(0, min(b, bot) - max(a, top)) / (b - a) >= 0.4
            main = [f for f in frames if inside(f)]
            loose = [f for f in frames if not inside(f)]
        groups.append(main)
        groups.extend([f] for f in loose)
    return groups


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("folha")
    ap.add_argument("saida")
    ap.add_argument("--debug", help="salva a folha com os cortes desenhados")
    args = ap.parse_args()

    src = Image.open(args.folha).convert("RGBA")
    out_dir = Path(args.saida)
    if out_dir.exists():
        shutil.rmtree(out_dir)
    out_dir.mkdir(parents=True)

    dbg = src.copy()
    draw = ImageDraw.Draw(dbg)
    index = []
    groups = extract_groups(src)
    for gi, frames in enumerate(groups, 1):
        row_dir = out_dir / f"linha_{gi:02d}"
        row_dir.mkdir()
        gx0 = min(f["x"] for f in frames)
        gy0 = min(f["y"] for f in frames)
        gx1 = max(f["x"] + f["img"].width for f in frames)
        gy1 = max(f["y"] + f["img"].height for f in frames)
        strip = Image.new("RGBA", (gx1 - gx0, gy1 - gy0), (0, 0, 0, 0))
        for n, f in enumerate(frames, 1):
            f["img"].save(row_dir / f"quadro_{n:02d}.png")
            strip.alpha_composite(f["img"], (f["x"] - gx0, f["y"] - gy0))
            draw.rectangle([f["x"], f["y"], f["x"] + f["img"].width - 1, f["y"] + f["img"].height - 1], outline=(255, 0, 0, 255))
        strip.save(row_dir / "tira.png")
        save_preview([f["img"] for f in frames], row_dir / "previa.gif")
        index.append(f"linha_{gi:02d}: {len(frames)} quadros (y {gy0}-{gy1 - 1})")
        print(index[-1])

    (out_dir / "_indice.txt").write_text("\n".join(index) + "\n", encoding="utf-8")
    if args.debug:
        dbg.resize((dbg.width * 2, dbg.height * 2), Image.NEAREST).save(args.debug)


if __name__ == "__main__":
    main()
