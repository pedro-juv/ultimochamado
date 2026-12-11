"""Prepara animações novas (soltas numa pasta) para testar no jogo, sem mexer em sprites/.

Aceita, dentro da pasta de teste:
  nome.gif                 uma animação (quadros e velocidade do GIF)
  nome/                    uma animação: PNGs em ordem de nome (1.png, 2.png... ou quadro_01.png...);
                           os PNGs podem estar numa subpasta (ex.: nome/frames/) e, se houver um GIF
                           na pasta com o mesmo número de quadros, o tempo de cada quadro vem dele
  nome.png                 folha de sprites: cada linha vira uma animação (nome_linha_01, ...);
                           se tiver um quadro só, vira uma animação de 1 quadro
Pastas e arquivos que começam com "_" são ignorados (o resultado vai para _resultado/).

Ordem dos quadros (opcional): _config.json na pasta, com o nome da animação e os quadros
(contando do 1, na ordem dos arquivos):
  {"idle": {"intro": [1, 2], "loop": [3, 4], "fps": 6, "fps_loop": 4}}
"intro" toca uma vez, depois só "loop" se repete. Sem "intro", "loop" vira a animação inteira.
"usar_como": "idle" faz uma animação de qualquer nome substituir a idle do jogo (tem prioridade
sobre a que só bate pelo nome).

Os desenhos não são alterados: só reduzidos para a escala do jogo (sem reduzir cores).

O NOME diz qual animação do jogo é substituída (veja ALIASES): idle/parado, correndo, pulo, queda,
esquiva/dash, dano, dano_aereo, morte, golpe_ctrl/atk1, golpe_alt/atk2, golpe_del/atk3, aereo/air.
Nomes que não batem com nenhuma entram só nas prévias.

Para cada animação o script tira o fundo (se não for transparente), desfaz ampliação "pixel
gordo" (2x, 3x...), reduz para a altura do personagem no jogo, alinha os pés na âncora do
protagonista e grava em _resultado/ no mesmo formato de sprites/protagonista/ (info.json + PNGs).
Também grava prévias (GIF ampliado 3x ao lado do quadro atual do jogo), comparativo.png e
relatorio.txt.

Uso:
  python tools/testar_animacoes.py [pasta] [--altura 58] [--escala 0.5] [--jogar]

  --jogar    abre o jogo usando as animações de _resultado/ no lugar das atuais
             (godot --path . -- --teste-sprites=<pasta>/_resultado)
"""

import argparse
import json
import math
import os
import re
import shutil
import subprocess
import sys
import unicodedata
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageSequence

sys.path.insert(0, str(Path(__file__).resolve().parent))
from fatiar_folha import extract_groups, ink_mask  # noqa: E402

ROOT = Path(__file__).resolve().parent.parent
GAME = ROOT / "sprites" / "protagonista"
DEFAULT_DIR = Path.home() / "Desktop" / "Previas inspiracao" / "testar_animacoes"
GODOT_CANDIDATES = [
    os.environ.get("GODOT", ""),
    r"C:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe",
    "godot",
]
PREVIEW_BG = (30, 30, 46)
ZOOM = 3

ALIASES = {
    "idle": ["idle", "parado", "respirando", "em_pe"],
    "run": ["run", "correndo", "corrida", "correr"],
    "jump": ["jump", "pulo", "pulando", "salto", "subida"],
    "fall": ["fall", "queda", "caindo"],
    "dash": ["dash", "esquiva", "investida", "rolamento"],
    "hurt": ["hurt", "dano", "tomando_dano", "hit"],
    "hurt_air": ["hurt_air", "dano_aereo", "hit_aereo"],
    "dead": ["dead", "morte", "morrendo", "morto"],
    "atk1": ["atk1", "ctrl", "golpe_ctrl", "golpe1", "golpe_1", "ataque1", "ataque_1"],
    "atk2": ["atk2", "alt", "golpe_alt", "golpe2", "golpe_2", "ataque2", "ataque_2"],
    "atk3": ["atk3", "del", "golpe_del", "golpe3", "golpe_3", "ataque3", "ataque_3"],
    "air": ["air", "aereo", "golpe_aereo", "ataque_aereo"],
}


def slug(name: str) -> str:
    s = unicodedata.normalize("NFKD", name).encode("ascii", "ignore").decode().lower()
    return re.sub(r"[^a-z0-9]+", "_", s).strip("_")


