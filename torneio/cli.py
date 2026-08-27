#!/usr/bin/env python3
"""torneio — deliberacao multi-modelo sobre decisoes da tese.

    torneio novo <ID> [--jurados a,b,c] [--rounds 1|2]
    torneio briefing <ID> [--so-preview]
    torneio rodar <ID>
    torneio retomar <ID>
    torneio estado [<ID>]
    torneio jurados            quem joga, por qual via, e se esta' utilizavel
    torneio testar [jurado]    manda uma pergunta real e ve se responde
    torneio ensaio [--jurados a,b] [--so-checagem]
                               exercita o caminho de navegador com um briefing
                               publico — abas, clipboard, vigia. Nada da tese.
    torneio host <jurado> <url>  troca o endpoint de um jurado de API
    torneio noturno            so' jurados que respondem sem voce (hoje: Claude)

COMO O JURI FUNCIONA HOJE

Tres vias, e a do meio e' a principal:

    local       `claude -p` dentro do repositorio, travado em leitura
    navegador   o sistema prepara o texto, VOCE cola no chat e traz a resposta
    api         chave propria; sobrou dos experimentos, nao e' o caminho

O jurado de navegador existe porque pela web voce usa os modelos completos —
Gemini 3.1 Pro, GPT-5, Kimi K3 — de graca, e porque nenhum clique, tecla ou
requisicao e' simulado: a interacao com o servico e' humana do inicio ao fim.
O lado grafico disso (abas, clipboard, alerta) mora no `rice-torneio`.

A rodada e' PARALELA: os prompts dos jurados sao todos preparados antes de
qualquer espera, para voce colar nas tres abas de uma vez em vez de esperar uma
terminar para a proxima comecar.

O QUE PROTEGE O QUE SAI

    1. o briefing e' GERADO ja' no nivel de abstracao certo, com numeros por
       faixa em vez de valor exato   (INSTRUCAO_BRIEFING, aqui)
    2. classificacao verde/amarelo/vermelho por decisao; em vermelho o juri
       externo e' recusado pelo codigo   (`jurados_permitidos`)
    3. uma lista vermelha declarada SOBE o nivel quando 2 erra para baixo
       (~/.config/rice/torneio-vermelhos.toml)
    4. substituicao de literais e deteccao de nome proprio sobrevivente
       (sanitizar.py)
    5. auditoria adversarial: um segundo processo, sem acesso ao repositorio,
       tenta reconstruir quem/onde/o que a partir do texto final (auditor.py)
    6. voce le' o texto antes de colar   (`briefing --so-preview`)

Nenhuma das cinco primeiras garante nada sozinha. A sexta e' a garantia; as
outras existem para que ler seja viavel.

O sistema entrega FINAL.md e PARA. Nada entra no DECISION_REGISTER sem ato
humano — condicao 5 do ADR-021.
"""

from __future__ import annotations

import concurrent.futures as cf
import hashlib
import json
import os
import re
import shutil
import subprocess
import sys
import time
import tomllib
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import adaptadores          # noqa: E402
import auditor              # noqa: E402
import sanitizar            # noqa: E402
import torneio as T         # noqa: E402

BOLD = "\033[1m"; DIM = "\033[2m"; RESET = "\033[0m"
RED = "\033[31m"; YELLOW = "\033[33m"; GREEN = "\033[32m"; BLUE = "\033[34m"


def erro(msg: str) -> int:
    print(f"{RED}{msg}{RESET}", file=sys.stderr)
    return 1


# ── briefing ─────────────────────────────────────────────────────────────────

INSTRUCAO_BRIEFING = """\
Você está preparando o briefing de uma deliberação técnica sobre o item {ident}
do DECISION_REGISTER desta tese.

Este texto vai para modelos de IA de terceiros, colado em chats de navegador
por um pesquisador de pós-graduação cujo trabalho ainda NÃO foi publicado. Os
provedores podem treinar com o que recebem. Trate cada frase como pública e
permanente.

## Passo 1 — classifique antes de escrever

Leia o item e suas dependências e decida o nível de exposição. A classificação
governa como você escreve o resto; não é rótulo decorativo no fim.

**VERDE** — metodologia, engenharia ou literatura. Nenhum dado seu, nenhum
resultado inédito. "Qual correção para múltiplas comparações neste desenho",
"como estruturar um cache de recuperação". Escreva com contexto cheio.

**AMARELO** — precisa da FORMA do seu trabalho, e a forma pode ser dita sem
entregar a contribuição: que classes de componente existem, que tipo de dado
circula, em que ordem de grandeza. Escreva com os números generalizados,
conforme o passo 3.

**Cuidado com o que "forma" quer dizer.** Num trabalho cuja contribuição é
arquitetural, a forma É o achado: a lista nominal das camadas, os operadores
que cada uma usa, o acoplamento entre elas e a justificativa causal de cada
mecanismo distintivo bastam para um grupo concorrente reimplementar o
esqueleto. Desidratar os números não protege nada nesse caso — quem quer
perseguir o trabalho precisa da estrutura, não das magnitudes, ainda mais
quando o próprio texto declara que as magnitudes não estão calibradas.

Teste: se um leitor competente da área conseguisse **reimplementar o esqueleto**
a partir do que você escreveu, você escreveu vermelho com rótulo amarelo.

**Reprovar nesse teste não significa subir para VERMELHO.** Quase sempre
significa que você descreveu a forma sem a pergunta precisar dela. Volte ao
Problema, veja de quais subperguntas a forma é premissa, e escreva só isso.
VERMELHO é para quando a pergunta **não existe** sem a forma.

**VERMELHO** — qualquer um destes, sem discussão e sem ponderação caso a caso:
- dado de participante humano, ou qualquer coisa sob protocolo de ética
  aprovado ou em submissão (CEP/CONEP, TCLE, consentimento);
- o achado inédito que constitui a contribuição original, a ponto de outro
  grupo poder persegui-lo se lesse isto — **inclusive quando o achado é uma
  forma e não um número**: a arquitetura, o acoplamento entre componentes e a
  razão de cada mecanismo distintivo. "Não escrevi os valores" não rebaixa
  isto para amarelo;
- resultado de avaliação ainda não publicado, com números que sustentem uma
  reivindicação de prioridade;
- assunto pessoal identificável — candidatura, bolsa, saúde, conflito.

Em VERMELHO o briefing fica nesta máquina e a deliberação roda só com o jurado
que lê o repositório localmente. Escreva assim mesmo: o texto continua útil
aqui dentro.

**Na dúvida entre dois níveis, escolha o mais restritivo.** Errar para cima
custa uma deliberação com menos jurados; errar para baixo não tem volta.

## Passo 2 — escreva

Documento AUTOCONTIDO em Markdown, com exatamente duas seções:

### Contexto
O que um pesquisador competente da área, que nunca viu este repositório,
precisa saber para opinar com propriedade.

### Problema
A pergunta a ser decidida, sem ambiguidade, e os critérios pelos quais uma boa
resposta será julgada.

## Passo 2.5 — pode o que a pergunta não usa

Releia o Contexto com uma pergunta em mãos, parágrafo por parágrafo e número
por número: **qual das subperguntas do Problema muda de resposta se eu apagar
isto?**

Se a resposta for "nenhuma", apague. Não é economia de espaço. Cada detalhe
inútil é uma pista, e a soma das pistas identifica muito melhor que qualquer
uma delas sozinha — que é exatamente o modo de falha que a substituição por
regra não pega. Quatro categorias respondem "nenhuma" quase sempre:

- **citações-âncora** — nomear autores e constantes de literatura fixa
  subárea, década e linhagem teórica. Se o júri não precisa discutir a
  literatura para decidir, "uma minoria dos parâmetros tem respaldo publicado"
  diz o necessário sem a âncora;
- **contagens e cronologia** — quantos documentos, quantos parâmetros, há
  quantos meses, ao longo de quanto tempo. Formam assinatura cruzável com
  qualquer versão futura do trabalho e quase nunca mudam uma recomendação;
- **perfil do autor** — mantenedor único, sem equipe, sem automação. Guarde o
  que é restrição de proporcionalidade, que o júri precisa para não recomendar
  o que exige uma equipe, e descarte a cronologia e o resto;
- **decisões adjacentes ainda abertas** — descrevê-las entrega o próximo passo
  do trabalho e o desenho da comparação. "Há uma decisão de modelagem em
  aberto, de impacto localizado" basta para o júri saber que existe;
- **o desenho empírico futuro** — com quem os dados serão coletados, quando,
  em que turma, sob que protocolo. Isto quase nunca é premissa de uma pergunta
  de engenharia ou de governança, e é a pista mais cara que existe: o perfil de
  uma coorte futura é deduzível mesmo quando nenhum dado existe ainda. "A
  calibração empírica depende de dados que ainda não existem" carrega tudo o
  que o júri precisa; a natureza da coleta, não.

**Uma advertência sobre como isto NÃO deve ser usado.** Existe uma lista
declarada de material vedado que sobe o nível do briefing automaticamente
quando ela aparece no texto. Se você reprovar nela, a correção é apagar o
detalhe por não ser necessário — nunca dizer a mesma coisa com outras palavras
para passar despercebido. Uma frase reescrita para escapar da lista continua
entregando o que a lista existe para reter, e agora sem ninguém vigiando. Se o
detalhe for mesmo necessário à pergunta, a resposta certa é VERMELHO: o
briefing fica na máquina e delibera quem lê o repositório localmente.

## Passo 3 — as regras que não são negociáveis

**Reescreva, não copie.** Nunca cole trecho bruto de arquivo, caminho, nome de
arquivo ou link do Obsidian.

**Números.** Em VERDE, números de literatura publicada vão como estão. Em
AMARELO, todo número que venha do SEU trabalho vira faixa ou ordem de grandeza:
"n≈240" vira "duas a três centenas"; "62,4% de retenção" vira "retenção na casa
de 60%"; "ganho de 0,31 de tamanho de efeito" vira "ganho pequeno a moderado".
Nenhuma recomendação metodológica muda por causa disso.

**Se você precisar do valor exato para a pergunta fazer sentido, isso é sinal
de VERMELHO** — não é licença para incluir o valor.

**Pessoas.** Não escreva nome de pessoa nem de instituição ligada ao autor: use
o papel ("o orientador", "a universidade", "o departamento"). **Autor de
trabalho publicado é exceção e FICA** — "Corbett e Anderson (1995)" é
referência bibliográfica, já é público, e apagá-la não protege ninguém, só
impede o júri de discutir a literatura.

**Cuidado com a inferência, não só com o literal.** Área + tipo de instituição
+ região + ano + tamanho de amostra identifica melhor que um nome. Se a soma
dos detalhes aponta para uma instituição específica, tire detalhe até deixar de
apontar — mesmo que nenhum deles, sozinho, seja secreto.

**Se algo essencial não puder ser dito**, escreva explicitamente que existe uma
restrição e siga sem o detalhe. Um júri que sabe que há uma restrição delibera
melhor que um júri enganado.

## Formato exato da saída

Sem preâmbulo e sem despedida. Comece na primeira linha por:

CLASSIFICACAO: VERDE|AMARELO|VERMELHO
MOTIVO: uma linha dizendo por quê

Depois uma linha em branco e o documento, começando em "## Contexto".
"""

