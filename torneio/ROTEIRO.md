# Roteiro — do perfil do Zen ao FINAL.md

Passo a passo de uma deliberação inteira. Escrito em 24/08/2026, quando o
torneio saiu do papel e rodou pela primeira vez com júri de navegador.

Quem conduz é você. O sistema prepara texto, abre janelas, lê o clipboard e
avisa quando chegou a hora — mas **nenhum clique, tecla ou requisição é
simulado**. É essa a condição 6 da emenda ao ADR-021, e é o que separa este
caminho da automação de web UI que foi recusada antes.

---

## Parte 0 — o que já está pronto

Nada a fazer aqui; é só para você saber o que existe.

| | |
|---|---|
| Perfil `torneio` do Zen | criado em `~/.config/zen/f9v9xe87.torneio` |
| `rice-zen-torneio` | embrulho de uma linha: `zen-browser -P torneio` |
| `rice-torneio` | passa a abrir as abas nesse perfil por padrão |
| Jurado local | `torneio testar claude` responde (3,3s no teste) |
| Júri titular | `claude` (local) · `gemini-web` · `qwen-web` |

---

## Parte 0.5 — ensaiar o encanamento (antes de qualquer coisa)

O caminho de navegador tem peças móveis que o resto do sistema não tem: o
compositor, o clipboard, a notificação. Descobrir que a janela não foi
associada no meio de uma deliberação real custa caro — o briefing já passou
pelo Claude local e pelo auditor, e você já colou texto da tese num chat.

    torneio ensaio --so-checagem    # só o pré-voo: 5 segundos
    torneio ensaio                  # o ensaio inteiro

O briefing do ensaio é sintético e público (`torneio/ensaio.md`): uma pergunta
de engenharia sobre política de retentativa HTTP. **Nada da tese passa por
aqui** — não há classificação nem auditoria porque não há o que proteger.
É uma rodada só; não há síntese, votação nem `FINAL.md`.

**Funciona sem conta nenhuma.** Para o vigia, "resposta" é qualquer texto com
mais de 40 caracteres copiado de dentro da aba certa — a tela de login serve.
O que se mede é se o clipboard chega ao arquivo certo, e isso independe de
haver uma IA do outro lado.

No fim ele escreve `~/.local/share/torneio/ensaio/ENSAIO.md`, que diz o que
**mediu** — e nomeia o que não foi exercitado, em vez de dar por certo. Um item
merece atenção especial: `dono resolvido pelo fallback de pendente único` não é
aprovação. Significa que só havia um candidato e o acerto não prova a
associação janela↔jurado; é a associação por janela focada que precisa aparecer
como `ok` antes de você confiar numa rodada com três abas abertas.

A pasta `ensaio` é apagada e recriada a cada execução, e `torneio novo ensaio`
é recusado justamente por isso.

---

## Parte 1 — contas do torneio (só você faz)

O perfil separado existe por causa do risco de **atribuição**: logado numa conta
pessoal, o conteúdo fica amarrado à sua identidade mesmo perfeitamente
anonimizado — porque *quem perguntou* também é um dado.

Abra o perfil:

    rice-zen-torneio

**O júri titular mudou em 27/08/2026.** O `chatgpt-web` saiu para a reserva e o
`qwen-web` entrou, porque o plano gratuito do ChatGPT dá poucas mensagens de
GPT-5 e, esgotadas, responde com um modelo menor sem dizer — o `FINAL.md`
registraria "GPT-5" para uma deliberação que outro modelo fez. Os titulares de
navegador hoje são:

| jurado | endereço | conta |
|---|---|---|
| `gemini-web` | <https://gemini.google.com/app> | **a sua pessoal, com Pro pago** |
| `qwen-web` | <https://chat.qwen.ai/> | dedicada, com o Gmail novo |

O Gemini é a exceção deliberada, e o motivo está na emenda do ADR-021: a conta
gratuita rebaixa para Flash depois de algumas mensagens Pro por dia, pelo mesmo
mecanismo silencioso que tirou o ChatGPT. Assumido em troca: as decisões ficam
amarradas à sua identidade real do lado do Google. O que protege o conteúdo são
as outras cinco camadas, não a conta.

