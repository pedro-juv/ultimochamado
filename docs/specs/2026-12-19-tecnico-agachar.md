# Especificação: O Técnico agacha (animação crouch)

## Objetivo
Dar ao herói O Técnico uma pose de agachar: no chão, segurando "baixo" sem direção horizontal, ele para e
toca a animação `crouch` (6 quadros vindos de `G:\Meu Drive\Banco de Dados\ULTIMO CHAMADO\TESTE\crouch`).
Os quadros 0..2 tocam uma vez e os quadros 3..5 ficam em loop. A mudança é só visual e de movimento: a
hitbox continua a mesma e não entra nenhum golpe novo. Os PNGs entram em `sprites/protagonista/crouch/`
e ficam protegidos contra a regeração do `tools/montar_heroi_jogo.py`.

## Fora do escopo
- Mudar a caixa de colisão ou de dano do herói ao agachar. Agachado, ele continua levando papel na mesma altura.
- Golpes agachados (ex.: chute baixo), deslizar agachado ou andar agachado.
- Animação de levantar (transição crouch → idle). Ao soltar, ele volta direto para a `idle`.
- Alterar `tools/testar_animacoes.py` (ex.: criar alias "crouch"/"agachar" em `ALIASES`). Veja "Decisões".
- Alterar `README.md` (tabela de controles), a tela de controles do menu e as placas da fase.
- Qualquer alteração na pasta `G:\Meu Drive\Banco de Dados\ULTIMO CHAMADO\TESTE` (é **somente leitura**).
- Mudar o comportamento de descer da mesa (baixo + pulo), que já existe.

## Suposições
- Os 6 PNGs da pasta TESTE já estão em 264x83 com os pés na âncora (132, 81), iguais ao canvas do `info.json`. Foi o que o Critic informou. O Coder **confere antes de copiar** (CA-01). Se o tamanho for outro, ele para e avisa, sem redimensionar.
- Quando `duracoes_ms` tem o mesmo número de itens que os quadros (6), `ProtagonistArt._set_anim` usa velocidade 100 e duração `ms/10` por quadro nas duas partes (`crouch` e `crouch_loop`), e ignora `fps`/`fps_loop`. Confirmei isso em `scripts/gfx/protagonist_art.gd` (linhas 53-69). Por isso `duracoes_ms` tem **6 itens, um por quadro da animação inteira**, e não um por parte. `fps: 10` fica só como valor de reserva.
- Com `loop_desde: 3` e `repete: true`, a parte `crouch` (quadros 0..2) fica com loop desligado e a `crouch_loop` (quadros 3..5) com loop ligado. Isso também é comportamento que já existe (linhas 61 e 67).
- O eixo horizontal é lido por `Hero._axis()` (`Input.get_axis("left","right")`, que devolve 0 com `input_enabled == false`). "Baixo" é a ação `down` (S, seta para baixo, D-pad baixo e analógico esquerdo Y+ com deadzone 0.4, definidos em `scripts/core/game.gd` linha 180), lida com `_held("down")`.
- Os PNGs do jogo são carregados com `load()` (`SpriteLib`) e os `.png.import` estão versionados (ex.: `sprites/protagonista/idle/0.png.import`). Os quadros novos precisam ser importados pelo Godot e os `.import` gerados entram no commit.

## Arquivos
| Arquivo | Ação | O que muda |
|---|---|---|
| `sprites/protagonista/crouch/0.png` … `5.png` | criar | Cópias com os **mesmos bytes** de `G:\...\TESTE\crouch\0.png` … `5.png`. |
| `sprites/protagonista/crouch/0.png.import` … `5.png.import` | criar (gerado) | Gerados pelo import do Godot (comando em "Plano de testes"). Não escrever à mão. |
| `sprites/protagonista/info.json` | alterar | Nova entrada `"crouch"` em `animacoes` (formato em "Interfaces e dados"). O resto fica igual. |
| `tools/montar_heroi_jogo.py` | alterar | `PRONTAS = ["idle", "crouch"]` e o comentário das linhas 32-33 passa a citar a crouch (veio pronta da pasta TESTE/crouch). Mais nada muda. |
| `sprites/LEIA-ME.md` | alterar | Linha 11: incluir `crouch` na lista de animações do protagonista. Seção "Protagonista" (linhas 73-79): dizer que a `crouch` também veio pronta (6 quadros, 0-2 uma vez e 3-5 em loop a 240 ms, tocada quando o herói segura baixo no chão) e que `PRONTAS` mantém `idle` e `crouch`. |
| `scripts/actors/hero.gd` | alterar | Estado de agachado em `S.NORMAL` (regras 4-12) e escolha da animação `crouch` em `_animate()` (regras 13-15). Pode ganhar uma linha no comentário do topo da classe. |
| `tests/test_runner.gd` | alterar | Testes novos de arte e de agachar (ver "Plano de testes"). |