RE_CLASSIFICACAO = re.compile(
    r"^\s*CLASSIFICACAO:\s*(VERDE|AMARELO|VERMELHO)\s*$"
    r"(?:\s*^\s*MOTIVO:\s*(.*?)\s*$)?",
    re.M | re.I)


VERMELHOS = Path.home() / ".config" / "rice" / "torneio-vermelhos.toml"


def linha_vermelha(ident: str, texto: str) -> str:
    """Motivo pelo qual esta decisao e' vermelha, ou "" se nao for.

    Duas formas de casar, e a segunda e' a que importa mais:

    - **por identificador** — a decisao ja' e' conhecida como delicada;
    - **por padrao no texto** — o briefing MENCIONA algo que nao pode sair, o
      que pega o caso mais traicoeiro de todos: a decisao aparentemente tecnica
      que puxa, por dependencia, um pedaco de material sensivel para dentro do
      contexto. Nenhuma lista de identificadores prevê isso, porque a decisao
      em si e' inocente.

    Arquivo ausente NAO e' erro: quem nunca escreveu a lista fica com o
    classificador sozinho, que ja' e' o comportamento anterior. O que o arquivo
    faz e' acrescentar uma trava, nunca afrouxar.
    """
    if not VERMELHOS.exists():
        return ""
    try:
        with VERMELHOS.open("rb") as fh:
            regras = tomllib.load(fh)
    except (OSError, tomllib.TOMLDecodeError) as e:
        # Lista ilegivel e' pior que lista ausente: o usuario acha que esta'
        # protegido e nao esta'. Falha para o lado seguro.
        return f"lista vermelha ilegivel ({e}) — tratado como vermelho"

    motivo = (regras.get("decisoes") or {}).get(ident)
    if motivo:
        return motivo
    for rx in (regras.get("padroes") or {}).get("regex", []):
        try:
            if re.search(rx, texto, re.I):
                return f"o briefing menciona material vedado (/{rx}/)"
        except re.error:
            continue
    return ""


def separar_classificacao(bruto: str) -> tuple[str, str, str]:
    """Extrai (nivel, motivo, corpo) da saida do gerador.

    O cabecalho e' retirado do corpo de proposito: ele e' instrucao interna, e
    mandar "CLASSIFICACAO: AMARELO" junto do briefing so' informaria ao juri
    externo que existe material mais sensivel em algum lugar.

    Cabecalho ausente NAO vira VERDE por omissao. Um gerador que nao classificou
    e' um gerador que nao seguiu a instrucao, e o unico palpite seguro sobre um
    texto que ninguem avaliou e' o mais restritivo.
    """
    m = RE_CLASSIFICACAO.search(bruto)
    if not m:
        return T.VERMELHO, ("gerador nao classificou o briefing — assumido "
                            "VERMELHO por omissao"), bruto.strip()
    nivel = m.group(1).upper()
    motivo = (m.group(2) or "").strip()
    corpo = (bruto[:m.start()] + bruto[m.end():]).strip()
    return nivel, motivo, corpo


def gerar_briefing(e: T.Estado) -> str:
    j = adaptadores.carregar_jurados()["claude"]
    prompt = INSTRUCAO_BRIEFING.format(ident=e.ident)
    texto, sessao = adaptadores.enviar(j, prompt, e.sessoes.get("claude"))
    if sessao:
        e.sessoes["claude"] = sessao
    return texto


COR_NIVEL = {T.VERDE: GREEN, T.AMARELO: YELLOW, T.VERMELHO: RED}


def _auditar_com_cache(e: T.Estado, texto: str) -> auditor.Veredito:
    """Audita, reaproveitando o veredito quando o texto nao mudou.

    Cada auditoria e' uma chamada de modelo. Rodar `briefing --so-preview` tres
    vezes para reler o mesmo texto nao deve custar tres auditorias — mas mudar
    uma virgula tem de custar uma nova, entao a chave e' o hash do texto, nao a
    existencia do arquivo.
    """
    arq = e.pasta / "00-auditoria.json"
    chave = hashlib.sha256(texto.encode()).hexdigest()[:16]
    if arq.exists():
        try:
            d = json.loads(arq.read_text())
            if d.get("chave") == chave:
                return auditor.Veredito(
                    veredito=d["veredito"], justificativa=d["justificativa"],
                    eixos=d.get("eixos", {}), sugestoes=d.get("sugestoes", []))
        except (json.JSONDecodeError, KeyError):
            pass
    v = auditor.auditar(texto)
    e.pasta.mkdir(parents=True, exist_ok=True)
    arq.write_text(json.dumps(
        {"chave": chave, "quando": T.agora(), "veredito": v.veredito,
         "justificativa": v.justificativa, "eixos": v.eixos,
         "sugestoes": v.sugestoes}, indent=2, ensure_ascii=False))
    return v