No Qwen a separação é grátis — não há Pro a perder — então lá vale a conta
dedicada. A diferença prática é só qual e-mail a Alibaba recebe.

**Desligue o que alimenta treino e histórico** nas duas. Os menus mudam de nome
com o tempo; procure por:

- **Gemini** → Atividade → *Atividade nos apps Gemini* **desligada**. Na conta
  pessoal isto deixa de ser higiene e passa a ser a defesa principal.
- **Qwen** → configurações de dados/privacidade da conta.
- Se um dia promover o **ChatGPT** de volta: Configurações → Controles de dados
  → *melhorar o modelo para todos* **desligado**.

Isso não é paranoia decorativa: são 53 decisões passando pela mesma conta ao
longo de meses. Cada briefing pode ser anônimo e **o conjunto não ser** — é o
risco de "acumulação" descrito na emenda. Contra volume agregado só valem as
medidas fora do código, e estas são elas.

**Regra permanente:** um chat NOVO por decisão. Nunca continue uma conversa
antiga — é o que impede que o que se disse na decisão 1 se junte ao da 40.

---

## Parte 2 — revisar as duas listas fora do git (só você faz)

Elas não estão no repositório de propósito, e estão em modo 600.

    $EDITOR ~/.config/rice/torneio-identidades.toml    # 12 literais
    $EDITOR ~/.config/rice/torneio-vermelhos.toml      #  4 decisões

- **identidades** — os literais reais (nomes, instituição, identificadores) que
  o `sanitizar.py` troca antes de qualquer texto sair. Se faltar um, ele sai
  inteiro. Leia com olho de quem procura o que **não** está lá.
- **vermelhos** — decisões que sobem para VERMELHO mesmo que o classificador
  diga verde. A lista só SOBE o nível, nunca desce: a assimetria é deliberada,
  porque errar para cima custa uma deliberação com menos jurados e errar para
  baixo não tem volta.

---

## Parte 3 — decidir sobre o ADR-021 (só você faz)

O rascunho está em `torneio/ADR-021-emenda-proposta.md`. Ele acrescenta as
condições 6, 7 e 8 e registra os riscos que só existem no arranjo por
navegador.

Aplicar significa editar o ADR **dentro do vault da tese**, e isso é ato seu —
nenhum processo daqui escreve lá. Enquanto não aplicar, o torneio roda igual; o
que fica pendente é o registro estar honesto sobre como o sistema funciona hoje.

---

## Parte 4 — rodar

### 4.1 — escolher a decisão

Os identificadores vêm do `DECISION_REGISTER` da tese, no formato `<lote>.<n>`
(53 ao todo, de `1.1` a `5.4`).

Para o **primeiro teste**, use uma decisão claramente VERDE, para exercitar o
caminho externo inteiro sem expor nada.

**A `3.1` não serve, ao contrário do que este roteiro dizia até 27/08/2026.**
Medido: ela classifica AMARELO e o auditor devolve **BLOQUEAR**. A pergunta é
de governança de especificação, mas o briefing gerado arrasta a arquitetura
inteira junto — o auditor reconstruiu o achado inédito com confiança alta,
reimplementável, e ainda deduziu o perfil prospectivo dos participantes.
Nenhuma das seis subperguntas dependia disso. O portão fez o que devia; o que
falta é um briefing mais abstrato, e ele ainda não existe.

Enquanto isso, o encanamento se testa pela Parte 0.5, que não gasta decisão
nenhuma.

### 4.2 — ver o briefing ANTES de qualquer coisa

    torneio briefing 3.1 --so-preview

Isto gera o briefing pelo Claude local, classifica em verde/amarelo/vermelho,
sanitiza, roda o auditor adversarial (um segundo processo, **sem acesso ao
repositório**, que tenta reconstruir instituição, pessoa e achado a partir do
texto) e imprime o que sairia da máquina.

