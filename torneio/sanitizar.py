"""Fronteira de privacidade do torneio.

Este modulo e' a condicao 2 do ADR-021: a sanitizacao roda SEMPRE, e nao ha'
sinalizador para desliga-la. Se voce esta lendo isto pensando em acrescentar
um `--sem-sanitizar`, leia o ADR antes — a excecao a regra T1 do repositorio
foi concedida em cima desta garantia.

Sao TRES mecanismos, e eles falham de formas diferentes de proposito:

  substituir()   troca o que esta listado.       Falha no que nao foi listado.
  suspeitas()    aponta o que sobrou parecendo   Falha por excesso de zelo, que
                 nome proprio, sem remover.      custa cinco segundos de leitura.
  auditor.py     tenta RECONSTRUIR quem/onde/    Falha quando o proprio modelo
                 o que a partir do texto final.  nao enxerga a inferencia.

Nenhum garante nada sozinho. O que garante e' o quarto: voce le' o texto antes
de enviar. Os tres existem para que ler seja viavel e para que o que chega ate'
voce ja' esteja quase certo.

O texto que sai daqui e' o mesmo que fica gravado em `00-briefing.md`, entao
todo envio e' auditavel depois do fato.
"""

from __future__ import annotations

import hashlib
import re
import tomllib
from pathlib import Path

BASE = Path(__file__).parent
REGRAS = BASE / "sanitizar.toml"
# Os literais reais moram fora do repositorio, junto do `secrets.env`, pelo
# mesmo motivo: `~/.rice` e' versionado.
IDENTIDADES = Path.home() / ".config" / "rice" / "torneio-identidades.toml"

# Siglas tecnicas que o detector veria como nome proprio em todo briefing desta
# tese. Ficam no codigo, e nao na configuracao, porque sao vocabulario da area
# e nao escolha do usuario.
SIGLAS_TECNICAS = frozenset("""
API CLI GUI JSON YAML TOML HTML CSS SQL HTTP HTTPS URL URI UUID PDF CSV TSV
LLM RAG KG BKT ITS AIED EDM LAK NLP ASR TTS OCR GPU CPU RAM SSD HDD
IA AI ML DL RL SFT RLHF DPO PPO MoE SOTA MVP ADR RFC TODO FIXME
CEP CONEP CAAE TCLE LGPD GDPR IRB
UDL ZPD KC KLI ICAP
OK NAO SIM
""".split())

# Formato de rotulo ja' anonimizado: nao deve reacender alerta.
RE_ROTULO = re.compile(r'\[[A-ZÁÉÍÓÚÂÊÔÃÕÇ][A-ZÁÉÍÓÚÂÊÔÃÕÇ0-9·\-]*\]')

# Nome proprio: duas a quatro palavras capitalizadas, conectivo pt-BR opcional.
#
# O espaco e' `[ \t]`, e nao `\s`, de proposito. Com `\s` o padrao atravessava
# quebra de linha e casava o fim de um cabecalho com o inicio do paragrafo
# seguinte — "## Problema\nComo estratificar…" virava o nome proprio "Problema
# Como", e todo briefing acendia alarme falso. Nome de pessoa nao se escreve com
# o sobrenome na linha de baixo.
RE_NOME = re.compile(
    r'\b[A-ZÁÉÍÓÚÂÊÔÃÕÇ][a-záéíóúâêôãõç]{2,}'
    r'(?:[ \t]+(?:d[aeo]s?|e|von|van|der|del)\b)?'
    r'(?:[ \t]+[A-ZÁÉÍÓÚÂÊÔÃÕÇ][a-záéíóúâêôãõç]{2,}){1,3}\b')

# Sigla: 2 a 8 maiusculas soltas. O teto era 6 e deixava passar FAPEMIG,
# que e' exatamente o tipo de sigla que estreita o universo de quem voce e'.
RE_SIGLA = re.compile(r'\b[A-Z]{2,8}\b')


class Impedido(Exception):
    """Sanitizacao nao pode garantir o texto; o envio nao deve acontecer."""


def _carregar() -> dict:
    """Junta regras (versionadas) e identidades (fora do git).

    Falta de qualquer um dos dois nao pode virar "manda tudo": sem arquivo,
    nada sai. E' a mesma politica do modulo desde o inicio, agora com duas
    fontes.
    """
    if not REGRAS.exists():
        raise Impedido(f"regras de sanitizacao ausentes: {REGRAS}")
    with REGRAS.open("rb") as fh:
        regras = tomllib.load(fh)

    if not IDENTIDADES.exists():
        raise Impedido(
            f"identidades ausentes: {IDENTIDADES}\n"
            "Sem a lista de nomes reais o substituidor nao tem o que trocar, e "
            "um briefing sairia com o nome do orientador intacto. Crie o "
            "arquivo (permissao 600) antes de qualquer envio."
        )
    with IDENTIDADES.open("rb") as fh:
        ident = tomllib.load(fh)

    for tabela in ("nomes", "instituicoes", "entidades"):
        regras[tabela] = ident.get(tabela, {})

    # Substituicoes vindas de fora do git entram DEPOIS das versionadas, e a
    # ordem importa: a regra generica de caminho (`/home/<usuario>` -> `~`) tem
    # de rodar antes de uma regra que case com a forma ja encurtada.
    regras["substituicoes"] = {
        **regras.get("substituicoes", {}),
        **ident.get("substituicoes", {}),
    }
    return regras