Nenhum outro arquivo muda. `scripts/gfx/protagonist_art.gd` **não** precisa mudar.

## Comportamento e regras
1. A animação `crouch` tem 6 quadros. O `ProtagonistArt` a divide em `crouch` (quadros 0,1,2, durações 100/80/80 ms, sem loop) e `crouch_loop` (quadros 3,4,5, 240 ms cada, com loop).
2. Os 6 PNGs em `sprites/protagonista/crouch/` têm o mesmo hash SHA-256 dos arquivos de origem.
3. Rodar de novo `tools/montar_heroi_jogo.py` preserva a pasta `crouch/` e a entrada `crouch` do `info.json`, do mesmo jeito que já preserva a `idle`.
4. O herói tem a propriedade pública `crouching: bool` (começa em `false`). Ela é lida pelos testes e por `_animate()`.
5. Em todo quadro de física com `state == S.NORMAL`, vale `crouching = is_on_floor() (o mesmo on_floor que _normal_process já calcula) AND _held("down") AND absf(_axis()) < 0.2`.
6. Em todo quadro de física com `state != S.NORMAL` (ATTACK, DASH, HURT, DEAD), `crouching == false`. Recomendo zerar no começo de `_physics_process` e deixar só `_normal_process` recalcular, mas o Coder pode escolher outra forma desde que a regra valha.
7. Agachado, a velocidade horizontal desacelera até 0 com `move_toward(velocity.x, 0.0, FRICTION * delta)`. O input horizontal não move o herói. Nesse ramo não há `ax * RUN`.
8. Agachado, `facing` não muda. Isso já sai da regra 5: com `|eixo| >= 0.2` ele não está agachado.
9. Baixo segurado junto com uma direção (`|eixo| >= 0.2`) **não** agacha. O herói anda/corre normalmente, como hoje.
10. Agachado, a gravidade e `_jump_logic` continuam rodando sem mudança:
    - pulo + baixo sobre mesa (plataforma de mão única, `_on_platform()`) → desce da mesa, como hoje;
    - pulo + baixo em chão sólido → pula normalmente (`velocity.y = JUMP_V`).
11. Agachado, apertar ataque chama `start_attack("atk1")` e apertar esquiva chama `start_dash()`, as mesmas chamadas de hoje no chão. As duas cancelam o agachar (regra 6). Ao terminar o golpe ou a esquiva com baixo ainda segurado e no chão, ele volta a agachar e a animação recomeça pela introdução.
12. Saiu do chão (pulo, queda, descer da mesa) → `crouching == false` naquele quadro.
13. Em `_animate()`, no ramo padrão (`S.NORMAL`): se não estiver no chão → `jump`/`fall` (como hoje). Se estiver no chão e `crouching` → `"crouch"`. A crouch tem **prioridade sobre `run`**, mesmo enquanto `|velocity.x| > 22` durante a desaceleração. Nos outros casos fica como hoje (`run` ou `idle`).
14. A emenda introdução → loop usa o mecanismo que já existe em `_animate()` (o `has_animation(anim + "_loop")`), sem código novo de emenda. Ao entrar no agachar vindo de outra animação, toca `crouch` desde o quadro 0. Quando a `crouch` termina, entra `crouch_loop`, que se repete sem voltar a `crouch`.
15. Soltar baixo (no chão, parado) → no quadro seguinte a animação volta a `idle` pelo mecanismo que já existe. Agachar de novo recomeça em `crouch:0`.
16. `speed_scale` da crouch é 1.0. Isso já é o que acontece com toda animação que não é `run`.
17. Hitbox, hurtbox (`hurt_rect()`), colisão (14x40) e `ATTACKS` não mudam.

## Interfaces e dados

Entrada nova em `sprites/protagonista/info.json`, dentro de `"animacoes"`, depois de `"air"`. Vai no mesmo
estilo do arquivo (indentação de 2 espaços, um item por linha nos arrays, igual a `json.dumps(indent=2)`, que o
`montar_heroi_jogo.py` usa ao regravar):

