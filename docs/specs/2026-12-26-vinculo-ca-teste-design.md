# Vínculo CA → teste: passada única, `;` no nome e conferência primeiro

**Status:** aprovado pelo dono em 2026-12-26

## Desenho
- **Problema:** numa série de 8 tasks, conferir as anotações levou 225 s no Windows. Num projeto, três rodadas de cerca de 20 min reprovaram por um `;` no nome do teste.
- **Passada única:** um só `awk` lê todas as tasks. Regras, mensagens e ordem não mudam. Só o teste `existente` criado na branch ainda consulta o histórico do git.
- **`;` no nome:** pedaço sem `::` continua o nome do teste anterior.
  - Só continua um nome já válido: o primeiro pedaço sem `::` e o nome vazio (`a.sh::; resto`) seguem bloqueados.
  - Continua bloqueado o pedaço que parece arquivo, por qualquer um destes sinais: tem `/` e não tem espaço (`; tests/b.sh`); ou a primeira palavra tem extensão, `.` seguido de letra, no fim da palavra ou antes de `:`, `,`, `#` ou `(` (`; b.sh`, `; tests/b.sh dois`, `; tests/b.sh: dois`, `; x/SomaTest.java (stubs trocados)`, `; SomaTest.java#dois`); ou a primeira palavra tem `/` e alguma seguinte tem extensão (`; tests/meu arquivo.sh`).
    - Contrapartida: um nome como `…; config.json ausente` segue bloqueado; a saída é trocar o `;` por vírgula na anotação, como hoje. A mensagem diz isso quando o pedaço sem `::` vem depois de um teste com nome; é a única mensagem de bloqueio de anotação que muda.
  - `; nenhum` sozinho ou `; nenhum (…)` segue bloqueado, também em `→ test (existente):`; `; nenhum lote sai` passa a ser nome.
  - Limite: arquivo sem extensão e sem `::`, seguido de espaço (`; tests/soma dois`), é lido como nome. Também `; Dockerfile`, `; "tests/b.sh" dois` e `; e tests/b.sh`.
  - Limite: `; outro::coisa` dentro do nome ainda é lido como outro teste.
- **Conferir primeiro:** com commit RED na branch, a anotação é conferida antes de provar os testes. Se houver erro, mostra todos os erros de anotação e para com código 1.
  - Contrapartida: um erro do RED só aparece na rodada seguinte.
- **Falha de leitura bloqueia:** se o `awk` falhar (task ilegível), o script bloqueia em vez de dar o vínculo como certo.
- **Descartado:** trocar o separador (invalida mais de 2 mil anotações) e só melhorar a mensagem.
- **Fora:** conferir se o nome existe no arquivo; ler asserções em lote.
- **O que sobra:** a etapa `red` ainda cresce com a série. Sem o vínculo, com o script da `main` e sem rodar testes, levou 70 s na 8ª task da série real (uma medição, 26/12, Windows).
