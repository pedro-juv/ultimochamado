# Sprites do jogo

Esta pasta é a arte do jogo em PNG. Cada arquivo aqui substitui o desenho que antes era feito por código
(`scripts/gfx/`). Se um arquivo não existir, o jogo usa o desenho procedural de sempre, então dá para ir
trocando peça por peça.

## Como está organizado

| Pasta | O que é | Formato |
|---|---|---|
| `protagonista/<anim>/` | O técnico (idle, run, jump, fall, dash, hurt, hurt_air, dead, atk1, atk2, atk3, air, crouch) + `info.json` (âncora, fps) | `0.png`, `1.png`, ... |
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
  protagonista (`protagonista/`) usa o canvas e a âncora do `info.json` (hoje 264×83, pés em (132, 81));
  impressora 48×39; chefe 120×96; papel 16×13. O protagonista não tem desenho por código: sem os PNGs, o jogo não abre.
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
- `scripts/gfx/protagonist_art.gd`: monta as animações do protagonista a partir de `protagonista/info.json`.
- `scripts/gfx/*_art.gd` (impressora, chefe, cenário): desenho procedural, usado como fallback.
- `tools/export_sprites.gd`: exporta a arte atual para esta pasta.

## Protagonista

Os quadros de `protagonista/` saem da folha **v4** em alta resolução (fica fora do repositório, em
`Previas inspiracao\folhas_e_recortes\protagonista_v4` na Área de Trabalho), recortada com
`tools/recortar_por_regioes.py` e reduzida com:

```powershell
python tools/montar_heroi_jogo.py "$HOME\Desktop\Previas inspiracao\folhas_e_recortes\protagonista_v4" --altura 58
```

`--altura` é a altura do personagem em pé no jogo, em pixels. O script regrava `protagonista/` e o `info.json`.

O jogo lê só os PNGs e o `info.json` desta pasta; o script acima é uma ferramenta para quando a folha
mudar, não precisa rodar para jogar. As exceções são a `idle` e a `crouch`: a `idle` veio pronta do teste de
animações (pack `new_idle`, 7 quadros com os tempos do GIF em `duracoes_ms`) e a `crouch` também veio pronta
(6 quadros: 0-2 tocam uma vez e 3-5 repetem a 240 ms cada; é tocada quando o herói segura baixo no chão).
O script mantém as animações da lista `PRONTAS` (`idle` e `crouch`) como estão ao regravar o resto.

No `info.json`, uma animação com `"loop_desde": N` (e opcionalmente `"fps_loop"`) toca os quadros `0..N-1` uma vez
e depois repete só os quadros de `N` em diante (ex.: a idle levanta a mão e fica alternando com a mão na cintura).
`"duracoes_ms": [...]` dá o tempo de cada quadro em milissegundos (no lugar do `fps`).

Qual quadro da folha vai para cada animação do jogo está em `MAP`, no começo do script; quadros com recorte
ruim na folha ficam de fora ou têm áreas apagadas (`ERASE`). Depois de trocar os quadros dos golpes, confira as
caixas de acerto (`ATTACKS` em `scripts/actors/hero.gd`).

## Testar animações novas sem mexer nesta pasta

Solte GIFs, pastas de quadros ou folhas em `Previas inspiracao\testar_animacoes` (Área de Trabalho) e rode
`_TESTAR NO JOGO.cmd` ali dentro, ou:

```powershell
python tools/testar_animacoes.py "<pasta>" --jogar
```

Um `_config.json` na pasta escolhe a ordem dos quadros e o trecho que se repete
(`{"idle": {"intro": [1, 2], "loop": [3, 4]}}`). O script reduz e alinha tudo no canvas do protagonista, grava `_resultado/` (PNGs + `info.json` + prévias +
relatório) e abre o jogo com `-- --teste-sprites=<pasta>/_resultado`, que troca só as animações presentes lá.