def cmd_briefing(args: list[str]) -> int:
    if not args:
        return erro("uso: torneio briefing <ID> [--so-preview]")
    ident, preview = args[0], "--so-preview" in args

    e = T.carregar(ident) or T.Estado(ident=ident, criado_em=T.agora())
    print(f"{DIM}gerando briefing de {ident} pelo Claude no repositorio…{RESET}")
    try:
        bruto = gerar_briefing(e)
    except adaptadores.Falha as f:
        return erro(f"falha ao gerar briefing: {f}")

    nivel, motivo, corpo = separar_classificacao(bruto)

    # A lista vermelha SOBE o nivel, nunca desce. Um classificador que diz VERDE
    # sobre uma decisao marcada nao ganha a discussao — a assimetria e'
    # deliberada, porque os dois erros nao custam a mesma coisa.
    trava = linha_vermelha(ident, corpo)
    if trava and nivel != T.VERMELHO:
        print(f"{RED}lista vermelha sobrepos a classificacao{RESET} "
              f"{DIM}({nivel} → VERMELHO){RESET}")
        T.registrar(e, "nivel_elevado", de=nivel, para=T.VERMELHO, motivo=trava)
        nivel, motivo = T.VERMELHO, trava

    # A semente do sal e' o identificador da decisao: os rotulos de entidade
    # ficam estaveis entre as rodadas deste torneio e diferentes do proximo.
    try:
        limpo = sanitizar.sanitizar(corpo, semente=ident)
    except sanitizar.Impedido as f:
        return erro(f"SANITIZACAO IMPEDIU O ENVIO: {f}")

    achados = sanitizar.suspeitas(limpo)

    # O auditor so' faz sentido quando o texto VAI SAIR. Em VERMELHO ele fica
    # nesta maquina e a pergunta "da' para reconstruir isto de fora?" nao se
    # aplica — rodar seria pagar uma chamada por nada.
    ver = None
    if T.permite_externo(nivel):
        print(f"{DIM}auditando o texto sanitizado (sem acesso ao repositorio)…{RESET}")
        ver = _auditar_com_cache(e, limpo)

    cor = COR_NIVEL.get(nivel, "")
    print(f"\n{BOLD}nivel:{RESET} {cor}{nivel}{RESET}"
          + (f" {DIM}— {motivo}{RESET}" if motivo else ""))
    if nivel == T.VERMELHO:
        print(f"{RED}este briefing NAO sai da maquina.{RESET} A deliberacao "
              f"roda so' com o jurado que le' o repositorio localmente.")

    if ver is not None:
        cor_v = {"LIBERADO": GREEN, "REVISAR": YELLOW, "BLOQUEAR": RED}[ver.veredito]
        print(f"{BOLD}auditor:{RESET} {cor_v}{ver.veredito}{RESET}")
        for linha in ver.resumo()[1:]:
            print(f"  {DIM}{linha}{RESET}" if linha.startswith("  ·") else linha)
        if ver.justificativa:
            print(f"  {DIM}{ver.justificativa}{RESET}")

    if achados:
        print(f"{BOLD}nomes proprios nao reconhecidos{RESET} "
              f"{DIM}(nao foram removidos — confira se algum e' real){RESET}")
        for termo, n in achados:
            print(f"  {YELLOW}?{RESET} {n}x {termo}")

    if preview:
        print(f"\n{BOLD}── texto que sairia desta maquina ──{RESET}\n")
        print(limpo)
        print(f"\n{BOLD}── o que a sanitizacao mudou ──{RESET}")
        for a in sanitizar.diagnostico(corpo, semente=ident):
            print(f"  · {a}")
        print(f"\n{YELLOW}nada foi enviado.{RESET}")
        return 0

    # O auditor e' o unico portao automatico que IMPEDE. A sanitizacao ja'
    # impediu antes dele, por outros motivos; a conferencia humana vem depois.
    if ver is not None and ver.bloqueia:
        return erro(
            f"AUDITOR BLOQUEOU: {ver.justificativa}\n"
            f"reconstruiu: {', '.join(ver.reconstruiu) or '—'}\n"
            "Regenere o briefing com mais abstracao, ou classifique a decisao "
            "como VERMELHA e rode so' com o jurado local.\n"
            f"detalhes em {e.pasta / '00-auditoria.json'}")

    e.fase = "BRIEFING"
    e.nivel = nivel
    if ver is not None:
        e.auditoria = {"veredito": ver.veredito,
                       "reconstruiu": ver.reconstruiu,
                       "justificativa": ver.justificativa}
    T.gravar(e)
    (e.pasta / "00-briefing.md").write_text(limpo)
    T.registrar(e, "briefing", caracteres=len(limpo), nivel=nivel,
                motivo=motivo, suspeitas=[t for t, _ in achados],
                auditoria=e.auditoria)
    print(f"\n{GREEN}briefing gravado{RESET} em {e.pasta / '00-briefing.md'}")
    if ver is not None and ver.veredito == "REVISAR":
        print(f"{YELLOW}o auditor pediu revisao.{RESET} Leia com "
              f"`torneio briefing {ident} --so-preview` antes de colar em "
              f"qualquer chat.")
    return 0


# ── ciclo ────────────────────────────────────────────────────────────────────

def rodada(e: T.Estado, nome_fase: str, sub: str,
           montar) -> dict[str, str]:
    """Consulta todos os jurados numa fase, em paralelo, e devolve as respostas.

    `montar(nome)` devolve o prompt daquele jurado — texto simples ou lista de
    mensagens. Cada um recebe algo diferente: a propria proposta vai no
    historico da conversa, e so' as dos OUTROS vem no corpo da mensagem.

    **Por que paralelo.** Com jurados de navegador, sequencial destruiria o
    fluxo: voce colaria no Gemini, esperaria ele terminar, so' entao o prompt do
    ChatGPT seria escrito. Na mao voce faz o contrario — cola nos tres, vai
    fazer outra coisa, volta e recolhe. Os prompts sao todos preparados ANTES de
    qualquer espera, que e' o que torna esse fluxo possivel; e o Claude, que
    demora minutos, roda junto em vez de atrasar a fila.

    `montar(nome)` e' chamado aqui na thread principal, de proposito: ele
    alimenta o mapa de anonimato do chamador, e chamar de dentro das threads
    tornaria a ordem de escrita nesse mapa dependente do escalonador.
    """
    e.fase = nome_fase
    T.gravar(e)
    respostas: dict[str, str] = {}
    pendentes: list[tuple[str, Path, object]] = []

    for nome in e.jurados:
        destino = e.pasta / sub / f"{nome}.md"
        if destino.exists():
            # Retomada: o que ja' foi respondido nao se pergunta de novo.
            respostas[nome] = destino.read_text()
            print(f"  {DIM}{nome}: ja' respondido, reaproveitando{RESET}")
            continue
        pendentes.append((nome, destino, montar(nome)))

    if not pendentes:
        return respostas

    manuais = [n for n, _, _ in pendentes if _e_manual(n)]
    if manuais:
        print(f"  {BLUE}prompts prontos para colar{RESET} — {', '.join(manuais)}"
              f"  {DIM}(pasta: {e.pasta / 'pendente'}){RESET}")

    cancelar = e.pasta / "cancelar"
    cancelar.unlink(missing_ok=True)
    erro_fatal: list[Exception] = []

    with cf.ThreadPoolExecutor(max_workers=len(pendentes)) as pool:
        futuros = {pool.submit(T.consultar, e, n, pr, d): n
                   for n, d, pr in pendentes}
        for fut in cf.as_completed(futuros):
            nome = futuros[fut]
            try:
                texto = fut.result()
            except Exception as ex:          # noqa: BLE001 — reerguido abaixo
                erro_fatal.append(ex)
                print(f"  {nome}: {RED}{ex}{RESET}")
                # Sem isto, os outros jurados manuais ficariam esperando ate' o
                # tempo limite por uma rodada que ja' morreu.
                cancelar.touch()
                continue
            respostas[nome] = texto
            print(f"  {nome}: {GREEN}ok{RESET} ({len(texto)} car.)")

    cancelar.unlink(missing_ok=True)
    if erro_fatal:
        raise erro_fatal[0]
    return respostas