def _sal(semente: str) -> str:
    """Sufixo curto e deterministico por decisao.

    Deterministico importa: retomar um torneio no dia seguinte tem de produzir
    o MESMO rotulo que a execucao original, senao o jurado recebe no round 2
    uma entidade que nao existia no round 1.
    """
    return hashlib.blake2s(semente.encode(), digest_size=2).hexdigest()


def sanitizar(texto: str, semente: str = "") -> str:
    """Aplica as regras e devolve o texto liberado para envio.

    `semente` e' o identificador da decisao; entra no sal dos rotulos de
    entidade. Vazio desliga o sal, o que so' faz sentido em teste.

    Levanta `Impedido` quando a garantia nao pode ser dada — o chamador deve
    abortar, nunca enviar o original.
    """
    regras = _carregar()

    # 1) Blocos marcados saem inteiros, antes de qualquer regex. A ordem
    #    importa: um bloco proibido poderia conter algo que uma substituicao
    #    posterior "limparia" apenas em aparencia.
    marc = regras.get("marcadores", {})
    ini, fim = marc.get("inicio"), marc.get("fim")
    if ini and fim:
        padrao = re.compile(re.escape(ini) + r".*?" + re.escape(fim), re.S)
        texto = padrao.sub("[trecho omitido]", texto)
        # Marcador de abertura sem par: o autor quis proteger algo e errou o
        # fechamento. Tratar como bloco aberto ate o fim do texto.
        if ini in texto:
            texto = texto[: texto.index(ini)] + "[trecho omitido]"

    # 2) Formatos inequivocos primeiro: e-mail, telefone, documento, caminho.
    #
    #    A ordem foi invertida depois de um teste mostrar vazamento: com os
    #    literais antes, um endereco como "login@depto.universidade.br"
    #    virava "login@[DEPARTAMENTO].[UNIVERSIDADE].br" — o dominio era
    #    trocado, a regex de e-mail deixava de casar, e o LOGIN saia intacto.
    #
    #    Trocar o endereco inteiro por [EMAIL] antes de mexer em qualquer nome
    #    elimina a classe inteira do problema, e de quebra pega enderecos
    #    formados pelo proprio nome da pessoa ("nome.sobrenome@...").
    #
    #    (Os exemplos deste bloco sao SINTETICOS de proposito. A versao anterior
    #    trazia um endereco real, com pessoa e instituicao, dentro de um arquivo
    #    versionado: precisamente o que este modulo existe para impedir.
    #    Encontrado em 25/08/2026, ao revisar o repositorio para publicacao.
    #    Comentario tambem e' texto que sai da maquina.)
    #
    #    O risco que esta ordem poderia trazer — regex ampla fatiando um nome
    #    pela metade — nao existe aqui: nenhum destes padroes casa com nome de
    #    pessoa ou sigla de instituicao.
    for padrao, troca in regras.get("substituicoes", {}).items():
        try:
            texto = re.sub(padrao, troca, texto)
        except re.error as e:
            raise Impedido(f"regra invalida em sanitizar.toml: {padrao!r} ({e})")

    # 3) Nomes, instituicoes e entidades: literais especificos.
    #
    #    Ordem por tamanho decrescente dentro de cada tabela: sem isso, uma
    #    sigla trocada antes do nome por extenso que ela abrevia deixaria o
    #    nome longo intacto no texto.
    salgar = regras.get("sal", {}).get("ligado", True) and bool(semente)
    alvo_do_sal = regras.get("sal", {}).get("salgar_apenas", "entidades")
    for tabela in ("nomes", "instituicoes", "entidades"):
        itens = sorted(regras.get(tabela, {}).items(),
                       key=lambda kv: -len(kv[0]))
        for literal, troca in itens:
            if salgar and tabela == alvo_do_sal and troca.endswith("]"):
                troca = f"{troca[:-1]}·{_sal(semente)}]"
            texto = re.sub(re.escape(literal), troca, texto, flags=re.I)

    lim = regras.get("limites", {})

    # 4) Teto de tamanho. Estourar aqui quase sempre significa briefing com
    #    material bruto colado dentro, que e' exatamente o que o ADR proibe —
    #    entao o erro e' de quem gerou, e cortar seria esconder o problema.
    limite = lim.get("max_caracteres", 0)
    if limite and len(texto) > limite:
        raise Impedido(
            f"briefing com {len(texto)} caracteres, acima do teto de {limite}. "
            "Isso costuma indicar arquivo bruto colado no lugar de contexto "
            "reescrito — regenere o briefing em vez de subir o limite."
        )

    # 5) Nome proprio que sobreviveu. NAO remove: o substituidor so' conhece o
    #    que foi listado, e o perigo mora justamente no que ninguem listou.
    #    Poucos, avisa; muitos, impede — porque muitos significam briefing que
    #    escapou do nivel de abstracao pedido, nao lista incompleta.
    teto_susp = lim.get("max_suspeitas", 0)
    if teto_susp and regras.get("deteccao", {}).get("ligado", True):
        achados = suspeitas(texto, regras)
        if len(achados) > teto_susp:
            amostra = ", ".join(t for t, _ in achados[:8])
            raise Impedido(
                f"{len(achados)} nomes proprios nao reconhecidos no briefing "
                f"(teto: {teto_susp}): {amostra}…\n"
                "Isso indica briefing concreto demais. Regenere pedindo mais "
                "abstracao, ou acrescente os termos legitimos a "
                "`[deteccao].ignorar`."
            )

    return texto