```json
"crouch": {
  "fps": 10,
  "repete": true,
  "quadros": 6,
  "loop_desde": 3,
  "duracoes_ms": [100, 80, 80, 240, 240, 240]
}
```

Resultado esperado no `SpriteFrames` de `ProtagonistArt.frames()`:

| Animação | Quadros | Velocidade | Duração relativa por quadro | Loop |
|---|---|---|---|---|
| `crouch` | 3 (origem 0,1,2) | 100.0 | 10, 8, 8 | false |
| `crouch_loop` | 3 (origem 3,4,5) | 100.0 | 24, 24, 24 | true |

`hero.gd`: uma variável pública nova, `var crouching := false`. Nenhuma função pública nova e nenhuma
assinatura alterada.

`tools/montar_heroi_jogo.py`: `PRONTAS = ["idle", "crouch"]`.

## Casos extremos
- Correndo a 202 px/s e apertando baixo sem direção → agacha na hora (anim `crouch`) e `velocity.x` chega a 0 em até ~6 quadros de física (202 / 2100 ≈ 0,096 s).
- Baixo + direita (ou esquerda) → anda normalmente, sem crouch, e `facing` acompanha a direção.
- Analógico quase para baixo com X entre -0.2 e 0.2 → agacha. Diagonal (|X| ≥ 0.2) → anda.
- Baixo segurado no ar (pulo/queda) → `jump`/`fall`, sem crouch. Ao pousar com baixo segurado → agacha e toca a introdução.
- Baixo + pulo sobre a mesa → desce da mesa (como hoje). Pode aparecer 1 quadro de crouch antes de cair, e isso é aceitável.
- Baixo + pulo em chão sólido → pula.
- Baixo segurado parado sobre a mesa (sem pulo) → agacha na mesa e não cai.
- Leva dano agachado → HURT (anim `hurt`, com knockback de sempre). Ao voltar para NORMAL ainda segurando baixo → agacha de novo, a partir de `crouch:0`.
- Morre agachado → `dead`. Renasce (`respawn`) com baixo segurado → agacha depois de tocar o chão.
- `input_enabled == false` (transições/cenas) → `_held` dá false → sem crouch.
- Jogo pausado agachado → a animação congela e continua ao despausar (comportamento padrão da árvore pausada).
- Fim da esquiva (`velocity.x = facing * RUN`) com baixo segurado → agacha e desacelera até 0.
- `--teste-sprites=<pasta>` com uma pasta `crouch/` + `info.json` compatível → `_apply_test_override` troca a crouch (funciona sem mudança porque agora o `SpriteFrames` tem `crouch`). Sem `crouch` na pasta de teste → a do jogo continua.
- PNG de origem com tamanho diferente de 264x83 → o Coder não copia e devolve o problema (não redimensiona).
- `.png.import` ausente (PNG copiado sem importar) → `SpriteLib.anim_images` volta vazio e a crouch fica sem quadros. Isso é detectado por CA-04 e evitado rodando o import (ver "Plano de testes").

