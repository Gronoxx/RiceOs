> **ENSAIO.** Este texto é público e sintético: não vem do `DECISION_REGISTER`,
> não descreve trabalho inédito e não passou por classificação nem auditoria,
> porque não há nada aqui para proteger. Ele existe só para exercitar o
> encanamento — abrir as abas, entregar o texto, recolher o que você copiou.
> Se você está lendo isto num chat de navegador, a deliberação não é real.

## Contexto

Uma ferramenta de linha de comando escrita em Python consome uma API HTTP de
terceiros que impõe limite de taxa. O servidor responde `429` com um cabeçalho
`Retry-After` em segundos, mas nem sempre: sob carga, às vezes devolve `503`
sem cabeçalho nenhum.

A ferramenta roda em dois regimes muito diferentes. No interativo, uma pessoa
espera no terminal e desiste depois de alguns segundos de silêncio. No
agendado, um temporizador do sistema dispara de madrugada, ninguém está vendo,
e um trabalho que leve dez minutos a mais não incomoda ninguém — mas um que
falhe silenciosamente só é descoberto no dia seguinte.

Hoje não há retentativa alguma: qualquer erro sobe até o usuário. O código
tem um único ponto de saída HTTP, e nenhuma dependência além da biblioteca
padrão.

## Problema

**Decisão a tomar:** qual política de retentativa adotar nesse único ponto de
saída.

Subordinadas, na ordem em que importam:

1. **Backoff.** Exponencial com jitter, ou respeitar `Retry-After` quando ele
   vem e cair no exponencial quando não vem? Se as duas coisas, qual manda
   quando discordam?
2. **Teto.** O limite é por número de tentativas ou por tempo total decorrido?
   Os dois regimes deveriam ter tetos diferentes, ou um teto só é mais honesto?
3. **Quais erros.** Só `429` e `5xx`, ou também erro de conexão e tempo
   esgotado? `4xx` que não seja `429` nunca deve ser retentado — isso é
   consenso ou tem exceção que valha nomear?
4. **Visibilidade.** O que a pessoa no terminal vê enquanto a retentativa
   acontece, e o que fica registrado no regime agendado para que a falha de
   madrugada não seja descoberta só no dia seguinte?

**Critérios pelos quais a resposta será julgada:**

- **Escolhe.** Uma opção explícita por pergunta, com o custo assumido.
  Enumerar prós e contras sem veredito conta como resposta ruim.
- **Proporcionalidade.** Um único mantenedor, biblioteca padrão apenas.
  Recomendação que exija dependência nova ou infraestrutura será rejeitada.
- **Teste de falha.** Diz como se saberia, depois, que a política adotada
  funcionou ou falhou — de preferência algo observável.
- **Escopo negativo.** Diz explicitamente o que não faria, e por quê.