def suspeitas(texto: str, regras: dict | None = None) -> list[tuple[str, int]]:
    """Nomes proprios que sobreviveram a sanitizacao, com quantas vezes.

    Nao altera o texto. Serve a conferencia humana e ao portao do `--so-preview`
    — falso positivo custa cinco segundos de leitura, falso negativo custa um
    vazamento, entao o vies e' deliberadamente para o alarme.
    """
    regras = regras or _carregar()
    det = regras.get("deteccao", {})
    if not det.get("ligado", True):
        return []

    ignorar = {t.lower() for t in det.get("ignorar", [])}
    # O que ja' virou rotulo nao e' suspeita — e' o sucesso da substituicao.
    for tabela in ("nomes", "instituicoes", "entidades"):
        for troca in regras.get(tabela, {}).values():
            ignorar.add(troca.strip("[]").lower())

    contagem: dict[str, int] = {}

    def _registrar(termo: str) -> None:
        if termo.lower() in ignorar:
            return
        contagem[termo] = contagem.get(termo, 0) + 1

    for m in RE_NOME.finditer(texto):
        termo = m.group(0)
        # Citacao da literatura: nome seguido de ano entre parenteses ou de
        # "et al." e' referencia publicada, que fica de proposito.
        cauda = texto[m.end():m.end() + 32]
        if re.match(r'\s*(?:\(\s*(?:19|20)\d{2}|et\s+al\.?|,\s*(?:19|20)\d{2})',
                    cauda):
            continue
        if RE_ROTULO.fullmatch(termo):
            continue
        _registrar(termo)

    for m in RE_SIGLA.finditer(texto):
        sigla = m.group(0)
        if sigla in SIGLAS_TECNICAS:
            continue
        # Dentro de um rotulo ja' anonimizado nao conta.
        if texto[max(0, m.start() - 1):m.start()] == "[":
            continue
        _registrar(sigla)

    return sorted(contagem.items(), key=lambda kv: (-kv[1], kv[0]))


def diagnostico(original: str, semente: str = "") -> list[str]:
    """O que a sanitizacao mudou, em linguagem humana.

    Serve ao `--so-preview`: ver o texto final nao basta, porque o que foi
    removido e' invisivel por construcao.
    """
    regras = _carregar()
    achados: list[str] = []

    marc = regras.get("marcadores", {})
    if marc.get("inicio"):
        n = original.count(marc["inicio"])
        if n:
            achados.append(f"{n} bloco(s) marcado(s) como nao-exportavel removido(s)")

    rotulos = {"nomes": "nome", "instituicoes": "instituicao",
               "entidades": "entidade"}
    for tabela, rotulo in rotulos.items():
        for literal in regras.get(tabela, {}):
            n = len(re.findall(re.escape(literal), original, flags=re.I))
            if n:
                achados.append(f"{n}x {rotulo} '{literal}' substituido")

    for padrao in regras.get("substituicoes", {}):
        try:
            n = len(re.findall(padrao, original))
        except re.error:
            continue
        if n:
            achados.append(f"{n}x padrao /{padrao}/ substituido")

    if semente and regras.get("sal", {}).get("ligado", True):
        achados.append(f"rotulos de entidade salgados com ·{_sal(semente)} "
                       f"(muda a cada decisao, para nao dar para juntar "
                       f"briefings)")

    if not achados:
        achados.append("nenhuma regra disparou — confira se isso faz sentido "
                       "para este briefing")
    return achados