## Critérios de aceite
- CA-01: Antes de copiar, cada `0.png`..`5.png` de `G:\...\TESTE\crouch` mede 264x83. Depois de copiar, existem exatamente 6 PNGs (`0.png`..`5.png`) em `sprites/protagonista/crouch/` e o SHA-256 de cada um é igual ao do arquivo de origem com o mesmo nome.
- CA-02: A pasta `G:\Meu Drive\Banco de Dados\ULTIMO CHAMADO\TESTE` não tem nenhum arquivo criado, alterado ou removido. A lista de arquivos e as datas de modificação são as mesmas de antes da tarefa.
- CA-03: `sprites/protagonista/info.json` é JSON válido, `ancora` e `tamanho` continuam `[132, 81]` e `[264, 83]`, as 12 animações que já existiam ficam com os mesmos valores, e `animacoes.crouch` é igual ao bloco de "Interfaces e dados". `len(duracoes_ms) == quadros == 6`.
- CA-04: `ProtagonistArt.frames()` tem `crouch` com 3 quadros, loop false, velocidade 100 e durações 10/8/8, e `crouch_loop` com 3 quadros, loop true e durações 24/24/24. Cada textura mede 264x83.
- CA-05: `SpriteLib.anim_images("protagonista", "crouch").size() == 6`, igual a `info.json.animacoes.crouch.quadros`.
- CA-06: Dado o herói parado no chão sólido, quando `down` é segurado por 2 quadros de física, então `hero.crouching == true`, `hero.sprite.animation == "crouch"` e `hero.sprite.frame == 0` (ou começou em 0).
- CA-07: Dado o herói agachado, quando `down` continua segurado por até 60 quadros, então a animação passa a `crouch_loop` e, desse ponto em diante, nunca volta a `crouch` enquanto `down` estiver segurado.
- CA-08: Dado o herói no chão com `velocity.x = Hero.RUN`, quando `down` é segurado sem direção, então em até 10 quadros `velocity.x == 0`, e nos 30 quadros seguintes `global_position.x` não muda mais que 0,5 px.
- CA-09: Dado `down` e `right` segurados juntos no chão, quando passam 20 quadros, então `hero.crouching == false`, a animação não é `crouch`/`crouch_loop`, `facing == 1` e o herói andou mais de 20 px para a direita.
- CA-10: Dado o herói agachado, quando `down` é solto, então em até 2 quadros `crouching == false` e a animação é `idle` (ou `idle_loop`, se a idle tiver loop no futuro).
- CA-11: Dado o herói agachado em chão sólido (sem mesa embaixo), quando o pulo é acionado, então ele sai do chão com `velocity.y < 0` em até 3 quadros, `crouching == false` e a animação vira `jump`.
- CA-12: Dado o herói agachado, quando o ataque é acionado, então `state == S.ATTACK`, `attack == "atk1"` e `crouching == false`. Quando a esquiva é acionada (num teste separado, com `_dash_cd` zerado), então `state == S.DASH` e `crouching == false`.
- CA-13: Dado o herói agachado sobre uma mesa, quando pulo + baixo são acionados, então ele desce da mesa como hoje (`_drop_t > 0` e a máscara de colisão 2 desligada), sem pular para cima. Pode ser checado por teste ou à mão no jogo (placa "SEGURE BAIXO + PULO: DESCER DA MESA", coluna ~45).
- CA-14: `hurt_rect()` e a `CollisionShape2D` do herói têm o mesmo tamanho e a mesma posição agachado e em pé.
- CA-15: `tools/montar_heroi_jogo.py` tem `PRONTAS == ["idle", "crouch"]` e só isso mudou no código (fora o comentário). `sprites/LEIA-ME.md` cita `crouch` na lista de animações do protagonista e na nota de `PRONTAS`.
- CA-16: `tests/test_runner.gd` roda headless com código de saída 0 e `0 falhas`. Todos os testes antigos continuam passando, e os novos cobrem pelo menos CA-04 a CA-12.
- CA-17: Os 6 arquivos `sprites/protagonista/crouch/N.png.import` existem e entram no commit, como os da `idle`.

## Plano de testes sugerido

**Godot nesta máquina**: `D:\DEV JOGOS\Godot\Godot_v4.7.2-stable_win64_console.exe` (há também o
`Godot_v4.7.2-stable_win64.exe` com janela, na mesma pasta). Não está em `C:\Godot_v4.7.2-stable_win64.exe\`, que é o
caminho que `tools/testar_animacoes.py` tenta, e não há indicação de que esteja no PATH. Use o caminho completo.

- Importar os PNGs novos (gera os `.import`, CA-17), no PowerShell:
  `& "D:\DEV JOGOS\Godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path "D:\DEV JOGOS\o ultimo chamado" --import`
- Rodar os testes (CA-16):
  `& "D:\DEV JOGOS\Godot\Godot_v4.7.2-stable_win64_console.exe" --headless --path "D:\DEV JOGOS\o ultimo chamado" res://tests/test_runner.tscn`
  e conferir `$LASTEXITCODE -eq 0` e a linha `==== RESULTADO: N ok, 0 falhas ====`.

Testes novos em `tests/test_runner.gd`:
- Seção `== arte` (unitário): incluir `"crouch"` na lista da linha 45 e adicionar checagens para CA-04 (contagem, loop, velocidade e durações de `crouch`/`crouch_loop`, tamanho das texturas) e CA-05 (`anim_images` == `quadros`, igual ao check do `atk3`).
- Seção nova `== agachar` (integração na fase), logo depois do bloco da idle (linha ~95) e antes de `== combo de notebook`. Com `hero._inv = 999.0` e o herói em chão sólido, cobrir CA-06 a CA-12 usando `Input.action_press("down"/"right")` / `Input.action_release(...)` e `frames()`/`wait_until()`, que já existem.
  - Para o pulo e o ataque, `_pressed()` usa `is_action_just_pressed`. Se `Input.action_press("jump"/"attack")` não for detectado no quadro de física, simule com `hero._buffer = Hero.BUFFER` (pulo) e use `Input.action_press("attack")` seguido de `wait_until(state == S.ATTACK, 5)`. Em último caso, chame `hero.start_attack("atk1")` / `hero.start_dash()` e cheque `crouching == false` no quadro seguinte.
  - **Obrigatório**: no fim da seção, soltar todas as ações pressionadas (`down`, `right`, `jump`, `attack`, `dash`) e deixar `velocity = Vector2.ZERO`, para não afetar o combo e os testes seguintes.