**Leia o texto.** As cinco camadas automáticas existem para tornar essa leitura
viável; nenhuma delas garante nada sozinha. A garantia é você.

Preste atenção em:
- **nível** — se vier VERMELHO, o júri externo é recusado pelo código e a
  deliberação roda só com o Claude local. Não é sugestão, é `jurados_permitidos()`.
- **auditor** — `LIBERADO`, `REVISAR` ou `BLOQUEAR`. Auditor que não respondeu
  volta `REVISAR`: falha não libera.
- **nomes próprios não reconhecidos** — o sanitizador lista o que parece nome e
  ele não conhece. Não foram removidos. Confira se algum é real.

### 4.3 — abrir o torneio

    torneio novo 3.1

Isto abre o estado, gera o briefing de novo (aproveita a auditoria em cache se
o texto não mudou) e já entra na execução.

Se quiser mais de uma rodada de síntese: `torneio novo 3.1 --rounds 2`.

### 4.4 — as janelas

Noutro terminal, ou pelo widget da barra:

    rice-torneio janelas       # uma janela por jurado de navegador
    rice-torneio vigia         # o vigia de clipboard, que recolhe as respostas
    rice-torneio alerta        # avisa quando cada IA termina de responder

As janelas são abertas **uma a uma** e o endereço que aparece no compositor é
anotado — a associação janela↔jurado é determinística, não por título de aba
(título muda assim que você envia a primeira mensagem).

### 4.5 — o laço de cada rodada

A rodada é **paralela**: todos os prompts são preparados antes de qualquer
espera, para você colar nas abas de uma vez.

Para cada jurado:

1. `rice-torneio copiar chatgpt-web` — põe o prompt no clipboard e foca a aba.
2. Cole (Ctrl+V) e envie.
3. Quando a resposta terminar, **selecione e copie** o texto da resposta.
4. O vigia de clipboard recolhe sozinho e escreve em `entrada/<rodada>-<jurado>.md`.

O `torneio` fica esperando o arquivo aparecer. Quando os três chegam, a rodada
fecha e a próxima começa.

**A partir do round 2 o prompt encurta.** Com a aba já aberta, o modelo tem o
briefing e a própria resposta anterior no histórico dele — reenviar tudo seria
colar de novo o que já está na tela. Só a mensagem nova é preparada, que é
exatamente o que se faz à mão.

### 4.6 — as fases

    round 1      cada jurado responde sozinho
    round 2      síntese: cada um lê as propostas dos OUTROS, anonimizadas
    (round 2.1)  só se você pediu --rounds 2
    votação      com até 2 desempates

No round 2 a ordem das propostas é embaralhada por jurado, semeada por
(decisão, rodada, quem lê). Dois jurados não veem a mesma sequência — assim não
dá para combinar etiquetas entre eles se um dia forem confrontados.

Empate 1-1-1 não é resolvido por critério arbitrário: roda mais uma síntese,
agora com todos sabendo que ninguém convenceu. Teto de duas tentativas, porque
a terceira não traria informação nova.

### 4.7 — se algo travar

    torneio estado 3.1        # onde parou
    torneio retomar 3.1       # continua de onde estava
    rice-torneio cancelar     # solta quem está esperando você colar
    rice-torneio fechar       # fecha as janelas

Duas falhas seguidas no MESMO jurado abortam a decisão inteira, de propósito: o
estado fica preservado na pasta para você ver o que houve.

---

## Parte 5 — o fim

O sistema escreve `FINAL.md` na pasta do torneio
(`~/.local/share/torneio/<ID>/`) e **para**.

    AGUARDANDO_APROVACAO

Nada entra no `DECISION_REGISTER` sem ato seu. É a condição 5 do ADR-021, e é
por isso que o estado final tem esse nome em vez de "concluído".

Ler o `FINAL.md`, decidir se concorda, e transcrever para o registro da tese —
isso é trabalho seu, e o sistema não tem opinião sobre quando você o faz.
