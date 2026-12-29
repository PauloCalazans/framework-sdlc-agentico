# Fim da série com um completo — Design

**Data:** 2026-12-28
**Status:** aprovado (2026-12-28), com as partes B (§5.6) e C (§5.7) acrescentadas a pedido do dono no mesmo dia
**Autor:** mantenedor do framework (decisões) · Claude (redação e análise)
**Origem:** pedido do dono em 2026-12-28: tratar o verify, "o maior gargalo do framework", que "gera atrito demais nas séries". Continua `2026-12-27-verify-da-serie-design.md` e muda dois pontos dela.

## 1. Intenção

Com `PR_POR=intent`, a suíte inteira já roda só no fim da série. Falta que ela rode **uma vez**: hoje qualquer correção, até a de um Menor, invalida o completo e exige outro.

## 2. O que foi medido (uma série de 15 tasks, 28/12)

| Fato | Dado |
|---|---|
| Completo do fim da série | 1h17; 96% é a suíte do backend |
| Resultado | 1 teste vermelho em 8.928; todas as partes da stack rodaram |
| Itens da rodada de correção | 9, dos quais 1 veio do completo |
| Rodada de correção | 1h05, em 5 arquivos de produção |
| Segundo completo | parado aos 4 min pelo humano, que aproveitou o primeiro |
| Teste que falhou e as outras oito partes da stack, na versão corrigida | 33 s |

## 3. Objetivos, não-objetivos e anti-objetivos

**Objetivos**
1. O Menor já conhecido é corrigido antes do completo e não o invalida.
2. O completo vermelho por defeito da série, corrigido, não obriga a repetir a suíte, com as condições de §5.2.
3. O PR diz qual dos dois caminhos a série seguiu.
4. A prova da task sobe o executor uma vez para os arquivos dele, e não uma vez por arquivo (§5.6).
5. O papel `testes` sabe, antes de errar, onde vai a classe base (§5.7).

**Não-objetivos**
- `PR_POR=task`, trilha enxuta e trilha rápida: nada muda.
- Correção pedida com o PR aberto (Gate 2 ou CI): continua com o completo de novo.
- Lista de testes globais na config: a regra de citá-los já existe no `arquiteto`; só volta se o esquecimento se repetir.
- Deixar a suíte de um projeto mais rápida; mexer nas instâncias.

**Anti-objetivos** (falha mesmo que funcione)
- `VERIFY: OK` numa árvore em que o completo não deu verde.
- Série publicada sem nenhum completo que tenha ido até o fim.
- Suíte dispensada sem que o PR diga.
- Papel escolhendo comando ou nível.

## 4. Abordagens

| | O que muda | Troca | Escolha |
|---|---|---|---|
| A | só a ordem: Menores antes do completo | não ajuda quando o completo falha | parte da escolha |
| B | A + correção provada no lugar do segundo completo | quebra causada pela correção, fora dos testes provados, só aparece na CI ou no Gate 2 | **Escolhida pelo dono** (2026-12-28) |
| C | dispensa decidida pelo humano a cada série | uma parada a mais, e nada no kit registra o que foi provado | Descartada |

**O que B inverte:** a spec de 27/12 tinha como anti-objetivo "série chegando ao PR sem um `VERIFY: OK` do completo". Passa a valer: sem um completo **que foi até o fim**, verde ou com cada falha corrigida e provada.

## 5. Desenho

```
hoje:   completo → lista → correção → revisor → completo de novo → PR
novo:   Menores a corrigir? → correção → revisor
        completo ─ verde ─────────────────────────────→ PR
                 └ vermelho → correção → revisor (prova) → PR
```

### 5.1 A ordem

Com o revisor `diff` aprovado na última task e ela em `em-revisão`, o orquestrador:

