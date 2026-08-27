"""Maquina de estados do torneio.

Seis passos e uma pasta por decisao. Sem banco, sem fila, sem deteccao
heuristica de nada — quantas rodadas de sintese acontecem e' parametro de
abertura, nao descoberta em tempo de execucao.

    NOVO -> BRIEFING -> ROUND_1 -> ROUND_2 -> [ROUND_2_1] -> VOTACAO -> FINAL
                                                          -> AGUARDANDO_APROVACAO

Cada transicao grava o estado ANTES de agir. Retomar e' reler o arquivo: se a
energia cair no meio do round 2, o round 1 nao e' refeito.
"""

from __future__ import annotations

import json
import random
import re
import subprocess
import sys
import threading
from dataclasses import dataclass, field, asdict
from datetime import datetime
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import adaptadores  # noqa: E402
import sanitizar    # noqa: E402

RAIZ = Path.home() / ".local" / "share" / "torneio"
PROMPTS = Path(__file__).parent / "prompts"
VAULT = adaptadores.VAULT

# ── niveis de exposicao ──────────────────────────────────────────────────────
#
# A protecao e' proporcional porque a alternativa nao funciona: blindar toda
# decisao no nivel da mais sensivel deixaria o briefing inutil justamente nos
# casos faceis, que sao a maioria. Das 117 abertas, a maior parte e' metodologia
# ou engenharia e nao vaza nada.

VERDE, AMARELO, VERMELHO = "VERDE", "AMARELO", "VERMELHO"
NIVEIS = (VERDE, AMARELO, VERMELHO)


def permite_externo(nivel: str) -> bool:
    """VERMELHO nunca sai da maquina; roda so' com o jurado Claude, que le' o
    repositorio localmente e nao manda nada para fora."""
    return nivel != VERMELHO


FASES = ["NOVO", "BRIEFING", "ROUND_1", "ROUND_2", "ROUND_2_1",
         "VOTACAO", "FINAL", "AGUARDANDO_APROVACAO",
         # Fora da linha acima: o ensaio nao delibera. Ele para na primeira
         # rodada, de proposito, e nunca produz FINAL.md.
         "ENSAIO", "ENSAIO_CONCLUIDO"]

ETIQUETAS = "ABCDEFGH"


@dataclass
class Estado:
    ident: str
    fase: str = "NOVO"
    jurados: list[str] = field(default_factory=list)
    rounds: int = 1
    criado_em: str = ""
    atualizado_em: str = ""
    sessoes: dict = field(default_factory=dict)   # jurado -> session_id (Claude)
    falhas: dict = field(default_factory=dict)    # jurado -> falhas consecutivas
    vencedora: str = ""
    motivo_aborto: str = ""
    # Nivel de exposicao da decisao, decidido no briefing. Fica no estado, e
    # nao so' no arquivo, porque e' ele que autoriza (ou nao) o juri de
    # navegador — e a retomada no dia seguinte precisa saber disso sem
    # reprocessar o briefing.
    nivel: str = ""
    auditoria: dict = field(default_factory=dict)
    # Ensaio do encanamento, nao deliberacao: briefing sintetico e publico, uma
    # rodada so', sem votacao e sem FINAL.md. Fica no estado para que qualquer
    # coisa que leia a pasta depois — o widget, o relatorio, voce daqui a um mes
    # — nao precise deduzir isso pelo nome da decisao.
    ensaio: bool = False

    @property
    def pasta(self) -> Path:
        return RAIZ / self.ident


def agora() -> str:
    return datetime.now().isoformat(timespec="seconds")


def carregar(ident: str) -> Estado | None:
    arq = RAIZ / ident / "estado.json"
    if not arq.exists():
        return None
    d = json.loads(arq.read_text())
    return Estado(**d)


# A rodada consulta os jurados em paralelo — voce cola nas tres abas de uma
# vez. Duas threads gravando o estado ao mesmo tempo escreveriam no MESMO
# arquivo temporario antes do rename, e o "atomico" protegeria um conteudo ja'
# embaralhado. A trava e' o que faz a atomicidade valer alguma coisa aqui.
_TRAVA = threading.RLock()


