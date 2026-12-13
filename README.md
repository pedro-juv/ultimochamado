# CTRL+ALT+DEL — protótipo 0.1

Plataforma de ação (run & gun) com tema de TI, feito em **Godot 4.7** (renderizador Compatibility).
Você é um técnico de jaleco azul, camiseta preta, calça bege e franjinha. Ainda não tem armas:
resolve tudo **na base do notebook**.

![Golpe DEL](docs/screens/05_golpe_del.png)

| | |
|---|---|
| ![Menu principal](docs/screens/01_titulo.png) | ![Pausa](docs/screens/17_pausa.png) |
| ![Esquiva](docs/screens/07_esquiva.png) | ![Chefe](docs/screens/10_chefe_luta.png) |
| ![Opções](docs/screens/16_opcoes.png) | ![Relatório](docs/screens/15_relatorio.png) |
| ![Placar](docs/screens/18_placar.png) | |

## Fase 1: "Chamado #0001: a impressora possuída"

1. Escritório à noite: desligue as **4 impressoras possuídas** (uma delas é atiradora, em cima dos arquivos).
2. Sala do servidor: **segure E** no rack vermelho para reiniciar o servidor de impressão.
3. A porta da **sala de impressão** abre e a arena tranca: chefe **MULTIFUNCIONAL MX-9000**.
4. No fim aparece o relatório do chamado, com tempo, maior combo, papéis rebatidos, telas azuis e nota (S/A/B/C).
   Se o resultado ficar entre os 10 melhores, ele entra no **placar** da fase.

As máquinas de café são checkpoints e recarregam a bateria. Se a bateria zerar, aparece a tela azul e você volta ao último café.

## Controles

| Ação | Teclado | Controle |
|---|---|---|
| Mover | A/D ou setas | analógico / D-pad |
| Pular (segure para ir mais alto) | Espaço, W, ↑ ou K | A |
| Descer da mesa | ↓ + pulo | ↓ + A |
| Golpe de notebook | J ou clique esquerdo | X |
| Esquiva (invencível) | Shift, L ou clique direito | RB / B |
| Interagir | E | Y |
| Pausa (menu) | Esc ou P | Start |
| Menus: escolher / confirmar / voltar | setas ou W/S, Enter, Esc (o mouse também funciona) | D-pad, A, B |

No menu principal: **Atender o chamado**, **Placar**, **Controles**, **Opções** e **Sair**. Na pausa: **Continuar**, **Reiniciar chamado**, **Controles**, **Opções** e **Menu principal**. Em Opções dá para ajustar o volume da música e dos efeitos, desligar o tremor e o flash de tela e alternar a tela cheia; as escolhas ficam salvas em `user://opcoes.cfg`.

O **Placar** mostra os 10 melhores resultados de cada fase, ordenados pela nota (S > A > B > C) e, no empate, pelo menor tempo, com combo, papéis rebatidos, telas azuis e data. A partida que acabou de entrar aparece destacada. Fica salvo em `user://placar.json`; para uma fase nova, basta acrescentá-la em `Scoreboard.PHASES` (aí A/D troca de fase no placar).

## O notebook (cada golpe tem animação, som, rastro e peso próprios)

No chão o técnico fica plantado enquanto golpeia: só o DEL dá um passinho curto para a frente.

- **CTRL** (1º golpe): pancada lateral com o notebook fechado. Tem a área de acerto mais generosa, pensada para rebater papel (pega até o que já está encostando no técnico).
- **ALT** (2º golpe): gancho para cima; a tampa abre (a tela acende) e fecha com tudo.
- **DEL** (3º golpe): golpe de cima para baixo com as duas mãos, com um avanço sutil. O notebook abre no impacto, as teclas voam e sai uma onda no chão. Dá 2 de dano.
- **No ar**: giro de 360° com a tampa entreaberta (dá um pulinho extra uma vez por salto).
- **Rebater**: qualquer golpe que acerte uma folha de papel a manda de volta, em ciano, para a impressora mais próxima (3 de dano).
- Para dar um golpe direto da esquiva, aperte J durante o dash.

## Chefe: MX-9000