def _e_manual(nome: str) -> bool:
    j = adaptadores.carregar_jurados().get(nome)
    return bool(j and j.transporte == "manual")


def jurados_permitidos(e: T.Estado) -> list[str]:
    """Filtra o juri conforme o nivel de exposicao da decisao.

    Este e' o ponto onde a classificacao deixa de ser rotulo e passa a impedir
    alguma coisa. Em VERMELHO so' sobrevivem os transportes que NAO tiram o
    texto da maquina — hoje, o `claude-cli`, que le' o repositorio localmente.

    A filtragem e' barulhenta de proposito: cortar jurados em silencio faria o
    documento final sair com menos deliberacao do que quem o le' imagina.
    """
    if T.permite_externo(e.nivel):
        return e.jurados

    todos = adaptadores.carregar_jurados()
    locais, cortados = [], []
    for nome in e.jurados:
        j = todos.get(nome)
        (locais if j and j.transporte == "claude-cli" else cortados).append(nome)

    if cortados:
        print(f"{RED}decisao VERMELHA{RESET} — {len(cortados)} jurado(s) "
              f"externo(s) fora: {', '.join(cortados)}")
        print(f"{DIM}o briefing nao sai desta maquina; delibera quem le' o "
              f"repositorio localmente.{RESET}")
        T.registrar(e, "juri_reduzido", nivel=e.nivel, cortados=cortados,
                    mantidos=locais)
    if not locais:
        raise T.Abortado(
            "decisao VERMELHA sem nenhum jurado local. Acrescente o jurado "
            "`claude` ou reclassifique a decisao.")
    return locais


def executar(e: T.Estado) -> int:
    briefing = (e.pasta / "00-briefing.md").read_text()

    # O nivel manda no juri, e nao o contrario. Se o briefing foi classificado
    # VERMELHO depois de o torneio ter sido aberto com tres jurados, quem sai
    # sao os jurados.
    e.jurados = jurados_permitidos(e)
    T.gravar(e)

    print(f"\n{BOLD}round 1{RESET} — cada jurado responde sozinho")
    r1 = rodada(e, "ROUND_1", "r1",
                lambda _n: T.modelo("r1.md", briefing=briefing))

    anteriores, n_sintese = r1, max(1, min(2, e.rounds))
    for i in range(n_sintese):
        fase = "ROUND_2" if i == 0 else "ROUND_2_1"
        sub = "r2" if i == 0 else "r21"
        print(f"\n{BOLD}{fase.lower().replace('_', ' ')}{RESET} — sintese")

        # Um mapa por jurado: cada um ve' as propostas dos OUTROS, e a ordem
        # embaralhada e' semeada por (decisao, rodada, quem le'), entao dois
        # jurados nao veem a mesma sequencia — o que impede combinar etiquetas
        # entre eles se um dia forem confrontados.
        mapas = {}
        passadas = dict(anteriores)

        def montar(nome, _b=briefing, _p=passadas, _s=sub):
            texto, mapa = T.anonimizar(_p, f"{e.ident}:{_s}:{nome}", exceto=nome)
            mapas[nome] = mapa
            return T.conversa(T.modelo("r1.md", briefing=_b), _p.get(nome, ""),
                              T.modelo("r2.md", respostas=texto))

        anteriores = rodada(e, fase, sub, montar)
        T.registrar(e, "anonimato", rodada=sub, mapas=mapas)

    # ── votacao, com desempate ──────────────────────────────────────────────
    # Empate 1-1-1 e' raro mas possivel, e significa que a deliberacao nao
    # convergiu. Em vez de escolher no criterio de desempate — que e'
    # arbitrario e produziria um documento final sem respaldo —, roda mais uma
    # sintese: os jurados leem as propostas de novo, agora sabendo que ninguem
    # convenceu, e votam outra vez.
    #
    # O teto de duas tentativas existe porque a terceira nao traria informacao
    # nova: se dois rounds extras nao moveram ninguem, as posicoes estao
    # firmes, e ai' o desempate registrado e' a resposta honesta.
    MAX_DESEMPATES = 2
    vencedor = ""
    contagem: dict = {}
    empate = False

    for tentativa in range(MAX_DESEMPATES + 1):
        rotulo = "votacao" if tentativa == 0 else f"votacao (desempate {tentativa})"
        sufixo = "" if tentativa == 0 else f"{tentativa}"
        print(f"\n{BOLD}{rotulo}{RESET}")

        mapas_voto = {}
        finais = dict(anteriores)

        def montar_voto(nome, _b=briefing, _p=finais, _t=tentativa):
            texto, mapa = T.anonimizar(_p, f"{e.ident}:voto{_t}:{nome}", exceto=nome)
            mapas_voto[nome] = mapa
            return T.conversa(T.modelo("r1.md", briefing=_b), _p.get(nome, ""),
                              T.modelo("votacao.md", respostas=texto))

        votos = rodada(e, "VOTACAO", "voto" + sufixo, montar_voto)
        T.registrar(e, "anonimato", rodada="voto" + sufixo, mapas=mapas_voto)

        vencedor, contagem = T.apurar(votos, mapas_voto)
        if not vencedor:
            e.fase = "ABORTADO"
            e.motivo_aborto = "votacao sem vencedor apurado"
            T.gravar(e)
            T.notificar("Torneio sem vencedor", f"{e.ident}: ninguem convergiu",
                        "critical")
            return erro("votacao nao produziu vencedor — veja voto*/*.md")

        empate = T.houve_empate(contagem)
        placar = ", ".join(f"{k}={v}" for k, v in sorted(contagem.items()))
        if not empate:
            print(f"  vencedora: {BOLD}{vencedor}{RESET} {DIM}({placar}){RESET}")
            break

        T.registrar(e, "empate", tentativa=tentativa, contagem=contagem)
        if tentativa < MAX_DESEMPATES:
            print(f"  {YELLOW}empate{RESET} {DIM}({placar}){RESET} — "
                  f"mais uma sintese antes de votar de novo")
            # Sintese extra: as posicoes voltam a se misturar antes da proxima
            # votacao. Sem isso, revotar sobre o mesmo texto so' repetiria o
            # mesmo placar.
            extra = f"r2d{tentativa + 1}"
            passadas = dict(anteriores)

            def montar_extra(nome, _b=briefing, _p=passadas, _s=extra):
                texto, _m = T.anonimizar(_p, f"{e.ident}:{_s}:{nome}", exceto=nome)
                return T.conversa(T.modelo("r1.md", briefing=_b), _p.get(nome, ""),
                                  T.modelo("r2.md", respostas=texto))

            anteriores = rodada(e, "ROUND_2_1", extra, montar_extra)
        else:
            print(f"  {YELLOW}empate persistente{RESET} {DIM}({placar}){RESET} — "
                  f"as posicoes estao firmes.\n           "
                  f"Seguindo com {vencedor} por desempate. Vale ler os votos "
                  f"antes de aprovar.")

    e.vencedora = vencedor
    T.registrar(e, "apuracao", vencedor=vencedor, contagem=contagem,
                empate=empate)

    print(f"\n{BOLD}documento final{RESET}")
    e.fase = "FINAL"
    T.gravar(e)
    justificativas = "\n\n---\n\n".join(
        f"### Voto de um jurado\n\n{v.strip()}" for v in votos.values())
    final = T.consultar(e, vencedor,
                        T.modelo("final.md", briefing=briefing,
                                 vencedora=anteriores[vencedor],
                                 justificativas=justificativas),
                        e.pasta / "FINAL.md")

    e.fase = "AGUARDANDO_APROVACAO"
    T.gravar(e)
    T.notificar("Torneio concluido",
                f"{e.ident}: FINAL.md pronto"
                + (" — SEM consenso, decidido por desempate" if empate
                   else " para aprovacao"),
                "critical" if empate else "normal")
    print(f"\n{GREEN}pronto.{RESET} {e.pasta / 'FINAL.md'} "
          f"({len(final)} caracteres)")
    print(f"{DIM}nada foi escrito no DECISION_REGISTER — a aprovacao e' sua.{RESET}")
    return 0