def game_name(name: str) -> str | None:
    s = slug(name)
    for game, names in ALIASES.items():
        if s in names:
            return game
    return None


def natural_key(p: Path):
    return [int(t) if t.isdigit() else t for t in re.split(r"(\d+)", p.stem.lower())]


# ------------------------------------------------------------------ leitura

def transparent(img: Image.Image) -> Image.Image:
    """Fundo liso (cor do canto) vira transparente; imagens já transparentes ficam como estão."""
    arr = np.array(img.convert("RGBA"))
    if arr[..., 3].min() < 128:
        arr[..., 3] = np.where(arr[..., 3] >= 128, 255, 0)
        return Image.fromarray(arr)
    arr[..., 3] = np.where(ink_mask(arr), 255, 0)
    return Image.fromarray(arr)


# tempo de cada quadro (ms), quando a origem traz (GIF); chave = nome da animação
DURATIONS: dict = {}


def gif_durations(path: Path) -> list:
    return [int(f.info.get("duration", 100) or 100) for f in ImageSequence.Iterator(Image.open(path))]


def read_gif(path: Path):
    frames = [transparent(f.convert("RGBA")) for f in ImageSequence.Iterator(Image.open(path))]
    ms = gif_durations(path)
    DURATIONS[path.stem] = ms
    fps = round(1000 / max(20, float(np.median(ms))))
    return [(path.stem, frames, fps, True, None)]


def read_dir(path: Path):
    pngs = sorted((p for p in path.iterdir() if p.suffix.lower() == ".png" and not p.name.startswith("_")),
                  key=natural_key)
    # pastas geradas pelos recortadores trazem tira.png/previa: usa só os quadros
    quadros = [p for p in pngs if p.stem.lower().startswith("quadro")]
    pngs = quadros or [p for p in pngs if p.stem.lower() not in ("tira", "folha", "folha_completa")]
    if not pngs:
        # quadros numa subpasta (ex.: nome/frames/*.png)
        subs = [d for d in path.iterdir() if d.is_dir() and not d.name.startswith("_")
                and any(p.suffix.lower() == ".png" for p in d.iterdir())]
        if len(subs) == 1:
            pngs = sorted((p for p in subs[0].iterdir() if p.suffix.lower() == ".png"), key=natural_key)
    gifs = [p for p in path.iterdir() if p.suffix.lower() == ".gif"]
    if not pngs:
        return read_gif(gifs[0]) if len(gifs) == 1 else []
    fps = None
    if len(gifs) == 1:
        ms = gif_durations(gifs[0])
        if len(ms) == len(pngs):   # mesmo número de quadros: usa o tempo de cada quadro do GIF
            DURATIONS[path.name] = ms
            fps = round(1000 / max(20, float(np.median(ms))))
    return [(path.name, [transparent(Image.open(p)) for p in pngs], fps, True, None)]


def read_sheet(path: Path):
    groups = extract_groups(Image.open(path).convert("RGBA"))
    groups = [g for g in groups if g]
    if len(groups) == 1:
        return [(path.stem, [transparent(f["img"]) for f in groups[0]], None, False, "folha:" + path.stem)]
    return [(f"{path.stem}_linha_{i + 1:02d}", [transparent(f["img"]) for f in g], None, False, "folha:" + path.stem)
            for i, g in enumerate(groups)]


def read_all(folder: Path):
    anims = []
    for p in sorted(folder.iterdir(), key=natural_key):
        if p.name.startswith(("_", ".")) or p.name.lower().startswith("leia"):
            continue
        if p.is_dir():
            anims += read_dir(p)
        elif p.suffix.lower() == ".gif":
            anims += read_gif(p)
        elif p.suffix.lower() == ".png":
            anims += read_sheet(p)
    return anims


# ------------------------------------------------------------------ medidas