1. **Fecha a lista dos Menores** pendentes em `NN-defeitos-da-serie.md`: cada um leva `corrigir` ou `PR`, com o motivo. Se houver `corrigir`, uma rodada de correção e o revisor, como hoje.
2. **Roda o completo.** Verde: publica.
3. **Vermelho:** acrescenta à lista cada falha, com a evidência. Como hoje, confere no log que todas as partes da stack rodaram e roda à parte a que ficou de fora.
4. **Rodada de correção**, só com o que veio do completo. Menor novo achado aqui vai para o PR; não abre item.
5. **O revisor confere** o delta e a lista, e roda `verify.sh --revisor`, que agora prova a correção (§5.2).
6. Última linha `VERIFY DA SÉRIE: OK`: publica. `VERIFY DA CORREÇÃO: OK`: falta o completo, e a linha diz por quê.

### 5.2 A prova da correção

O comando não muda: `--rapido` e `--revisor`, com a task em `em-revisão`. O mecanismo escolhe pelo registro do último completo.

- **Registro:** todo completo que vai até o fim numa árvore limpa, com task da série, grava em `<git-common-dir>/agentic/` o commit, a base, a assinatura da config da stack e as etapas que falharam. Ao começar, grava `interrompido`, que só o fim da execução troca. Vale só o último registro da task: o de outra task não cobriu esta, e o cortado não devolve a vez ao anterior.
- **Vale como prova quando**, para o último registro desta task:
  - o completo foi até o fim, com a task já em `em-revisão`, e o commit dele continua na branch;
  - só a etapa `stack` falhou;
  - a base é a mesma (a principal não entrou depois do completo);
  - a config da stack e dos executores é a mesma;
  - algo mudou fora de `docs/` e `agentic/projeto/` desde ele: sem correção, a falha que agora passa é intermitência, e isso pede a prova de "Verificação".
- **O que roda:** `hooks`, `escopo` pela união, `decisoes`, `red` e `skip-marcadores`, como hoje, e a etapa `green` sobre dois grupos de arquivos:
  - os de teste que mudaram entre o commit do completo e o HEAD;
  - os citados no documento da última task em linhas `- Correção da série: <o quê> → test (existente): <arquivo>::<nome>`. O orquestrador escreve uma por falha do completo e uma por teste que alcança o código corrigido.
- **A linha é nova a cada completo:** a que já estava na task no commit dele provou outra falha e não conta. A que não rende teste bloqueia.
- **Sem nenhuma linha `Correção da série:` nova**, ou com arquivo `degradado:`, não vale: falta o completo.
- **Última linha:** `VERIFY DA SÉRIE: OK (completo em <sha>, vermelho só na stack; correção provada em <n> arquivo(s); suíte não repetida)`. Nos outros casos, `VERIFY DA CORREÇÃO: OK (testes não rodados; falta o completo: <motivo>)`.
- O revisor, no mesmo commit do `dev`, vê `já provado`, como na prova da task.

### 5.3 O que só a revisão confere

- Cada falha do log do completo tem linha na lista e na task, e o teste citado é o que falhou. Na falha que não é teste, um que alcança o código corrigido.
- Toda parte da stack rodou até o fim. Com `cmd || rc=1; exit $rc`, a parte morta por sinal sai como 1, e o script não a distingue de um vermelho.
- Parte da stack que não é teste (lint, tipos, build) e falhou, ou que a correção toca: o revisor a roda e cola a saída.
- A correção que mexe em dependência, build, migração ou configuração comum a testes **repete o completo**. O orquestrador decide, e o revisor aponta quando faltou.

`CAMINHOS_N3` não serve de trava: no caso medido, a correção passou por um deles e a repetição seria obrigatória.

### 5.4 O PR

A evidência do template ganha uma linha: `Completo: verde em <sha>` ou `Completo: vermelho em <sha> (<falhas>), corrigido em <sha>; suíte não repetida`. No segundo caso vai junto a última linha do `VERIFY DA SÉRIE`. O humano que quiser a repetição pede no Gate 2.

### 5.5 Textos que mudam