def cmd_novo(args: list[str]) -> int:
    if not args:
        return erro("uso: torneio novo <ID> [--jurados a,b,c] [--rounds 1|2]")
    ident = args[0]
    # A pasta do ensaio e' apagada e recriada a cada `torneio ensaio`. Se uma
    # decisao de verdade pudesse morar nela, uma deliberacao inteira sumiria
    # sem aviso na proxima vez que alguem quisesse testar o clipboard.
    if ident == IDENT_ENSAIO:
        return erro(f"`{IDENT_ENSAIO}` e' identificador reservado — "
                    f"e' a pasta do `torneio ensaio`, apagada a cada execucao.")

    todos = adaptadores.carregar_jurados()
    nomes = [n for n, j in todos.items() if j.titular]
    rounds = 1
    for i, a in enumerate(args):
        if a == "--jurados" and i + 1 < len(args):
            nomes = [n.strip() for n in args[i + 1].split(",")]
        if a == "--rounds" and i + 1 < len(args):
            rounds = int(args[i + 1])

    faltando = [n for n in nomes if n not in todos]
    if faltando:
        return erro(f"jurado(s) inexistente(s): {', '.join(faltando)}")
    if len(nomes) % 2 == 0:
        print(f"{YELLOW}aviso: {len(nomes)} jurados — numero par empata "
              f"na votacao.{RESET}")

    e = T.Estado(ident=ident, jurados=nomes, rounds=rounds, criado_em=T.agora())
    T.gravar(e)
    T.registrar(e, "aberto", jurados=nomes, rounds=rounds)
    print(f"{GREEN}torneio {ident} aberto{RESET} — jurados: {', '.join(nomes)} "
          f"· rodadas de sintese: {rounds}")

    if cmd_briefing([ident]) != 0:
        return 1
    e = T.carregar(ident)
    try:
        return executar(e)
    except T.Abortado as f:
        e.fase = "ABORTADO"
        e.motivo_aborto = str(f)
        T.gravar(e)
        T.registrar(e, "abortado", motivo=str(f))
        T.notificar("Torneio abortado", f"{ident}: {f}", "critical")
        return erro(f"ABORTADO: {f}\nestado preservado em {e.pasta}")


# ── ensaio ───────────────────────────────────────────────────────────────────
#
# O caminho de navegador tem pecas moveis que o resto do sistema nao tem — o
# compositor, o clipboard, a notificacao — e testa-las com uma decisao de
# verdade custa caro: o briefing passa pelo Claude local, passa pelo auditor, e
# no fim um texto da tese vai parar no chat de um terceiro so' para descobrir
# que a janela nao foi associada.
#
# O ensaio tira o conteudo da equacao e deixa o encanamento. O briefing e' um
# texto publico versionado aqui do lado, o nivel e' VERDE por construcao (nao
# ha' o que classificar nem o que auditar) e a rodada e' UMA — sem sintese, sem
# votacao, sem FINAL.md, porque nenhuma dessas coisas ensina nada sobre canos.
#
# O que NAO e' de mentira: a `rodada()` e' a mesma, o adaptador manual e' o
# mesmo, os arquivos caem nos mesmos lugares. Um ensaio que passe prova o
# caminho por onde a decisao real vai andar.
#
# E funciona deslogado. Para o vigia, "resposta" e' qualquer texto com pelo
# menos 40 caracteres copiado de dentro da aba certa — nao e' preciso ter conta
# em servico nenhum para descobrir se o clipboard chega ao arquivo certo.

IDENT_ENSAIO = "ensaio"
ENSAIO_MD = Path(__file__).parent / "ensaio.md"


def _navegador() -> str:
    """O mesmo criterio do `rice-torneio`, repetido aqui de proposito.

    Importar aquele arquivo daqui seria pior: ele e' um script de desktop, com
    efeitos no import, e o `torneio` roda tambem onde nao ha' compositor.
    """
    return os.environ.get("RICE_TORNEIO_NAVEGADOR") or (
        "rice-zen-torneio" if shutil.which("rice-zen-torneio") else "zen-browser")


def _rodando(marca: str) -> bool:
    try:
        r = subprocess.run(["pgrep", "-f", marca], capture_output=True, timeout=5)
        return r.returncode == 0 and bool(r.stdout.strip())
    except (FileNotFoundError, subprocess.TimeoutExpired):
        return False


def _pre_voo(nomes: list[str]) -> tuple[list[tuple[bool, bool, str]], list[str]]:
    """Checa o ambiente ANTES de prender voce esperando uma colagem.

    Devolve (itens, jurados_validos); cada item e' (ok, essencial, texto).
    Falhar aqui custa cinco segundos. Falhar depois de abrir as abas custa a
    sua tarde, porque o transporte manual espera quatro horas antes de desistir.
    """
    itens: list[tuple[bool, bool, str]] = []

    try:
        hypr = subprocess.run(["hyprctl", "version"], capture_output=True,
                              timeout=5).returncode == 0
    except (FileNotFoundError, subprocess.TimeoutExpired):
        hypr = False
    itens.append((hypr, True, "hyprctl responde (sessao do Hyprland)"))

    for exe, essencial, para_que in (
            ("wl-copy", True, "poe o prompt no clipboard"),
            ("wl-paste", True, "vigia o clipboard e recolhe a resposta"),
            ("notify-send", False, "avisa quando cada jurado termina")):
        itens.append((bool(shutil.which(exe)), essencial, f"{exe} — {para_que}"))

    nav = _navegador()
    achou = bool(shutil.which(nav))
    sufixo = "" if nav == "rice-zen-torneio" else (
        "  ← nao e' o perfil do torneio; as abas abrem na sua conta pessoal")
    itens.append((achou, True, f"navegador `{nav}`{sufixo}"))

    todos = adaptadores.carregar_jurados()
    validos = []
    for nome in nomes:
        j = todos.get(nome)
        if j is None:
            itens.append((False, True, f"jurado `{nome}` nao existe em jurados.toml"))
        elif j.transporte != "manual":
            itens.append((False, True, f"jurado `{nome}` e' {j.transporte}, "
                                       f"nao de navegador — fora do ensaio"))
        elif not j.url:
            itens.append((False, True, f"jurado `{nome}` sem url em jurados.toml"))
        else:
            validos.append(nome)
            itens.append((True, True, f"jurado `{nome}` — {j.url}"))

    itens.append((_rodando("wl-paste --watch"), False,
                  "vigia de clipboard ja' de pe'  "
                  "(senao, `rice-torneio janelas` o sobe)"))
    return itens, validos