def gravar(e: Estado) -> None:
    """Grava atomicamente. Um estado meio escrito e' pior que nenhum: a
    retomada leria fase valida com dados incompletos."""
    with _TRAVA:
        e.atualizado_em = agora()
        e.pasta.mkdir(parents=True, exist_ok=True)
        tmp = e.pasta / "estado.json.tmp"
        tmp.write_text(json.dumps(asdict(e), indent=2, ensure_ascii=False))
        tmp.replace(e.pasta / "estado.json")


def registrar(e: Estado, evento: str, **campos) -> None:
    linha = {"quando": agora(), "fase": e.fase, "evento": evento, **campos}
    with _TRAVA:
        # A pasta pode nao existir ainda: `briefing` de uma decisao nova registra
        # eventos — a elevacao de nivel pela lista vermelha, por exemplo — antes
        # do primeiro `gravar`, que era quem criava o diretorio. Registrar e'
        # cortesia; nunca pode ser o que derruba o torneio.
        e.pasta.mkdir(parents=True, exist_ok=True)
        with (e.pasta / "log.jsonl").open("a") as fh:
            fh.write(json.dumps(linha, ensure_ascii=False) + "\n")


def notificar(titulo: str, corpo: str, urgencia: str = "normal") -> None:
    """Notificacao pelo caminho que o ambiente ja' usa. Falhar aqui nunca pode
    derrubar o torneio — a notificacao e' cortesia, nao mecanismo."""
    try:
        subprocess.run(["notify-send", "-u", urgencia, "-a", "torneio",
                        titulo, corpo], check=False, timeout=5)
    except Exception:
        pass


# ── anonimato ────────────────────────────────────────────────────────────────

def anonimizar(respostas: dict[str, str], semente: str,
               exceto: str = "") -> tuple[str, dict]:
    """Junta as respostas sem autoria e em ordem embaralhada.

    `exceto` deixa de fora o proprio autor. Isso NAO enfraquece o anonimato: o
    jurado ve' a propria resposta no historico da conversa, no papel de
    assistant, que e' exatamente o que acontece quando se cola as respostas
    alheias num chat onde o modelo ja' respondeu. Reenvia-la tambem como texto
    anonimo era duplicacao — e nem escondia nada, ja' que o modelo reconhece o
    proprio texto.

    O embaralhamento e' semeado pelo identificador da decisao mais a rodada, e
    nao pelo relogio: assim a retomada reproduz a MESMA ordem que a execucao
    original teria usado. Sem isso, retomar um torneio no meio mudaria o que
    cada jurado ja' tinha visto.

    Devolve tambem o mapa etiqueta -> autor, que NAO vai para o prompt: fica no
    estado, para o log e para saber quem venceu no fim.
    """
    autores = sorted(a for a in respostas if a != exceto)
    rng = random.Random(semente)
    rng.shuffle(autores)

    partes, mapa = [], {}
    for i, autor in enumerate(autores):
        etiqueta = ETIQUETAS[i]
        mapa[etiqueta] = autor
        partes.append(f"### Proposta {etiqueta}\n\n{respostas[autor].strip()}")
    return "\n\n---\n\n".join(partes), mapa


def apurar(votos: dict[str, str],
           mapas: dict[str, dict]) -> tuple[str, dict]:
    """Conta os votos. Devolve (autor_vencedor, contagem por autor).

    Cada jurado recebeu as propostas numa ordem propria, entao a etiqueta "A"
    aponta para autores diferentes conforme quem votou — a apuracao usa o mapa
    de QUEM votou, nunca um mapa global. Isso e' o que permite embaralhar por
    leitor sem perder a contagem.
    """
    contagem: dict[str, int] = {}
    for eleitor, texto in votos.items():
        m = re.search(r"^\s*VOTO:\s*([A-H]|MINHA|NOVA)\s*$", texto,
                      re.M | re.I)
        if not m:
            continue
        escolha = m.group(1).upper()
        if escolha == "NOVA":
            # Proposta nova nao concorre: ninguem mais a leu para poder
            # compara-la. Ela fica no arquivo do voto, para leitura humana.
            continue
        if escolha == "MINHA":
            autor = eleitor
        else:
            autor = (mapas.get(eleitor) or {}).get(escolha)
        if autor:
            contagem[autor] = contagem.get(autor, 0) + 1

    if not contagem:
        return "", {}
    # Empate resolvido pelo nome, so' para ser deterministico entre execucoes.
    vencedor = max(sorted(contagem), key=lambda a: contagem[a])
    return vencedor, contagem