- `ciclo.md`: "Fim da série", "PR por intent", "Verificação".
- Papéis `dev.md` e `revisor.md`; templates `brief.md`, `pr.md` e `task.md`.
- Adaptadores (`nova-task`, `verify`, instruções do Copilot) e `README.md`, onde citam o completo no fim da série.
- `coerencia-kit.Tests.sh`: um caso por regra nova, dos dois lados.

### 5.6 Prova da task em lote (parte B)

Medido em outra instância, em Java: a etapa `green` levou 603 s com 3 arquivos, 728 s com 8 e 2.019 s com 15, um Maven por arquivo (cerca de 135 s cada na última). Cinco classes num comando só levaram 6m27, cerca de 77 s cada. As classes não são as mesmas: é indício, não medida.

- **Duas chaves opcionais por executor**, sem as quais nada muda:
  - `TESTE_<n>_LOTE`: o comando, com `{classes}` (nomes JVM separados por vírgula) ou `{arquivos}` (caminhos separados por espaço);
  - `TESTE_<n>_LOTE_RELATORIO`: o JUnit XML de cada arquivo, com `{classe}` ou `{}`. Uma sem a outra bloqueia.
- **Só na etapa `green`**, com dois ou mais arquivos pendentes do executor. O RED segue por arquivo: ali cada um tem de falhar (mudou na emenda abaixo).
- **Passa no lote** o arquivo cujo relatório foi gravado naquela execução, tem pelo menos um caso e nenhuma falha ou erro (contando o relatório das classes aninhadas). Se o comando sai diferente de zero e nenhum relatório acusa falha, ninguém passa por ele.
- **Quem não passou no lote roda sozinho**, pelo `TESTE_<n>_COMANDO`, e vale esse resultado.
- **Cache por arquivo**, como hoje, com a mesma assinatura: ligar o lote não refaz a prova dos RED.
- **Só entra no kit com ganho medido**, os mesmos arquivos um a um e em lote.

  | Mesmas 8 classes (4 de integração, 4 unitárias; dois executores) | Um a um | Em lote | Ganho |
  |---|---|---|---|
  | 1ª medida, lote primeiro | 876 s | 555 s | 37% |
  | 2ª medida, um a um primeiro | 835 s | 552 s | 34% |

  As 8 passaram nas quatro execuções. São cerca de 50 s por Maven que deixa de subir (6 a menos); o resto é dos próprios testes, e o lote não mexe nele. Na 2ª medida, outros contêineres de teste podem ter rodado em parte do tempo, mais no um a um.

- **Relatório que serve a dois arquivos** (classes homônimas) não prova nenhum: os dois rodam sozinhos.
- **Limite:** o teste que só passa por causa de outra classe do lote aparece no completo.

#### Emenda (2026-12-29): lote também no RED, e relatório único

Origem: uma instância com Flutter leu esta branch e mediu que a maior espera do papel `testes` é a primeira prova do RED, um arquivo por vez, que a versão acima mantinha. E o relatório por arquivo só existe no Maven e no Gradle: pytest, vitest, jest e Flutter gravam um para a execução inteira, e ali o lote não servia nem no GREEN.

- **RED:** o mesmo `TESTE_<n>_LOTE`. Vale pelo lote o arquivo com caso e `<failure>` próprios no relatório; o `<error>` só conta se o `TESTE_<n>_COMANDO` usa `--error-red`, como em quem roda sozinho. Arquivo que passa, só tem erro ou não aparece roda sozinho, e a mensagem é a de sempre. Execução interrompida (código a partir de 124) não prova ninguém. O motivo de cada falha vai para o `red-casos.txt`.
- **Relatório único:** `TESTE_<n>_LOTE_RELATORIO` sem `{classe}` nem `{}`. As pistas do dono de cada caso são o `file`, o `classname` (caminho; em Python, Dart e JVM, também módulo com pontos), o nome da suíte e, sem `classname`, o do caso. Se apontam arquivos diferentes, ou um texto serve a dois, ninguém é dono, e esses arquivos rodam sozinhos. No GREEN, uma falha sem dono não deixa ninguém passar pelo lote, e com falha no lote quem tem caso pulado roda sozinho (a ferramenta pode ter parado na primeira). O `node --test` fica de fora: o `file` dele é onde o `test()` foi escrito, e não o arquivo que rodou.
- **Sem opção nova:** quem já configurou o lote passa a usá-lo no RED. As provas guardadas continuam valendo.
- **Limite:** o teste que só falha por causa de outro arquivo do lote conta como RED. O papel `testes` já viu cada caso novo falhar antes do commit, e o motivo fica no `red-casos.txt`, que o revisor lê.
- **Fora:** rodar arquivos em paralelo (cada processo precisa do seu banco) e um conversor de Flutter no kit; o projeto grava o JUnit.