def _relatorio(e: T.Estado, comeco: float, respostas: dict[str, str]) -> str:
    """O que o ensaio MEDIU, em Markdown, para ficar na pasta.

    Sai do que os dois lados gravaram — `log.jsonl` do torneio, `desktop.jsonl`
    do compositor e do clipboard — e nunca de variaveis desta funcao. A
    diferenca importa: um relatorio que afirmasse "prompt entregue pelo
    clipboard" so' porque o ensaio terminou estaria assinando embaixo de um
    caminho que talvez ninguem tenha exercitado. Aqui, o que nao tem registro
    aparece como NAO EXERCITADO, que e' uma resposta diferente de "falhou".
    """
    eventos = []
    arq = e.pasta / "desktop.jsonl"
    if arq.exists():
        for linha in arq.read_text().splitlines():
            try:
                eventos.append(json.loads(linha))
            except json.JSONDecodeError:
                continue

    def de(tipo: str) -> list[dict]:
        return [d for d in eventos if d.get("evento") == tipo]

    capturas = {d["jurado"]: d for d in de("captura") if d.get("jurado")}
    copias = {d["jurado"]: d for d in de("copiar") if d.get("jurado")}
    abertura = de("janelas")[-1] if de("janelas") else {}

    VIAS = {"janela": "pela janela focada",
            "unico": "pelo unico pendente"}
    prompt = len(T.modelo("r1.md", briefing=ENSAIO_MD.read_text()))
    linhas = [f"# Ensaio do encanamento — {T.agora()}", "",
              f"Briefing sintetico e publico, {len(ENSAIO_MD.read_text())} "
              f"caracteres, e uma rodada so'. Nada da tese passou por aqui.",
              "", f"Rodada inteira em {int(time.time() - comeco)}s.", "",
              "| jurado | janela | prompt saiu por | resposta | dono resolvido |",
              "|---|---|---|---|---|"]
    for nome in e.jurados:
        casou = nome in abertura.get("casaram", [])
        janela = ("`rice-torneio janelas`" if casou else
                  "a mao" if nome in abertura.get("faltaram", []) else "—")
        saida = ("clipboard" + ("" if copias[nome].get("focou") else ", sem foco")
                 if nome in copias else "—")
        cap = capturas.get(nome, {})
        linhas.append(
            f"| `{nome}` | {janela} | {saida} | {len(respostas.get(nome, ''))} car. "
            f"| {VIAS.get(cap.get('via'), 'arquivo posto a mao')} |")
    linhas += ["", f"Prompt de {prompt} caracteres para cada um.", "",
               "## O que este ensaio mediu", ""]

    SIM, PARCIAL, NAO = "ok  ", "!   ", "nao "
    provas = [
        (SIM if len(respostas) == len(e.jurados) else PARCIAL,
         f"prompt escrito e espera destravada pela chegada do arquivo — "
         f"{len(respostas)}/{len(e.jurados)} jurados"),
    ]
    por_janela = [n for n, d in capturas.items() if d.get("via") == "janela"]
    por_unico = [n for n, d in capturas.items() if d.get("via") == "unico"]
    if por_janela:
        provas.append((SIM, f"dono da resposta resolvido pela janela focada — "
                            f"{', '.join(sorted(por_janela))}"))
    if por_unico:
        provas.append((PARCIAL, f"dono resolvido pelo fallback de pendente unico "
                                f"({', '.join(sorted(por_unico))}) — acerta por "
                                f"nao haver outro candidato e nao prova a "
                                f"associacao janela<->jurado"))
    sem_vigia = [n for n in e.jurados if n not in capturas]
    if sem_vigia:
        provas.append((NAO, f"vigia de clipboard nao participou de "
                            f"{', '.join(sorted(sem_vigia))} — o arquivo de "
                            f"resposta apareceu por outro caminho"))
    provas.append((SIM if len(copias) == len(e.jurados) else
                   PARCIAL if copias else NAO,
                   f"prompt entregue pelo clipboard com `rice-torneio copiar` — "
                   f"{len(copias)}/{len(e.jurados)}"))
    if abertura:
        provas.append((SIM if not abertura.get("faltaram") else PARCIAL,
                       f"abas abertas e casadas por `rice-torneio janelas` "
                       f"({abertura.get('navegador', '?')}) — "
                       f"{len(abertura.get('casaram', []))} casada(s)"
                       + (f", {len(abertura['faltaram'])} sem janela"
                          if abertura.get("faltaram") else "")))
    else:
        provas.append((NAO, "abas abertas por `rice-torneio janelas` — nao "
                            "exercitado nesta execucao"))

    linhas += [f"    {marca}{texto}" for marca, texto in provas]
    linhas += ["", "## O que ele nao prova", "",
               "Nada sobre a QUALIDADE da deliberacao — nao houve deliberacao, "
               "e o vencedor, a sintese e o `FINAL.md` nem sao chamados.", "",
               "Nada sobre o caminho do CONTEUDO real, que antes de chegar aqui "
               "passa pelo Claude local, pelo classificador de nivel, pelo "
               "sanitizador e pelo auditor adversarial. Um ensaio verde nao diz "
               "que uma decisao da tese pode sair da maquina."]
    return "\n".join(linhas) + "\n"


def cmd_ensaio(args: list[str]) -> int:
    todos = adaptadores.carregar_jurados()
    nomes = [n for n, j in todos.items() if j.titular and j.transporte == "manual"]
    for i, a in enumerate(args):
        if a == "--jurados" and i + 1 < len(args):
            nomes = [n.strip() for n in args[i + 1].split(",")]
    if not nomes:
        return erro("nenhum jurado de navegador titular em jurados.toml")

    itens, validos = _pre_voo(nomes)
    print(f"{BOLD}pre-voo{RESET}")
    for ok, essencial, texto in itens:
        marca = f"{GREEN}ok{RESET}" if ok else (
            f"{RED}X{RESET}" if essencial else f"{YELLOW}!{RESET}")
        print(f"  {marca}  {texto}")
    faltando = [t for ok, ess, t in itens if not ok and ess]
    if faltando:
        return erro("\nfalta o essencial — o ensaio pararia no meio:\n  · "
                    + "\n  · ".join(faltando))
    if "--so-checagem" in args:
        print(f"\n{GREEN}ambiente pronto.{RESET} Rode sem `--so-checagem` "
              f"para o ensaio de verdade.")
        return 0

    # Pasta limpa: sobra de ensaio anterior seria lida como resposta de agora,
    # e a `rodada()` reaproveita o que ja' esta' respondido — o que e' certo
    # numa retomada e errado num ensaio, que existe justamente para rodar de
    # novo do zero.
    pasta = T.RAIZ / IDENT_ENSAIO
    if pasta.exists():
        shutil.rmtree(pasta)

    briefing = ENSAIO_MD.read_text()
    e = T.Estado(ident=IDENT_ENSAIO, jurados=validos, rounds=1,
                 criado_em=T.agora(), nivel=T.VERDE, ensaio=True)
    T.gravar(e)
    (e.pasta / "00-briefing.md").write_text(briefing)
    T.registrar(e, "ensaio_aberto", jurados=validos)

    print(f"\n{BOLD}ensaio aberto{RESET} — {', '.join(validos)}")
    print(f"{DIM}briefing sintetico e publico; nada da tese entra aqui.{RESET}")
    print(f"""
{BOLD}o que fazer, noutro terminal{RESET}
  1. rice-torneio janelas          abre uma aba por jurado e sobe os vigias
  2. rice-torneio copiar <jurado>  poe o prompt no clipboard e foca a aba
  3. cole (Ctrl+V) e envie — {DIM}ou nem envie: ver abaixo{RESET}
  4. selecione a resposta e copie  {DIM}o vigia recolhe sozinho{RESET}

{BOLD}sem conta nos servicos?{RESET} O ensaio funciona igual. Copie qualquer
texto com mais de 40 caracteres de dentro da aba do jurado — a tela de login
serve. O que esta' sendo medido e' se o clipboard chega ao arquivo certo, e
isso nao depende de haver uma IA do outro lado.

{DIM}`rice-torneio cancelar` solta a espera; `torneio ensaio` recomeca do zero.{RESET}
""")

    comeco = time.time()
    try:
        respostas = rodada(e, "ENSAIO", "r1",
                           lambda _n: T.modelo("r1.md", briefing=briefing))
    except T.Abortado as f:
        e.fase = "ABORTADO"
        e.motivo_aborto = str(f)
        T.gravar(e)
        T.registrar(e, "abortado", motivo=str(f))
        return erro(f"ENSAIO ABORTADO: {f}\nestado preservado em {e.pasta}")

    e.fase = "ENSAIO_CONCLUIDO"
    T.gravar(e)
    texto = _relatorio(e, comeco, respostas)
    (e.pasta / "ENSAIO.md").write_text(texto)
    T.registrar(e, "ensaio_concluido", jurados=list(respostas))
    T.notificar("Ensaio concluido", "o encanamento respondeu; veja ENSAIO.md")
    print(f"\n{GREEN}encanamento ok.{RESET} Relatorio em {e.pasta / 'ENSAIO.md'}\n")
    print(texto)
    return 0