def houve_empate(contagem: dict) -> bool:
    """Mais de um autor com a votacao maxima.

    Numero impar de jurados evita empate em votacao BINARIA, mas nao aqui: com
    tres propostas distintas, cada jurado pode votar num autor diferente e o
    placar sai 1-1-1. Isso nao e' detalhe de contagem — significa que a
    deliberacao NAO convergiu, e o documento final vai sair de uma proposta
    escolhida por desempate, nao por consenso. Quem le' precisa saber disso.
    """
    if not contagem:
        return False
    topo = max(contagem.values())
    return sum(1 for v in contagem.values() if v == topo) > 1


# ── envio com disjuntor ──────────────────────────────────────────────────────

class Abortado(Exception):
    pass


def consultar(e: Estado, nome: str, prompt: str, destino: Path) -> str:
    """Envia a um jurado e grava a resposta. Aplica o disjuntor.

    Duas falhas seguidas no MESMO jurado abortam a decisao inteira. Nao seguir
    com dois jurados e' deliberado: numero par empata na votacao. E nao insistir
    tambem — sem humano acordado para destravar, um pipeline que insiste e' um
    pipeline que queima conta.
    """
    todos = adaptadores.carregar_jurados()
    j = todos.get(nome)
    if j is None:
        raise Abortado(f"jurado desconhecido: {nome}")

    # O transporte manual precisa saber ONDE gravar o prompt e ONDE esperar a
    # resposta. Vai pelo mesmo canal lateral do ULTIMO_USO, para nao alargar a
    # assinatura de `enviar()` — que e' justamente o que permite trocar de
    # jurado sem tocar em codigo. O rotulo da rodada sai do destino: e' a pasta
    # em que a resposta canonica vai cair (`r1`, `r2`, `votacao`…).
    adaptadores.CONTEXTO.clear()
    adaptadores.CONTEXTO.update({"pasta": str(e.pasta), "ident": e.ident,
                                 "fase": e.fase, "rodada": destino.parent.name,
                                 "jurado": nome})
    try:
        texto, sessao = adaptadores.enviar(j, prompt, e.sessoes.get(nome))
    except adaptadores.Falha as f:
        e.falhas[nome] = e.falhas.get(nome, 0) + 1
        registrar(e, "falha", jurado=nome, erro=str(f),
                  definitiva=f.definitiva, consecutivas=e.falhas[nome])
        gravar(e)
        if f.definitiva or e.falhas[nome] >= 2:
            raise Abortado(f"{nome}: {f}")
        # Uma falha isolada e' transitoria: tenta outra vez, uma so'.
        return consultar(e, nome, prompt, destino)

    e.falhas[nome] = 0
    if sessao:
        e.sessoes[nome] = sessao
    destino.parent.mkdir(parents=True, exist_ok=True)
    destino.write_text(texto)
    uso = dict(adaptadores.ULTIMO_USO)
    registrar(e, "resposta", jurado=nome, arquivo=str(destino.name),
              caracteres=len(texto), uso=uso)
    gravar(e)
    return texto


def modelo(nome: str, **campos) -> str:
    txt = (PROMPTS / nome).read_text()
    for chave, valor in campos.items():
        txt = txt.replace("{" + chave + "}", valor)
    return txt


def conversa(briefing: str, propria: str, mensagem: str) -> list[dict]:
    """Monta a rodada como continuacao da conversa anterior.

    A ordem importa por dois motivos. Ela reproduz o que se faz a mao — colar
    as respostas dos outros no chat onde aquele modelo ja' respondeu — e deixa
    o PREFIXO estavel entre as rodadas, que e' o que os provedores cobram mais
    barato quando ha' cache de prompt.
    """
    if not propria:
        return [{"role": "user", "content": mensagem}]
    return [
        {"role": "user",      "content": briefing},
        {"role": "assistant", "content": propria},
        {"role": "user",      "content": mensagem},
    ]