Medido com Flutter, num clone, no commit de um RED real de 17 arquivos, com relatório único:

  | Prova do RED, mesmos 17 arquivos | Tempo |
  |---|---|
  | Em lote | 170 s |
  | Um a um | 770 s |
  | Em lote, de novo | 166 s |

  Os 17 falharam nas três execuções. Uma máquina só, com outro trabalho em curso (15% a 29% de CPU antes de começar). O ganho é maior que o do Maven porque ali quase todo o tempo era subir a ferramenta.

### 5.7 Classe base no commit do RED (parte C)

Duas vezes na mesma série, o `testes` pôs no `test(red):` uma classe base, que só monta a massa. Ela não tem caso próprio, o comando do arquivo sai 0, e o `verifica-red.sh` responde "os testes PASSAVAM no RED". Refazer o commit custou cerca de 17 min em cada uma.

- A mensagem passa a dizer a saída: classe base ou apoio, sem caso próprio, vai num commit `test:` antes do `test(red):`.
- O contrato do `testes` traz a mesma regra, também em "No brief" e em "Pronto para revisão".
- Continua bloqueando: o script não adivinha se o arquivo é base ou teste que não falha.

## 6. Como isso se prova

Em `verify.Tests.sh`, com a série de duas tasks que já existe:
- completo vermelho só na `stack`, correção e linha citada: `VERIFY DA SÉRIE: OK`, e nenhuma stack roda;
- o teste citado ainda falha: `FALHOU em: green`;
- teste mudado na correção e não citado também roda;
- falta o completo, com o motivo na linha: sem registro; outra etapa vermelha; completo interrompido; principal integrada depois; config mudada; nenhuma linha citada; arquivo degradado;
- a prova da correção não grava prova do completo: `verify.sh` sem opção, em seguida, roda a stack;
- `publicada` (PR aberto), `PR_POR=task` e trilha enxuta: como hoje.

Em `prova-lote.Tests.sh`, o lote no RED e o relatório único; em `red-junit.Tests.sh`, de quem é cada caso, com os formatos reais de pytest, node e vitest. Em `verifica-green.Tests.sh`, o lote: uma execução para vários arquivos; quem falha ou fica sem relatório roda sozinho; relatório antigo não conta; comando que sai diferente de zero sem falha nos relatórios não prova ninguém; classe aninhada que falha; uma chave sem a outra; um arquivo só não usa lote.

`sh scripts/verify.sh` → `verify: OK`.

## 7. O desconfortável, declarado

- **A correção pode quebrar um teste que ninguém citou.** Sem CI com o completo, ninguém vê antes da principal. É a troca aceita.
- **O kit não confere que toda falha foi citada**, só que o citado passa. A comparação com o log é do revisor.
- **Os Menores continuam custando uma rodada**; ela só deixa de custar um completo.
- **Ganho esperado, não medido:** cerca de 1h15 na série de §2.

## 8. Deixado ao construtor

- Onde guardar o registro do completo e o formato dele, sem mudar o que o `verify-provados` já garante.
- Como passar ao `verifica-green.sh` a lista da correção, sem duplicar a execução por executor.
- A redação das mensagens e a divisão em tasks do plano.