def cmd_rodar(args: list[str]) -> int:
    if not args:
        return erro("uso: torneio rodar <ID>")
    e = T.carregar(args[0])
    if e is None:
        return erro(f"torneio {args[0]} nao existe")
    if not (e.pasta / "00-briefing.md").exists():
        return erro("briefing ausente — rode `torneio briefing` antes")
    try:
        return executar(e)
    except T.Abortado as f:
        e.fase = "ABORTADO"
        e.motivo_aborto = str(f)
        T.gravar(e)
        T.notificar("Torneio abortado", f"{e.ident}: {f}", "critical")
        return erro(f"ABORTADO: {f}")


def cmd_retomar(args: list[str]) -> int:
    if not args:
        return erro("uso: torneio retomar <ID>")
    e = T.carregar(args[0])
    if e is None:
        return erro(f"torneio {args[0]} nao existe")
    if e.fase == "AGUARDANDO_APROVACAO":
        print(f"{GREEN}ja' concluido.{RESET} {e.pasta / 'FINAL.md'}")
        return 0
    # Zera o contador de falhas: o motivo do aborto foi tratado (ou pelo menos
    # o humano decidiu tentar de novo), e carregar a contagem antiga faria a
    # primeira falha nova abortar na hora.
    e.falhas = {}
    e.motivo_aborto = ""
    T.gravar(e)
    print(f"{DIM}retomando de {e.fase}{RESET}")
    return cmd_rodar([e.ident])


def cmd_estado(args: list[str]) -> int:
    if args:
        e = T.carregar(args[0])
        if e is None:
            return erro(f"torneio {args[0]} nao existe")
        print(f"{BOLD}{e.ident}{RESET}  {e.fase}")
        print(f"  jurados      {', '.join(e.jurados)}")
        print(f"  sintese      {e.rounds} rodada(s)")
        print(f"  criado       {e.criado_em}")
        print(f"  atualizado   {e.atualizado_em}")
        if e.vencedora:
            print(f"  vencedora    {e.vencedora}")
        # Consumo acumulado, lido do log. Nao fica no estado.json de
        # proposito: e' derivado, e derivado que se guarda em dois lugares
        # diverge.
        registro = e.pasta / "log.jsonl"
        if registro.exists():
            import json as _json
            entrada = saida = 0
            custo = 0.0
            por_jurado: dict[str, int] = {}
            for linha in registro.read_text().splitlines():
                try:
                    d = _json.loads(linha)
                except Exception:
                    continue
                if d.get("evento") != "resposta":
                    continue
                u = d.get("uso") or {}
                entrada += u.get("prompt_tokens") or 0
                saida += u.get("completion_tokens") or 0
                custo += u.get("custo_usd") or 0.0
                n = d.get("jurado", "?")
                por_jurado[n] = por_jurado.get(n, 0) + ((u.get("prompt_tokens") or 0)
                                                        + (u.get("completion_tokens") or 0))
            if entrada or saida:
                print(f"  consumo     {entrada:,} entrada · {saida:,} saida"
                      .replace(",", "."))
                if custo:
                    print(f"  custo       US$ {custo:.3f} {DIM}(o do Claude e' cota "
                          f"da assinatura, nao fatura){RESET}")
                if por_jurado:
                    detalhe = " · ".join(f"{k} {v//1000}k" for k, v in
                                         sorted(por_jurado.items()))
                    print(f"  por jurado  {DIM}{detalhe}{RESET}")

        if e.motivo_aborto:
            print(f"  {RED}aborto{RESET}       {e.motivo_aborto}")
        print(f"  pasta        {e.pasta}")
        return 0

    if not T.RAIZ.exists():
        print(f"{DIM}nenhum torneio ainda.{RESET}")
        return 0
    for p in sorted(T.RAIZ.iterdir()):
        e = T.carregar(p.name)
        if e:
            cor = GREEN if e.fase == "AGUARDANDO_APROVACAO" else (
                  RED if e.fase == "ABORTADO" else BLUE)
            print(f"  {cor}{e.fase:<22}{RESET} {e.ident:<12} "
                  f"{DIM}{e.atualizado_em}{RESET}")
    return 0


VIA = {"claude-cli": "local", "manual": "navegador",
       "openai": "api", "gemini": "api"}


def cmd_jurados(_args: list[str]) -> int:
    import os
    todos = adaptadores.carregar_jurados()
    largura = max((len(n) for n in todos), default=8)
    for nome, j in sorted(todos.items(),
                          key=lambda kv: (not kv[1].titular,
                                          VIA.get(kv[1].transporte, "z"),
                                          kv[0])):
        via = VIA.get(j.transporte, j.transporte)
        marca = f"{GREEN}titular{RESET}" if j.titular else f"{DIM}reserva{RESET}"
        nota = ""
        if j.chave_env:
            tem = "chave ok" if os.environ.get(j.chave_env) else f"{RED}sem {j.chave_env}{RESET}"
            nota = f" · {tem}"
        elif j.transporte == "manual":
            # Sem URL o widget nao tem o que abrir, e o jurado e' inutilizavel —
            # e' o caso do MiMo, cujo endereco de chat eu nao inventei.
            nota = (f" · {j.url}" if j.url
                    else f" · {YELLOW}sem URL em jurados.toml{RESET}")
        print(f"  {BOLD}{nome:<{largura}}{RESET} {DIM}{via:<10}{RESET}"
              f" {j.modelo:<22} {marca}{nota}")
    return 0



def cmd_noturno(_args: list[str]) -> int:
    """Escolhe uma decisao e roda sozinho. E' o que o timer chamaria.

    **Jurado de navegador nao entra aqui, e isso e' o ponto.** O transporte
    manual espera VOCE colar; as tres da manha ele esperaria as quatro horas do
    tempo limite e abortaria a decisao inteira. Um torneio noturno so' pode ser
    composto por quem responde sem humano no circuito.

    Na pratica, hoje isso significa **o jurado Claude sozinho** — o que continua
    valendo alguma coisa (o handoff ja' dizia que o torneio de um jurado e' util
    e sem risco), mas nao e' deliberacao: nao ha' com quem discordar, e a
    votacao vira formalidade. Dito aqui para nao parecer que e' a mesma coisa.

    Regra do handoff: UMA decisao por noite. Se ja' ha' torneio parado
    aguardando aprovacao, nao abre outro — acumular documento que ninguem leu
    nao ataca o gargalo, so' o desloca.
    """
    import json

    if T.RAIZ.exists():
        for pasta in T.RAIZ.iterdir():
            e = T.carregar(pasta.name)
            if e and e.fase == "AGUARDANDO_APROVACAO":
                print(f"{YELLOW}{e.ident} aguarda sua aprovacao — "
                      f"nao abro outro torneio antes disso.{RESET}")
                T.notificar("Torneio em espera",
                            f"{e.ident} aguarda aprovacao; nada novo foi aberto")
                return 0

    estado = Path.home() / ".config" / "rice" / "thesis.json"
    if not estado.exists():
        return erro("thesis.json ausente — o rice-thesis.timer roda?")
    d = json.loads(estado.read_text())

    # A mais antiga entre as criticas; sem criticas, a mais antiga em geral.
    # `gerar.py` nao publica a lista item a item, entao delega ao `tese`, que
    # ja' ordena por idade e prioridade.
    import subprocess
    r = subprocess.run([str(Path.home() / ".rice/bin/tese"), "pendencias", "1",
                        "--critical"], capture_output=True, text=True)
    saida = r.stdout if r.returncode == 0 else ""
    if not saida.strip():
        r = subprocess.run([str(Path.home() / ".rice/bin/tese"), "pendencias", "1"],
                           capture_output=True, text=True)
        saida = r.stdout

    import re as _re
    m = _re.search(r"\b(\d+\.\d+[a-z]?)@", saida)
    if not m:
        return erro("nao consegui identificar a proxima decisao a deliberar")
    ident = m.group(1)

    if T.carregar(ident):
        print(f"{DIM}{ident} ja' tem torneio; retomando em vez de recomecar.{RESET}")
        return cmd_retomar([ident])

    todos = adaptadores.carregar_jurados()
    sozinhos = [n for n, j in todos.items()
                if j.titular and j.transporte != "manual"]
    if not sozinhos:
        # Todo o juri titular precisa de voce. Melhor nao abrir nada do que
        # abrir e abortar por tempo limite quatro horas depois.
        print(f"{YELLOW}o juri titular e' todo de navegador — nada a rodar "
              f"sozinho.{RESET}")
        T.notificar("Torneio noturno",
                    "juri titular exige voce colando; nada foi aberto")
        return 0
    manuais = [n for n, j in todos.items() if j.titular and j.transporte == "manual"]
    if manuais:
        print(f"{DIM}fora do noturno (exigem voce): {', '.join(manuais)}{RESET}")

    print(f"{DIM}decisao da noite: {ident} · jurados: {', '.join(sozinhos)}{RESET}")
    return cmd_novo([ident, "--jurados", ",".join(sozinhos)])