def block_size(frames) -> int:
    """Detecta arte ampliada com "pixel gordo" (cada pixel vira um bloco k x k). Retorna k (1 = não)."""
    g = 0
    for f in frames[:4]:
        a = np.array(f)
        for arr in (a, a.transpose(1, 0, 2)):
            diff = np.any(arr[:, 1:] != arr[:, :-1], axis=2)
            for row in diff[:: max(1, arr.shape[0] // 64)]:
                idx = np.flatnonzero(row) + 1
                if idx.size:
                    g = math.gcd(g, int(np.gcd.reduce(np.diff(np.concatenate(([0], idx))))))
                if g == 1:
                    return 1
    return g if 2 <= g <= 8 else 1


def effect_mask(arr):
    r, g, b = arr[..., 0].astype(int), arr[..., 1].astype(int), arr[..., 2].astype(int)
    return (b >= 200) & (g >= 140)


def body(arr) -> np.ndarray:
    return (arr[..., 3] > 0) & ~effect_mask(arr)


def body_height(img: Image.Image) -> int:
    rows = np.flatnonzero(body(np.array(img)).sum(axis=1) >= 2)
    return int(rows.max() - rows.min() + 1) if rows.size else img.height


def body_anchor(img: Image.Image):
    """(x, y) dos pés: x = média entre centro da cabeça e centro dos pés; y = base do corpo."""
    arr = np.array(img)
    m = body(arr)
    rows = np.flatnonzero(m.sum(axis=1) >= 2)
    if rows.size == 0:
        return arr.shape[1] / 2, arr.shape[0] - 1
    top, bot = rows.min(), rows.max()
    h = bot - top + 1
    ys, xs = np.nonzero(m)
    head = xs[ys <= top + h * 0.25]
    feet = xs[ys >= bot - h * 0.12]
    return 0.5 * (head.mean() + feet.mean()), bot


def shrink(img: Image.Image, s: float) -> Image.Image:
    """Só reduz o tamanho (média dos pixels). Não mexe nas cores; a borda fica com contorno nítido."""
    if abs(s - 1.0) < 1e-6:
        return img
    small = img.resize((max(1, round(img.width * s)), max(1, round(img.height * s))), Image.BOX)
    arr = np.array(small)
    arr[..., 3] = np.where(arr[..., 3] >= 128, 255, 0)
    return Image.fromarray(arr)


# ------------------------------------------------------------------ prévias

def game_frames(info: dict, anim: str) -> list:
    if anim not in info["animacoes"]:
        return []
    return [Image.open(GAME / anim / f"{i}.png").convert("RGBA")
            for i in range(info["animacoes"][anim]["quadros"])]


def crop_box(frames) -> tuple:
    boxes = [f.getbbox() for f in frames if f.getbbox()]
    if not boxes:
        return (0, 0, 1, 1)
    return (min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes))


def save_preview(new: list, ref: Image.Image | None, fps: int, path: Path, info: dict) -> None:
    """GIF: quadro atual do jogo (parado, à esquerda) e a animação nova (à direita), mesma escala."""
    ax, ay = info["ancora"]
    box = crop_box(new + ([ref] if ref else []))
    x0, y0 = min(box[0], ax - 30) - 4, min(box[1], ay - 62) - 4
    x1, y1 = max(box[2], ax + 30) + 4, ay + 2
    w, h = x1 - x0, y1 - y0
    out = []
    for f in new:
        c = Image.new("RGBA", (w * 2 if ref else w, h), PREVIEW_BG + (255,))
        if ref:
            c.alpha_composite(ref.crop((x0, y0, x1, y1)), (0, 0))
        c.alpha_composite(f.crop((x0, y0, x1, y1)), (w if ref else 0, 0))
        d = ImageDraw.Draw(c)
        d.line([(0, ay - y0), (c.width, ay - y0)], fill=(255, 80, 80, 255))
        out.append(c.resize((c.width * ZOOM, c.height * ZOOM), Image.NEAREST).convert("RGB"))
    out[0].save(path, save_all=True, append_images=out[1:], duration=int(1000 / max(1, fps)), loop=0)


def save_sheet(rows: list, path: Path, info: dict) -> None:
    """comparativo.png: para cada animação, a linha do jogo (se houver) e a nova, na escala do jogo x2."""
    ax, ay = info["ancora"]
    all_frames = [f for _, cur, new in rows for f in cur + new]
    box = crop_box(all_frames)
    x0, y0, x1, y1 = box[0] - 2, box[1] - 2, box[2] + 2, ay + 2
    cw, ch = x1 - x0, y1 - y0
    cols = max(len(cur) + len(new) + 1 for _, cur, new in rows)
    lab = 70
    sheet = Image.new("RGBA", (lab + cols * cw, len(rows) * ch), PREVIEW_BG + (255,))
    d = ImageDraw.Draw(sheet)
    for r, (title, cur, new) in enumerate(rows):
        y = r * ch
        d.text((2, y + 2), title, fill=(255, 220, 80, 255))
        if cur:
            d.text((2, y + 14), "atual | nova", fill=(150, 150, 170, 255))
        for i, f in enumerate(cur):
            sheet.alpha_composite(f.crop((x0, y0, x1, y1)), (lab + i * cw, y))
        start = len(cur) + (1 if cur else 0)
        for i, f in enumerate(new):
            sheet.alpha_composite(f.crop((x0, y0, x1, y1)), (lab + (start + i) * cw, y))
        d.line([(lab, y + ay - y0), (sheet.width, y + ay - y0)], fill=(255, 80, 80, 140))
        d.line([(0, y + ch - 1), (sheet.width, y + ch - 1)], fill=(70, 70, 90, 255))
    sheet.resize((sheet.width * 2, sheet.height * 2), Image.NEAREST).save(path)


# ------------------------------------------------------------------ principal

def find_godot() -> str | None:
    for c in GODOT_CANDIDATES:
        if c and (Path(c).is_file() or shutil.which(c)):
            return c
    return None


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("pasta", nargs="?", type=Path, default=DEFAULT_DIR)
    ap.add_argument("--altura", type=int, default=58, help="altura do personagem em pé no jogo (px)")
    ap.add_argument("--escala", type=float, help="força a escala (ex.: 1 = já está no tamanho do jogo)")
    ap.add_argument("--jogar", action="store_true", help="abre o jogo com as animações novas")
    args = ap.parse_args()

    folder: Path = args.pasta
    if not folder.is_dir():
        sys.exit(f"pasta não encontrada: {folder}")
    info = json.loads((GAME / "info.json").read_text(encoding="utf-8"))
    W, H = info["tamanho"]
    AX, AY = info["ancora"]

    anims = read_all(folder)
    cfg_path = folder / "_config.json"
    config = {}
    if cfg_path.exists():
        config = {slug(k): v for k, v in json.loads(cfg_path.read_text(encoding="utf-8-sig")).items()}
    if not anims:
        sys.exit(f"nenhuma animação em {folder} (solte .gif, .png ou pastas com PNGs)")

    # animação do jogo que cada uma substitui: "usar_como" no _config.json tem prioridade sobre o nome
    explicit = {slug(n): config[slug(n)]["usar_como"] for n, *_ in anims if config.get(slug(n), {}).get("usar_como")}

    def target_of(name: str):
        if slug(name) in explicit:
            return explicit[slug(name)]
        t = game_name(name)
        return None if t in explicit.values() else t

    # desfaz "pixel gordo" e escolhe a escala: pela pose parada, se houver; senão pela mais alta
    prepared = []
    for name, frames, fps, shared, group in anims:
        k = block_size(frames)
        if k > 1:
            frames = [f.resize((f.width // k, f.height // k), Image.NEAREST) for f in frames]
        prepared.append((name, frames, fps, shared, k, group))
    # escala por grupo: animações com o mesmo tamanho de quadro vêm da mesma origem e dividem a
    # escala; a referência é a pose parada do grupo (se houver) ou o quadro mais alto do grupo
    def group_of(p):
        if p[5]:
            return p[5]   # linhas da mesma folha
        sizes = {f.size for f in p[1]}
        return sizes.pop() if len(sizes) == 1 and p[3] else ("solta", p[0])
    groups: dict = {}
    for p in prepared:
        groups.setdefault(group_of(p), []).append(p)
    scale_of = {}
    for members in groups.values():
        idle = [p for p in members if target_of(p[0]) == "idle"]
        ref_h = body_height(idle[0][1][0]) if idle else max(body_height(f) for p in members for f in p[1])
        sc = args.escala or args.altura / ref_h
        if not args.escala and abs(sc - 1.0) <= 0.15:   # já está (quase) no tamanho do jogo
            sc = 1.0
        for p in members:
            scale_of[p[0]] = (sc, ref_h, bool(idle))

    out = folder / "_resultado"
    if out.exists():
        shutil.rmtree(out)
    out.mkdir()
    result = {"ancora": [AX, AY], "tamanho": [W, H], "animacoes": {}}
    report = [f"Pasta: {folder}", f"Altura do personagem no jogo: {args.altura}px", ""]
    rows = []
    used = {target_of(p[0]) for p in prepared} - {None}   # nomes reservados para quem substitui
    done: set = set()
    for name, frames, fps, shared, k, _group in prepared:
        s, ref_h, by_idle = scale_of[name]
        target = target_of(name)
        key = target if target and target not in done else slug(name)
        if key != target and (key in ALIASES or key in used):
            key += "_previa"   # só prévia: não pode ter o nome de uma animação do jogo
        used.add(key)
        done.add(key)
        spec = info["animacoes"].get(target, {}) if target else {}
        fps = fps or spec.get("fps", 10)
        loop = spec.get("repete", True)
        warns = []
        # quadros do mesmo tamanho (GIF/pasta com canvas fixo): um alinhamento só, preserva o movimento
        same = shared and len({f.size for f in frames}) == 1
        if same:
            xs, ys = zip(*(body_anchor(f) for f in frames))
            fixed = (float(np.median(xs)), float(max(ys)))
        game = []
        for f in frames:
            fx, fy = fixed if same else body_anchor(f)
            small = shrink(f, s)
            px, py = AX - round(fx * s), AY - round(fy * s)
            canvas = Image.new("RGBA", (W, H))
            canvas.paste(small, (px, py), small)
            lost = int((np.array(small)[..., 3] > 0).sum()) - int((np.array(canvas)[..., 3] > 0).sum())
            if lost > 0:
                warns.append(f"{lost}px ficaram fora do quadro do jogo ({W}x{H})")
            game.append(canvas)
        # ordem dos quadros (_config.json): introdução que toca uma vez + trecho que se repete
        cfg = config.get(slug(name)) or config.get(key) or {}
        n_src = len(game)
        intro = [int(i) for i in cfg.get("intro", [])]
        loop_part = [int(i) for i in cfg.get("loop", [])]
        bad = [i for i in intro + loop_part if not 1 <= i <= n_src]
        if bad:
            sys.exit(f"_config.json: {name} tem {n_src} quadros; quadro(s) {bad} não existem")
        durs = DURATIONS.get(name)
        if loop_part:
            game = [game[i - 1] for i in intro + loop_part]
            durs = [durs[i - 1] for i in intro + loop_part] if durs else None
            loop = True
        fps = int(cfg.get("fps", fps))
        d = out / key
        d.mkdir()
        for i, g in enumerate(game):
            g.save(d / f"{i}.png")
        entry = {"fps": int(fps), "repete": bool(loop), "quadros": len(game), "escala": round(s, 4)}
        if durs and "fps" not in cfg:
            entry["duracoes_ms"] = durs   # tempo de cada quadro, como no GIF
        if intro and loop_part:
            entry["loop_desde"] = len(intro)
            entry["fps_loop"] = int(cfg.get("fps_loop", fps))
        result["animacoes"][key] = entry
        cur = game_frames(info, target) if target else []
        seq = game + (game[len(intro):] * 2 if intro and loop_part else [])   # prévia: intro + loop 3x
        save_preview(seq, cur[0] if cur else None, fps, out / f"previa_{key}.gif", info)
        rows.append((key, cur, game))
        feet = [ (np.flatnonzero((np.array(g)[..., 3] > 0).any(axis=1)).max() if g.getbbox() else AY) for g in game]
        if not same and max(feet) - min(feet) > 2:
            warns.append("pés em alturas diferentes entre quadros")
        line = f"{name}: {len(frames)} quadros, " + (f"tempos do GIF {durs} ms" if durs and "fps" not in cfg else f"{fps} fps")
        if loop_part:
            line += f" (ordem: {'intro ' + str(intro) + ', ' if intro else ''}loop {loop_part})"
        if target and key == target:
            line += f" -> substitui '{target}' no jogo"
        elif game_name(name):
            line += f" -> só prévia ('{game_name(name)}' do jogo está com outra animação, por \"usar_como\")"
        else:
            line += " -> só prévia (nome não é de animação do jogo)"
        line += f"\n    escala {s:.3f}" + (" (pela pose parada)" if by_idle else f" (estimada: maior altura {ref_h}px; se ficar errada, use --escala)")
        if k > 1:
            line += f"; arte ampliada {k}x desfeita"
        report.append(line)
        report += [f"    aviso: {w}" for w in dict.fromkeys(warns)]
    (out / "info.json").write_text(json.dumps(result, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    save_sheet(rows, out / "comparativo.png", info)
    (out / "relatorio.txt").write_text("\n".join(report) + "\n", encoding="utf-8")
    print("\n".join(report))
    print(f"\nresultado em {out}")

    if args.jogar:
        godot = find_godot()
        if not godot:
            sys.exit("Godot não encontrado: defina a variável GODOT com o caminho do executável.")
        subprocess.Popen([godot, "--path", str(ROOT), "--", f"--teste-sprites={out}"])


if __name__ == "__main__":
    main()