- CA-13: opcional no runner (precisa posicionar o herói sobre uma mesa de `Level`). Se não automatizar, o Tester verifica à mão no jogo.
- CA-14: unitário, comparando `hurt_rect()` e a forma de colisão agachado e em pé.
- CA-01/CA-02: checagem manual do Tester com `Get-FileHash -Algorithm SHA256` nos dois lados e listagem (`Get-ChildItem ... | Select Name,Length,LastWriteTime`) da pasta TESTE antes e depois. Isso não vai para o runner porque o G: não existe em outras máquinas.
- CA-03/CA-15: checagem objetiva (ler o JSON com `python -I -c "import json; ..."` e conferir os campos; `git diff` nos arquivos de ferramenta/doc).
- Checagem visual (manual): abrir o jogo, segurar S parado e ver a introdução tocar uma vez e o loop 3-5 repetir com os pés fixos na mesma altura do idle.

## Riscos de implementação
- Copiar os PNGs sem importar → a crouch fica sem quadros no jogo e nos testes. Rodar `--import` antes dos testes e commitar os `.import`.
- Alterar os bytes dos PNGs (reabrir/salvar com PIL, otimizar) → CA-01 falha. Copiar como arquivo (`Copy-Item`), sem reprocessar.
- Escrever na pasta TESTE por engano (ex.: rodar `testar_animacoes.py` apontando para ela, que cria `_resultado/` lá dentro) → **não rodar nenhuma ferramenta sobre a pasta TESTE**, só ler/copiar.
- Pôr a checagem de crouch depois de `run` em `_animate()` → durante a desaceleração apareceria `run`. A crouch tem que vir antes (regra 13).
- Esquecer de zerar `crouching` fora de NORMAL → `_animate()` não lê `crouching` nesses estados, mas os testes CA-12 leem. Seguir a regra 6.
- Teste de agachar deixar ações pressionadas → quebra o combo e os testes de menu. Soltar tudo no fim.
- `duracoes_ms` com 3 itens (só o loop) → `timed` fica falso e cai no `fps` sem aviso. Tem que ter 6 itens (CA-03/CA-04).
- Editar o `info.json` mudando a ordem/valores das outras animações → CA-03 falha. Só acrescentar.

## Decisões
- `facing` não muda agachado — alternativa: deixar virar com a direção sem andar — com a definição do Critic (|eixo| < 0.2) não existe direção enquanto ele está agachado, então virar de lado agachado nem seria possível. Segurar direção já faz andar.
- `crouch` tem prioridade sobre `run` em `_animate()` — alternativa: só mostrar crouch com `|velocity.x| <= 22` — a pose deve responder na hora em que o jogador aperta baixo, e o deslize de ~6 quadros não incomoda.
- `duracoes_ms` com 6 itens (100,80,80,240,240,240) e sem `fps_loop` — alternativa: `fps`+`fps_loop` — o código ignora `fps_loop` quando há `duracoes_ms` válido, e as durações por quadro são o formato que a `idle` já usa.
- Não mexer em `tools/testar_animacoes.py` — alternativa: adicionar `"crouch": ["crouch", "agachar", "agachado", "agachando"]` em `ALIASES`, para futuras pastas de teste trocarem a crouch — fora do escopo fechado pelo Critic e desnecessário agora: `_apply_test_override` já troca a crouch se a pasta de teste trouxer uma animação com o nome `crouch`. Fica como sugestão para outra entrega.
- Não atualizar `README.md`/tela de controles — alternativa: adicionar a linha "Agachar | ↓ | ↓" — o Critic não incluiu isso no escopo. Sugestão para outra entrega.
- Nome do arquivo de especificação com data (`2026-12-19-tecnico-agachar.md`) — alternativa: `tecnico-agachar.md`, que foi pedido pelo coordenador — segui a convenção de nomes obrigatória do Planner (`AAAA-MM-DD-<slug>.md`).

## Perguntas em aberto
- Nenhuma bloqueante.
