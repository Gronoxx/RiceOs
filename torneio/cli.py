#!/usr/bin/env python3
"""torneio — deliberacao multi-modelo sobre decisoes da tese.

    torneio novo <ID> [--jurados a,b,c] [--rounds 1|2]
    torneio briefing <ID> [--so-preview]
    torneio rodar <ID>
    torneio retomar <ID>
    torneio estado [<ID>]
    torneio jurados            quem joga e se a chave existe
    torneio testar [jurado]    manda uma pergunta real e ve se responde
    torneio host <jurado> <url>  troca o endpoint (o QwenCloud tem um por conta)
    torneio noturno            (o que o timer chama)

O sistema entrega FINAL.md e PARA. Nada entra no DECISION_REGISTER sem ato
humano — condicao 5 do ADR-021.
"""

from __future__ import annotations

import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import adaptadores          # noqa: E402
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

Leia o item, siga as dependências que ele citar (specs, ADRs, outputs, dados) e
escreva um documento AUTOCONTIDO em Markdown com exatamente duas seções:

## Contexto
O que um pesquisador competente da área, que nunca viu este repositório,
precisa saber para opinar com propriedade. Inclua os números que importam e
diga de onde vieram.

## Problema
A pergunta a ser decidida, sem ambiguidade, e os critérios pelos quais uma boa
resposta será julgada.

Regras que não são negociáveis:
- **Reescreva, não copie.** Este texto vai para modelos externos. Não cole
  trechos brutos de arquivos, não cite caminhos de arquivo, não use links do
  Obsidian.
- Não inclua nome de pessoa nem de instituição. Use o papel ("o orientador").
- Se algo essencial não puder ser dito sem violar o acima, escreva
  explicitamente que existe uma restrição e siga sem o detalhe.
- Sem preâmbulo e sem despedida: comece em "## Contexto".
"""


def gerar_briefing(e: T.Estado) -> str:
    j = adaptadores.carregar_jurados()["claude"]
    prompt = INSTRUCAO_BRIEFING.format(ident=e.ident)
    texto, sessao = adaptadores.enviar(j, prompt, e.sessoes.get("claude"))
    if sessao:
        e.sessoes["claude"] = sessao
    return texto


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

    try:
        limpo = sanitizar.sanitizar(bruto)
    except sanitizar.Impedido as f:
        return erro(f"SANITIZACAO IMPEDIU O ENVIO: {f}")

    if preview:
        print(f"\n{BOLD}── texto que sairia desta maquina ──{RESET}\n")
        print(limpo)
        print(f"\n{BOLD}── o que a sanitizacao mudou ──{RESET}")
        for a in sanitizar.diagnostico(bruto):
            print(f"  · {a}")
        print(f"\n{YELLOW}nada foi enviado.{RESET} Confira o texto acima antes "
              f"do primeiro torneio real.")
        return 0

    e.fase = "BRIEFING"
    T.gravar(e)
    (e.pasta / "00-briefing.md").write_text(limpo)
    T.registrar(e, "briefing", caracteres=len(limpo))
    print(f"{GREEN}briefing gravado{RESET} em {e.pasta / '00-briefing.md'}")
    return 0


# ── ciclo ────────────────────────────────────────────────────────────────────

def rodada(e: T.Estado, nome_fase: str, sub: str,
           montar) -> dict[str, str]:
    """Consulta todos os jurados numa fase e devolve as respostas.

    `montar(nome)` devolve o prompt daquele jurado — texto simples ou lista de
    mensagens. Cada um recebe algo diferente: a propria proposta vai no
    historico da conversa, e so' as dos OUTROS vem no corpo da mensagem.
    """
    e.fase = nome_fase
    T.gravar(e)
    respostas: dict[str, str] = {}
    for nome in e.jurados:
        destino = e.pasta / sub / f"{nome}.md"
        if destino.exists():
            # Retomada: o que ja' foi respondido nao se pergunta de novo.
            respostas[nome] = destino.read_text()
            print(f"  {DIM}{nome}: ja' respondido, reaproveitando{RESET}")
            continue
        print(f"  {nome}…", end=" ", flush=True)
        texto = T.consultar(e, nome, montar(nome), destino)
        print(f"{GREEN}ok{RESET} ({len(texto)} car.)")
        respostas[nome] = texto
    return respostas


def executar(e: T.Estado) -> int:
    briefing = (e.pasta / "00-briefing.md").read_text()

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


def cmd_jurados(_args: list[str]) -> int:
    import os
    for nome, j in adaptadores.carregar_jurados().items():
        marca = "titular" if j.titular else "reserva"
        chave = ""
        if j.chave_env:
            tem = "definida" if os.environ.get(j.chave_env) else f"{RED}AUSENTE{RESET}"
            chave = f" · {j.chave_env}: {tem}"
        print(f"  {BOLD}{nome:<8}{RESET} {j.modelo:<24} {DIM}{marca}{RESET}{chave}")
    return 0



def cmd_noturno(_args: list[str]) -> int:
    """Escolhe uma decisao e roda. E' o que o timer chama.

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

    print(f"{DIM}decisao da noite: {ident}{RESET}")
    return cmd_novo([ident])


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
            "retomar": cmd_retomar, "estado": cmd_estado, "jurados": cmd_jurados, "noturno": cmd_noturno, "testar": cmd_testar, "host": cmd_host}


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