def cmd_testar(args: list[str]) -> int:
    """Manda uma pergunta trivial a cada jurado e diz se respondeu.

    Existe para a chave ser conferida AGORA, no terminal, e nao as 3 da manha
    quando o disjuntor abortar a decisao da noite.

    Usa timeout proprio, bem menor que o do torneio: aqui a pergunta e' de tres
    palavras, entao esperar dez minutos nao ajuda ninguem — so' faz parecer
    travado. O tempo decorrido aparece na tela justamente porque um modelo com
    raciocinio alto pode levar 30 ou 40 segundos, e sem numero na tela isso e'
    indistinguivel de travamento.
    """
    import time

    todos = adaptadores.carregar_jurados()
    alvos = args if args else [n for n, j in todos.items() if j.titular]
    falhou = False

    limite_antigo = adaptadores.TIMEOUT
    adaptadores.TIMEOUT = 120

    try:
        for nome in alvos:
            j = todos.get(nome)
            if j is None:
                print(f"  {RED}{nome}: nao existe em jurados.toml{RESET}")
                falhou = True
                continue

            print(f"  {BOLD}{nome:<8}{RESET} {DIM}consultando "
                  f"{j.modelo}… (ate' 120s){RESET}", end="", flush=True)
            t0 = time.monotonic()
            try:
                texto, _ = adaptadores.enviar(
                    j, "Responda apenas com a palavra: pronto")
                dt = time.monotonic() - t0
                resumo = " ".join(texto.split())[:44]
                print(f"\r  {BOLD}{nome:<8}{RESET} {GREEN}ok{RESET} "
                      f"{DIM}em {dt:.1f}s — {resumo!r}{RESET}"
                      + " " * 20)
                if dt > 20:
                    print(f"           {YELLOW}lento{RESET} {DIM}— com cinco "
                          f"chamadas por torneio, sao ~{dt*5/60:.0f} min so' de "
                          f"espera. Aceitavel de madrugada.{RESET}")
            except adaptadores.Falha as f:
                dt = time.monotonic() - t0
                print(f"\r  {BOLD}{nome:<8}{RESET} {RED}falhou{RESET} "
                      f"{DIM}em {dt:.1f}s{RESET}" + " " * 30)
                print(f"           {f}")
                # O erro mais provavel de cada provedor tem conserto conhecido;
                # dizer qual poupa uma rodada de tentativa e erro.
                texto_erro = str(f)
                if "Unpurchased" in texto_erro or "AccessDenied" in texto_erro:
                    print(f"           {YELLOW}A chave autentica mas o servico "
                          f"nao esta' ativado.{RESET}")
                    print(f"           Abra o console do Model Studio na regiao "
                          f"Singapore e aceite o acordo de servico —")
                    print(f"           criar a chave e ativar o servico sao "
                          f"passos diferentes, e a cota vem do segundo.")
                elif "nao definida" in texto_erro:
                    print(f"           {YELLOW}Falta a chave em "
                          f"~/.config/rice/secrets.env{RESET}")
                falhou = True
    finally:
        adaptadores.TIMEOUT = limite_antigo

    if falhou:
        print(f"\n{YELLOW}Nem todos responderam.{RESET} O torneio ainda roda — "
              f"com menos jurados,\ne avisando que o numero ficou par.")
        return 1
    print(f"\n{GREEN}Todos responderam.{RESET} O torneio pode rodar sozinho.")
    return 0



def cmd_host(args: list[str]) -> int:
    """Troca o endpoint de um jurado sem editar o TOML a mao.

        torneio host qwen https://ws-xxxx.ap-southeast-1.maas.aliyuncs.com/compatible-mode/v1

    Existe porque o endereco de alguns provedores e' por conta — o QwenCloud
    mostra um "API Host" proprio no dialogo de criacao da chave, e nao ha' como
    descobri-lo de fora.
    """
    if len(args) < 2:
        print("uso: torneio host <jurado> <base_url>")
        print()
        print("  O QwenCloud mostra o endereco como 'API Host' na tela em que a")
        print("  chave foi criada. Se o valor terminar em /v1, cole assim mesmo;")
        print("  se terminar no dominio, acrescente /compatible-mode/v1.")
        return 1

    nome, url = args[0], args[1].rstrip("/")
    caminho = Path(__file__).parent / "jurados.toml"
    texto = caminho.read_text()

    # Edicao cirurgica: acha o bloco do jurado e troca so' a linha do base_url,
    # preservando comentarios. Reescrever o arquivo por tomllib+dump perderia
    # todos eles, e os comentarios aqui carregam o porque de cada escolha.
    marca = f'nome        = "{nome}"'
    if marca not in texto:
        marca = f'nome       = "{nome}"'
    if marca not in texto:
        return erro(f"jurado {nome!r} nao existe em jurados.toml")

    ini = texto.index(marca)
    fim = texto.find("\n[[jurado]]", ini)
    fim = len(texto) if fim == -1 else fim
    bloco = texto[ini:fim]

    linhas = bloco.split("\n")
    trocou = False
    for i, l in enumerate(linhas):
        if l.strip().startswith("base_url"):
            linhas[i] = f'base_url   = "{url}"'
            trocou = True
            break
    if not trocou:
        linhas.insert(1, f'base_url   = "{url}"')

    caminho.write_text(texto[:ini] + "\n".join(linhas) + texto[fim:])
    print(f"{GREEN}{nome}{RESET} agora usa {DIM}{url}{RESET}")
    print(f"Confira com: {BOLD}torneio testar {nome}{RESET}")
    return 0

COMANDOS = {"novo": cmd_novo, "briefing": cmd_briefing, "rodar": cmd_rodar,
            "retomar": cmd_retomar, "estado": cmd_estado, "jurados": cmd_jurados,
            "ensaio": cmd_ensaio, "noturno": cmd_noturno, "testar": cmd_testar,
            "host": cmd_host}


def main() -> int:
    if len(sys.argv) < 2 or sys.argv[1] in ("-h", "--help", "help"):
        print(__doc__)
        return 0
    cmd = COMANDOS.get(sys.argv[1])
    if cmd is None:
        return erro(f"comando desconhecido: {sys.argv[1]}")
    return cmd(sys.argv[2:])


if __name__ == "__main__":
    sys.exit(main())