- **Atolamento!**: leque de folhas (dá para rebater algumas).
- **Toner vazando!**: gotas caem do teto onde piscam marcas vermelhas e deixam poças.
- **Alimentação manual!**: investida. Esquive por dentro; quando ela bate na parede fica atordoada e leva **dano em dobro**.
- **Imprimindo reforços**: solta impressoras pequenas.
- Abaixo de 50% entra no **MODO FRENTE E VERSO** e fica mais rápida e agressiva.

## Estilo

Pixel art em 640×360 com escala inteira (blocos de 24 px, na escala do protagonista novo). Os sprites estão em PNG na pasta `sprites/` (veja [sprites/LEIA-ME.md](sprites/LEIA-ME.md) para trocar ou criar arte). Quando um PNG não existe, o jogo usa o desenho gerado por código, que também cuida da fonte 5×7 com acentos, dos efeitos sonoros e das duas músicas synthwave.
O impacto é feito com hit-stop, tremor de tela, aberração cromática, scanlines e vinheta, rastros de golpe e imagens residuais na esquiva.
A referência de clima é a de jogos de ação neon noturnos; a arte e o design são próprios.

## Estrutura

```
project.godot            configuração (640x360, pixel perfeito, autoloads Game e Sfx)
scenes/main.tscn         cena principal (menu principal > fase com menu de pausa > relatório)
scripts/core/            Game (estado, missão, impacto, controles, opções), Scoreboard (placar por fase), Sfx + Synth (áudio), fonte, paleta, canvas de pixel, SpriteLib (lê os PNGs)
scripts/gfx/             protagonista (lê sprites/protagonista) e arte procedural de fallback: impressoras/chefe, cenário
sprites/                 arte em PNG por personagem/peça (LEIA-ME.md explica como adicionar)
scripts/actors/          Hero, PrinterEnemy, PaperShot, PrinterBoss, InkDrop
scripts/level/level.gd   montagem da fase, câmera, checkpoints, servidor, porta e arena
scripts/ui/hud.gd        HUD, faixas de título, barra do chefe, tela azul
scripts/ui/pixel_menu.gd lista de opções dos menus (teclado, controle e mouse)
scripts/fx/              partículas, estrelas de impacto, textos de impacto
shaders/                 pós-processamento CRT e flash de dano
tests/                   testes automáticos
tools/                   capturas de tela, exportação de sprites, montagem do protagonista e teste de animações (Python)
docs/                    capturas de tela (screens/)
```

## Rodar e testar

Requer **Godot 4.7** (versão padrão, sem .NET). Abra a pasta no Godot e aperte F5, ou rode pelo terminal
na pasta do projeto (troque `godot` pelo caminho do seu executável):

```powershell
godot --path .
```

Testes automáticos (71 verificações: arte, áudio, combo, golpe aéreo, esquiva, rebater papel, servidor, porta, morte e renascimento, chefe, placar, menu principal, opções e pausa). Os testes usam arquivos próprios e não mexem no seu placar nem nas suas opções.
No Windows use o executável `_console.exe` para ver a saída:

```powershell
godot --headless --path . res://tests/test_runner.tscn
```

Capturas de tela do README (abre uma janela e joga sozinho por ~40 s, inclusive menu, opções, pausa e placar): `res://tools/shots.tscn`.
Exportar a arte procedural atual para `sprites/` (sobrescreve os PNGs): `-s res://tools/export_sprites.gd`.

### Arte do protagonista e testes de animação

As ferramentas em Python precisam de `numpy` e `Pillow` (`pip install numpy pillow`).
As folhas de referência ficam fora do repositório, na pasta `Previas inspiracao` da Área de Trabalho.

- `tools/montar_heroi_jogo.py`: gera `sprites/protagonista/` a partir dos quadros recortados da folha.
- `tools/recortar_por_regioes.py` e `tools/fatiar_folha.py`: recortam folhas de sprites em quadros.
- `tools/testar_animacoes.py`: prepara animações soltas numa pasta e abre o jogo com elas, sem mexer em `sprites/`.
  Detalhes em [sprites/LEIA-ME.md](sprites/LEIA-ME.md).

## Próximos passos sugeridos

- Fases 2 e 3 (ex.: data center superaquecido, rede Wi-Fi assombrada) com chefes novos.
- Primeiras "armas" de TI desbloqueáveis (cabo de rede como chicote, pendrive arremessável).
- Arte final à mão por cima das poses procedurais e mais quadros de animação.
- Remapear teclas no menu de opções.
