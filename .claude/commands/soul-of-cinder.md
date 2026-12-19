---
description: Roda a pipeline Soul of Cinder completa Critic → Planner → Coder → Tester → Reviewer para um pedido, numa branch separada.
argument-hint: <descreva a ideia ou o pedido>
---

Execute a pipeline Soul of Cinder para este pedido:

$ARGUMENTS

Siga as etapas em ordem, usando os subagentes do projeto. Mostre ao usuário o resultado de cada etapa antes de seguir.

1. **critic** — avalie a ideia. Se o veredito for REPENSAR ou NÃO VALE A PENA, pare e pergunte ao usuário se quer seguir mesmo assim. Se houver perguntas em aberto importantes, pergunte ao usuário antes de continuar.
2. **Branch** — antes de qualquer arquivo ser escrito, crie uma branch nova a partir da branch principal atualizada, com o nome `soul-of-cinder/<slug-curto-do-pedido>`. Se já existir uma branch com esse nome, acrescente um número ao final. Se houver alterações não salvas no repositório, pare e pergunte ao usuário o que fazer com elas. **Nunca trabalhe direto na `main` (ou `master`).** Todas as etapas seguintes acontecem nesta branch.
3. **planner** — escreva a especificação em `docs/specs/`, levando em conta o veredito e os ajustes do Critic. Se houver perguntas em aberto que mudem o resultado, pergunte ao usuário antes de continuar.
4. **coder** — implemente a especificação.
5. **tester** — escreva e rode os testes. Se houver falhas, devolva o relatório ao **coder** e depois rode o **tester** de novo. Faça no máximo **3 rodadas** Coder ↔ Tester. Se ainda houver falhas na 3ª rodada, pare e mostre ao usuário o que falha.
6. **reviewer** — revise tudo e dê o veredito final. Se REPROVADO, mostre ao usuário o que precisa mudar e para qual agente volta, e pergunte se deve seguir com mais uma volta.
7. **Commit e pull request** — só se o veredito for APROVADO ou APROVADO COM RESSALVAS: faça o commit de tudo na branch da etapa 2, envie a branch ao repositório remoto e abra um pull request para a branch principal. No texto do PR, inclua o resumo da especificação, o resultado dos testes e o veredito do Reviewer (com as ressalvas, se houver). **Não faça merge e não publique nada**: isso é decisão do usuário. Se o repositório não tiver remoto, faça só o commit local e avise.

No final, mostre um resumo com: veredito do Critic, nome da branch, caminho da especificação, arquivos alterados, resultado dos testes, veredito do Reviewer e o link do pull request.
