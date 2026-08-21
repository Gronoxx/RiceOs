"""Fronteira de privacidade do torneio.

Este modulo e' a condicao 2 do ADR-021: a sanitizacao roda SEMPRE, e nao ha'
sinalizador para desliga-la. Se voce esta lendo isto pensando em acrescentar
um `--sem-sanitizar`, leia o ADR antes — a excecao a regra T1 do repositorio
foi concedida em cima desta garantia.

O texto que sai daqui e' o mesmo que fica gravado em `00-briefing.md`, entao
todo envio e' auditavel depois do fato.
"""

from __future__ import annotations

import re
import tomllib
from pathlib import Path

BASE = Path(__file__).parent
REGRAS = BASE / "sanitizar.toml"


class Impedido(Exception):
    """Sanitizacao nao pode garantir o texto; o envio nao deve acontecer."""


def _carregar() -> dict:
    if not REGRAS.exists():
        # Falta de regras nao pode virar "manda tudo". Sem arquivo, nada sai.
        raise Impedido(f"regras de sanitizacao ausentes: {REGRAS}")
    with REGRAS.open("rb") as fh:
        return tomllib.load(fh)


def sanitizar(texto: str) -> str:
    """Aplica as regras e devolve o texto liberado para envio.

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

    # 2) Nomes e instituicoes antes das regex genericas: sao literais e
    #    especificos, e uma regex ampla poderia fatia-los pela metade.
    for tabela in ("nomes", "instituicoes"):
        for literal, troca in regras.get(tabela, {}).items():
            texto = re.sub(re.escape(literal), troca, texto, flags=re.I)

    # 3) Padroes.
    for padrao, troca in regras.get("substituicoes", {}).items():
        try:
            texto = re.sub(padrao, troca, texto)
        except re.error as e:
            raise Impedido(f"regra invalida em sanitizar.toml: {padrao!r} ({e})")

    # 4) Teto de tamanho. Estourar aqui quase sempre significa briefing com
    #    material bruto colado dentro, que e' exatamente o que o ADR proibe —
    #    entao o erro e' de quem gerou, e cortar seria esconder o problema.
    limite = regras.get("limites", {}).get("max_caracteres", 0)
    if limite and len(texto) > limite:
        raise Impedido(
            f"briefing com {len(texto)} caracteres, acima do teto de {limite}. "
            "Isso costuma indicar arquivo bruto colado no lugar de contexto "
            "reescrito — regenere o briefing em vez de subir o limite."
        )

    return texto


def diagnostico(original: str) -> list[str]:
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

    for tabela, rotulo in (("nomes", "nome"), ("instituicoes", "instituicao")):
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

    if not achados:
        achados.append("nenhuma regra disparou — confira se isso faz sentido "
                       "para este briefing")
    return achados
