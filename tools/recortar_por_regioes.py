"""Recorta uma folha de sprites com layout livre (várias animações por faixa, rótulos, efeitos),
guiado por um arquivo de layout JSON. Mantém a resolução original da folha.

Layout (JSON):
  fundo        cor de fundo [r, g, b] (vira transparente)
  limiar       diferença mínima de cor para contar como desenho (soma |dr|+|dg|+|db|)
  personagem   {nome: {caixa: [x0, y0, x1, y1], quadros: N, fps: F}}  -> animações do personagem
               (o nome "referencia" vira só um arquivo referencia.png)
  efeitos      {caixa: [...], nomes: [...], cortes: [x, ...] (opcional)}  -> um PNG por efeito, recorte justo
  outros       {caixa: [...], nomes: [...]}
  apagar       [[x0, y0, x1, y1], ...]          -> áreas ignoradas (rótulos, linhas)

Todas as animações do personagem usam o MESMO canvas, com os pés sempre no mesmo ponto (âncora),
então dá para usar um único offset no jogo.

Uso:
  python tools/recortar_por_regioes.py folha.png layout.json saida
"""

import argparse
import json
import math
import shutil
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont

PREVIEW_BG = (27, 27, 45, 255)


def split_columns(mask, n):
    """Divide a caixa em n faixas de colunas: corta nos maiores vãos; se faltar vão, corta no vale."""
    cols = mask.sum(axis=0)
    segs, start = [], None
    for x, c in enumerate(cols):
        if c and start is None:
            start = x
        elif not c and start is not None:
            segs.append([start, x - 1])
            start = None
    if start is not None:
        segs.append([start, len(cols) - 1])
    while len(segs) > n:  # junta pelo menor vão (faíscas, pontas soltas)
        gaps = [segs[i + 1][0] - segs[i][1] for i in range(len(segs) - 1)]
        i = int(np.argmin(gaps))
        segs[i] = [segs[i][0], segs[i + 1][1]]
        del segs[i + 1]
    while len(segs) < n:  # peças encostadas: corta a mais larga no ponto de menos tinta
        i = max(range(len(segs)), key=lambda k: segs[k][1] - segs[k][0])
        a, b = segs[i]
        lo, hi = a + (b - a) // 5, b - (b - a) // 5
        cut = lo + int(np.argmin(cols[lo:hi + 1]))
        segs[i:i + 1] = [[a, cut], [cut + 1, b]]
    return segs


def crop(rgb, mask, x0, y0, x1, y1):
    """Recorte justo (RGBA) da região, com o que não é desenho transparente."""
    sub = mask[y0:y1, x0:x1]
    ys, xs = np.nonzero(sub)
    bx0, bx1, by0, by1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    m = sub[by0:by1, bx0:bx1]
    out = np.zeros((by1 - by0, bx1 - bx0, 4), dtype=np.uint8)
    out[..., :3] = rgb[y0 + by0:y0 + by1, x0 + bx0:x0 + bx1]
    out[..., 3] = np.where(m, 255, 0)
    return Image.fromarray(out), x0 + bx0, y0 + by0


def effect_mask(arr):
    """Pixels de efeito (azul claro/ciano brilhante), para não atrapalhar o alinhamento do corpo."""
    r, g, b = arr[..., 0].astype(int), arr[..., 1].astype(int), arr[..., 2].astype(int)
    return (b >= 200) & (g >= 140)


def body_anchor(img):
    """(x, y) dos pés: x = média entre centro da cabeça e centro dos pés; y = base do corpo."""
    arr = np.array(img)
    body = (arr[..., 3] > 0) & ~effect_mask(arr)
    rows = np.flatnonzero(body.sum(axis=1) >= 2)
    if rows.size == 0:  # quadro só com efeito (rastro, poeira): âncora no centro da base
        return arr.shape[1] / 2, arr.shape[0] - 1
    top, bot = rows.min(), rows.max()
    h = bot - top + 1
    ys, xs = np.nonzero(body)
    head = xs[ys <= top + h * 0.25]
    feet = xs[ys >= bot - h * 0.12]
    return 0.5 * (head.mean() + feet.mean()), bot


