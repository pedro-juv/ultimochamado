# Sprites do jogo

Esta pasta é a arte do jogo em PNG. Cada arquivo aqui substitui o desenho que antes era feito por código
(`scripts/gfx/`). Se um arquivo não existir, o jogo usa o desenho procedural de sempre, então dá para ir
trocando peça por peça.

## Como está organizado

| Pasta | O que é | Formato |
|---|---|---|
| `protagonista/<anim>/` | O técnico novo, usado no jogo (idle, run, jump, fall, dash, hurt, hurt_air, dead, atk1, atk2, atk3, air) + `info.json` (âncora, fps) | `0.png`, `1.png`, ... |
| `hero/<anim>/` | O técnico antigo (só com `NEW_ART = false` em `hero.gd`) | `0.png`, `1.png`, ... |
| `printer/<anim>/` | Impressora comum (idle, walk, shoot, hurt) | `0.png`, `1.png`, ... |
| `boss/<anim>/` | Chefe MX-9000 (idle, attack, charge, stun) | `0.png`, `1.png`, ... |
| `paper/paper.png` | Folha de papel atirada pela impressora | arquivo único |
| `paper/paper_friendly.png` | Folha rebatida pelo técnico (ciano) | arquivo único |
| `world/city.png` | Cidade ao fundo (640×360) | arquivo único |
| `world/wall.png` | Parede do escritório com janelões (640×360) | arquivo único |
| `world/tile_<tipo>_<esq><dir>.png` | Blocos do cenário (`top`, `under`, `fill`; `esq`/`dir` = 1 se a borda está aberta) | 24×24 |
| `world/desk_<esq><dir>.png` | Mesa de escritório (`1` nas pontas) | 24×9 |
| `world/prop_<nome>.png` | Objetos: monitor, plant, cooler, cabinet, rack, coffee, chair, bin, lamp, lamp_short, light_cone | arquivo único |

## Como adicionar ou trocar um sprite

1. Crie o PNG no tamanho certo (veja a tabela acima; o tamanho do quadro precisa bater com o original).
2. Coloque na pasta certa com o nome certo.
3. Reabra o jogo (o Godot importa os PNGs novos ao abrir o projeto).

Regras para animações:

- Os quadros são lidos na ordem `0.png`, `1.png`, `2.png`... sem pular números.
- Se a pasta da animação tiver `0.png`, ela **substitui toda** a animação do código. Para voltar ao
  desenho procedural, apague a pasta da animação.
- Quadros novos podem ter quantidade diferente da original. Só mantenha o **tamanho do canvas**: o
  protagonista novo (`protagonista/`) usa canvas 130×66 com os pés no ponto (65, 64); impressora 48×39;
  chefe 120×96; papel 16×13. A pasta `hero/` é o herói antigo (48×40), usado só com `NEW_ART = false`.
- Peças de cenário com nome de tipo (ex.: `tile_top_01.png`) valem para todos os blocos daquele tipo.

Uma folha nova só com as animações que você quer trocar é suficiente. O que não tiver pasta continua
sendo gerado pelo código.

## Regenerar a partir do código

```powershell
godot --headless --path . -s res://tools/export_sprites.gd
```

Isso **sobrescreve** os PNGs desta pasta com a arte procedural atual. Só rode se quiser voltar ao ponto de partida.

## Exportar o jogo

Os PNGs são carregados em tempo de execução pelo nome do arquivo. No preset de exportação, inclua
`sprites/*` nos recursos (ou exporte todos os recursos), senão o build não leva essas imagens.

## Arquivos de código

- `scripts/core/sprite_lib.gd`: lê os PNGs desta pasta (`SpriteLib`).
- `scripts/gfx/*.gd`: desenho procedural de cada peça, usado como fallback.
- `tools/export_sprites.gd`: exporta a arte atual para esta pasta.

## Protagonista novo

Os quadros de `protagonista/` saem de uma folha em alta resolução, recortada com
`tools/recortar_por_regioes.py` e reduzida com:

```powershell
python tools/montar_heroi_jogo.py <pasta_dos_quadros_recortados> --altura 58
```

`--altura` é a altura do personagem em pé no jogo, em pixels. O script regrava `protagonista/` e o `info.json`.
