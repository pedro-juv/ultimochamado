# Skills do Claude Code para o jogo

Estas skills vêm de [awesome-gamedev-agent-skills](https://github.com/gamedev-skills/awesome-gamedev-agent-skills)
(Apache 2.0, ver `LICENSE` e `NOTICE`). Foram copiadas sem alterações, só as que servem para
CTRL+ALT+DEL (Godot 4.7, GDScript, 2D pixel art, plataforma run & gun).

O Claude Code carrega esta pasta sozinho ao abrir o projeto. Para chamar uma direto: `/godot-2d-movement`.

Observação: as skills de Godot foram escritas para a 4.8; o projeto continua na 4.7.
O Godot ignora pastas que começam com ponto, então os `.gd` daqui não entram no jogo.

| Skill | Para quê no jogo |
|---|---|
| godot-gdscript | GDScript tipado, @export/@onready, await |
| godot-nodes-scenes | cenas .tscn, autoloads, caminhos res:// quebrados |
| godot-signals-groups | sinais e grupos entre nós |
| godot-2d-movement | CharacterBody2D do Técnico |
| godot-animation | AnimatedSprite2D, AnimationTree, tweens |
| godot-physics | hitbox/hurtbox (Area2D), camadas de colisão |
| godot-gdscript-headless-testing | testes headless e CI |
| godot-shaders | shaders CRT e flash |
| godot-ui-control | menu, pausa, opções, HUD |
| godot-audio | SFX, música, buses |
| godot-tilemap | montar as próximas fases |
| platformer | coyote time, buffer de pulo, checkpoints |
| game-feel | screen shake, hit-stop, knockback |
| camera-systems | Camera2D, deadzone, limites da arena |
| input-systems | ações, controle, remapear teclas |
| game-ai | máquinas de estado de inimigos e chefes |
| level-design | ritmo e travas das fases |
| create-game-assets | checklist de pixel art e folhas de sprite |
