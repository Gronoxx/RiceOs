# Proposta de emenda ao ADR-021 — transporte por navegador

**Estado:** rascunho, não aplicado. O ADR mora no vault da tese; mexer nele é
ato seu.
**Data:** 2026-08-22

---

## Por que emenda e não decisão nova

O ADR-021 declara três condições de caducidade: a exceção cai *"se o torneio
deixar de usar briefing sanitizado, se passar a enviar arquivos, ou se ganhar
escrita automática no registro de decisões"*.

A mudança para navegador **não aciona nenhuma das três**. Continua saindo só o
briefing sanitizado, continua sem enviar arquivo, continua parando no `FINAL.md`
sem tocar no registro. A autorização sobrevive.

O que mudou foi uma **premissa**, não uma condição: o §3 do documento de origem
dizia "minimizar a superfície de navegador, não otimizá-la", e o transporte por
API existia justamente para reduzi-la. Agora o navegador é a superfície inteira.
Isso precisa ficar escrito, com os riscos que só existem nesse arranjo.

## O que a emenda acrescenta

### Condição 6 — a interação com o serviço é humana

Nenhum componente simula clique, tecla, requisição ou cadência. O sistema
prepara texto, abre janelas do compositor, lê o clipboard e observa pixels da
própria tela. Quem cola e envia é o Gustavo, em toda rodada.

Isto não é detalhe de implementação: é a razão de o caminho por navegador ser
aceitável agora, tendo sido recusado antes. A recusa anterior era de automatizar
a web UI — o que contraria os termos dos provedores e, no desenho original,
exigia fazer automação parecer humana para não ser detectada. Aqui não há o que
disfarçar, porque é humano.

**Se algum dia alguém acrescentar envio automático, esta condição cai e a
exceção cai junto.**

### Condição 7 — classificação por decisão

Todo briefing sai classificado em **verde**, **amarelo** ou **vermelho**, e o
nível governa o júri:

| | O que é | O que sai |
|---|---|---|
| verde | metodologia, engenharia, literatura | contexto cheio |
| amarelo | precisa da forma do trabalho, não dos valores | números por faixa |
| vermelho | participante, integridade, achado inédito, pessoal | **nada** |

Em vermelho, o júri de navegador é recusado **pelo código**, não por disciplina:
`jurados_permitidos()` corta os transportes externos e aborta se sobrar nenhum
jurado local.

Uma lista vermelha declarada (`~/.config/rice/torneio-vermelhos.toml`, fora do
git) **sobe** o nível quando o classificador erra para baixo, e nunca desce.

### Condição 8 — auditoria adversarial antes da conferência

Antes de qualquer briefing amarelo ou verde ficar disponível para colar, um
segundo processo, **sem acesso ao repositório**, recebe só o texto final e tenta
reconstruir instituição, pessoa, achado inédito e participantes. Veredito
`BLOQUEAR` impede; `REVISAR` chega até você.

Isto cobre o que a substituição por regra não cobre, que é **inferência**. Área
+ tipo de instituição + região + ano + tamanho de amostra identifica melhor que
um nome, e não há padrão a casar contra isso.

Falha de auditoria **não** libera: um auditor que não respondeu volta `REVISAR`.

## Riscos novos, que a versão por API não tinha

**Acumulação.** 117 decisões, na mesma conta, ao longo de meses. Cada briefing
pode ser anônimo e o conjunto não ser. Mitigações: chat novo a cada decisão
(nunca continuar thread antiga), rótulos de entidade salgados por decisão — o
que se disse de uma coorte na decisão 1 não se junta ao da decisão 40 — e
histórico/treino desligados na conta.

O sal ajuda na margem e não é a defesa principal. Contra o volume agregado só
valem as três medidas fora do código.

**Atribuição.** Logado numa conta pessoal, o conteúdo fica amarrado à identidade
mesmo perfeitamente anonimizado. Mitigação: perfil de navegador e contas
dedicadas ao torneio.

**Emenda de 27/08/2026 — a mitigação vale para o Qwen, não para o Gemini.**
Decisão do Gustavo, tomada com o custo à vista: o `gemini-web` roda na conta
**pessoal**, com Gemini Pro pago; o `qwen-web` roda em conta dedicada.

O que forçou a mudança foi um modo de falha que esta seção não previa. Nos
planos gratuitos, ChatGPT e Gemini não recusam quando o limite do modelo forte
acaba — eles respondem com um modelo menor e não dizem. Como `modelo` no
`jurados.toml` é rótulo, e quem escolhe é o humano na interface do chat, o
`FINAL.md` registraria uma deliberação de "Gemini 3.1 Pro" que o Flash fez.
Isso não é perda de qualidade: é o registro afirmando algo falso, e o registro
é o produto. Foi o mesmo raciocínio que tirou o `chatgpt-web` da titularidade
no mesmo dia.

Assumido em troca: **o corpus das decisões fica associado à identidade real do
Gustavo do lado do Google**, com alta confiança e ao longo de meses. Três coisas
sustentam essa escolha, e nenhuma sozinha:

1. A separação por conta nova já era **parcial**: a verificação por telefone
   liga a conta dedicada à pessoal do lado do provedor, num passo.
2. A conta dedicada é a mais fraca das camadas deste sistema. As outras cinco
   agem sobre o *conteúdo* — classificação, lista vermelha, sanitização,
   auditoria adversarial, conferência humana — e foram elas que barraram a
   decisão `3.1` em 27/08/2026, com o auditor reconstruindo o achado inédito.
   A conta só esconde *quem perguntou*.
3. É a única camada cujo preço é pago em qualidade de deliberação.

**Isto não dispensa desligar a Atividade dos apps Gemini na conta pessoal.**
Sem isso, o arranjo perde a metade que ainda protege: o conteúdo deixa de ser
efêmero e passa a alimentar histórico e treino, agora sob o nome do autor.
A mitigação de **acumulação** — chat novo por decisão, rótulos salgados — segue
valendo palavra por palavra, e fica mais importante, não menos.

**Clipboard.** O briefing e as respostas passam pelo clipboard, e um gerenciador
de histórico guarda ambos. É local, não é invisível.

## O que fica igual

Condições 1 a 5 do ADR-021 seguem valendo palavra por palavra: só o briefing
sanitizado sai; a sanitização roda sempre e não tem como desligar; conferência
humana antes do primeiro envio; o jurado Claude é o único com acesso ao
repositório e roda travado em leitura; nada volta ao registro sem ato seu.

## Propagação, se você aceitar

- `hub/adr/ADR-021-torneio-ia-excecao-privacidade.md`: acrescentar as condições
  6, 7 e 8 e a seção de riscos novos.
- A tabela de transportes do §3 passa a listar `manual` como o caminho
  principal, com API e navegador automatizado registrados como recusados e por
  quê.
- `CLAUDE.md` não muda: o ponteiro na linha da regra T1 continua correto.