def save_gif(frames, fps, path, scale=2):
    out = []
    for f in frames:
        c = Image.new("RGBA", f.size, PREVIEW_BG)
        c.alpha_composite(f)
        out.append(c.resize((f.width * scale, f.height * scale), Image.NEAREST).convert("RGB"))
    out[0].save(path, save_all=True, append_images=out[1:], duration=int(1000 / fps), loop=0)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("folha")
    ap.add_argument("layout")
    ap.add_argument("saida")
    ap.add_argument("--debug", help="salva a folha com os recortes desenhados")
    args = ap.parse_args()

    L = json.loads(Path(args.layout).read_text(encoding="utf-8"))
    sheet = Image.open(args.folha).convert("RGB")
    rgb = np.array(sheet)
    diff = np.abs(rgb.astype(int) - np.array(L["fundo"])).sum(axis=2)
    mask = diff > L.get("limiar", 24)
    for x0, y0, x1, y1 in L.get("apagar", []):
        mask[y0:y1, x0:x1] = False

    out = Path(args.saida)
    out.mkdir(parents=True, exist_ok=True)
    dbg = sheet.copy()
    draw = ImageDraw.Draw(dbg)

    # ---------------- personagem: recorta tudo antes para achar um canvas comum
    anims = {}
    for name, spec in L["personagem"].items():
        x0, y0, x1, y1 = spec["caixa"]
        segs = split_columns(mask[y0:y1, x0:x1], spec["quadros"])
        frames = []
        for a, b in segs:
            img, fx, fy = crop(rgb, mask, x0 + a, y0, x0 + b + 1, y1)
            frames.append(img)
            draw.rectangle([fx, fy, fx + img.width - 1, fy + img.height - 1], outline=(255, 0, 0))
        anims[name] = (frames, spec.get("fps", 8))

    if "referencia" in anims:
        anims.pop("referencia")[0][0].save(out / "referencia.png")

    left = right = up = down = 0
    anchors = {}
    for name, (frames, _) in anims.items():
        for i, f in enumerate(frames):
            ax, ay = body_anchor(f)
            anchors[(name, i)] = (ax, ay)
            left, right = max(left, ax), max(right, f.width - ax)
            up, down = max(up, ay), max(down, f.height - 1 - ay)
    m = 2
    W = int(math.ceil(left) + math.ceil(right)) + 2 * m
    H = int(up + down) + 1 + 2 * m
    W += W % 2
    H += H % 2
    AX, AY = int(math.ceil(left)) + m, int(up) + m

    rows = []
    for name, (frames, fps) in anims.items():
        d = out / name
        if d.exists():
            shutil.rmtree(d)
        d.mkdir()
        finals = []
        for i, f in enumerate(frames):
            ax, ay = anchors[(name, i)]
            c = Image.new("RGBA", (W, H))
            c.alpha_composite(f, (int(round(AX - ax)), AY - ay))
            c.save(d / f"quadro_{i + 1:02d}.png")
            finals.append(c)
        strip = Image.new("RGBA", (W * len(finals), H))
        for i, c in enumerate(finals):
            strip.alpha_composite(c, (i * W, 0))
        strip.save(d / "tira.png")
        save_gif(finals, fps, d / "previa.gif")
        rows.append((name, finals, fps))
        print(f"{name}: {len(finals)} quadros")

    # ---------------- efeitos e outros: recorte justo, um arquivo por peça
    for group in ("efeitos", "outros"):
        if group not in L:
            continue
        spec = L[group]
        x0, y0, x1, y1 = spec["caixa"]
        if "cortes" in spec:  # posições x (na folha) onde separar peças que se encostam
            edges = [x0] + spec["cortes"] + [x1]
            segs = [[a - x0, b - x0 - 1] for a, b in zip(edges, edges[1:])]
        else:
            segs = split_columns(mask[y0:y1, x0:x1], len(spec["nomes"]))
        d = out / group
        if d.exists():
            shutil.rmtree(d)
        d.mkdir()
        for nm, (a, b) in zip(spec["nomes"], segs):
            img, fx, fy = crop(rgb, mask, x0 + a, y0, x0 + b + 1, y1)
            img.save(d / f"{nm}.png")
            draw.rectangle([fx, fy, fx + img.width - 1, fy + img.height - 1], outline=(0, 255, 0))
        print(f"{group}: {len(segs)} peças")

    # ---------------- visão geral e índice
    label_w, gap = 110, 4
    cols = max(len(r[1]) for r in rows)
    over = Image.new("RGBA", (label_w + cols * (W + gap), len(rows) * (H + gap)), PREVIEW_BG)
    od = ImageDraw.Draw(over)
    font = ImageFont.load_default()
    for r, (name, imgs, fps) in enumerate(rows):
        y = r * (H + gap)
        od.text((6, y + H // 2 - 10), name, fill=(242, 240, 255), font=font)
        od.text((6, y + H // 2 + 2), f"{len(imgs)} q, {fps} fps", fill=(141, 138, 168), font=font)
        for i, im in enumerate(imgs):
            over.alpha_composite(im, (label_w + i * (W + gap), y))
    over.save(out / "folha_completa.png")
    info = [f"canvas de cada quadro: {W}x{H} px", f"ancora (pes): x={AX}, y={AY}", ""]
    info += [f"{n}: {len(f)} quadros, {fps} fps" for n, f, fps in rows]
    (out / "_indice.txt").write_text("\n".join(info) + "\n", encoding="utf-8")
    print("\n".join(info[:2]))
    if args.debug:
        dbg.save(args.debug)


if __name__ == "__main__":
    main()
