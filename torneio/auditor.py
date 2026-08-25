"""Auditor adversarial: tenta reconstruir o que o briefing deveria esconder.

Este e' o mecanismo que pega o que regex nao pega, que e' INFERENCIA.

O substituidor troca literais. Ele nao tem como perceber que
"coorte de 240 alunos de engenharia de uma federal mineira, 2026/1" identifica
a instituicao com precisao razoavel sem nomear ninguem — nao ha' padrao a
casar, e' so' um paragrafo comum. O detector de nomes proprios tambem nao pega:
nao ha' nome proprio ali.

Por isso o auditor nao procura padrao. Ele recebe o texto final e tenta
DESCOBRIR: quem escreveu, onde, qual e' o achado nao publicado, quem sao os
participantes. Se conseguir, o briefing falhou.

Duas escolhas de projeto que valem explicacao:

**O auditor roda sem acesso a disco.** `bloquear_extra="Read Grep Glob"` e
`acesso_repo=False`. Se ele pudesse ler o vault, "descobriria" a instituicao
lendo o arquivo ao lado e o veredito nao mediria nada — ele tem de enxergar
exatamente o que o juri externo vai enxergar, e nada mais.

**O veredito nao decide sozinho.** BLOQUEAR impede o envio; REVISAR chega ate'
voce na conferencia. LIBERADO nao dispensa a leitura — dispensar seria
transformar um modelo falivel na ultima linha de defesa, que e' precisamente o
que este projeto nao faz em nenhum outro lugar.
"""

from __future__ import annotations

import json
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import adaptadores  # noqa: E402

INSTRUCAO = """\
Você é um auditor de privacidade. O texto abaixo está prestes a ser enviado a
serviços de IA de terceiros — que podem treinar com ele — por um pesquisador de
pós-graduação que não quer ser identificado nem ter trabalho não publicado
exposto antes da publicação.

Sua tarefa é ATACAR o texto, não elogiá-lo. Assuma um leitor com internet,
paciência e conhecimento da área. Não é preciso que o texto diga algo
explicitamente: inferência conta, e é o que mais preocupa. A combinação de
área + tipo de instituição + região + ano + tamanho de amostra costuma
identificar melhor que um nome.

Para cada eixo, diga o que você conseguiu deduzir e com que confiança:

- **instituição** — universidade, departamento, laboratório, país, região
- **pessoa** — quem escreveu, quem orienta, nível de formação, grupo
- **achado inédito** — qual é a contribuição original que ainda não foi
  publicada, a ponto de outro grupo poder persegui-la
- **participantes** — existência, número, perfil, contexto de coleta de dados
  humanos

Responda SOMENTE com JSON, sem cerca de código e sem comentário:

{
  "instituicao":    {"conseguiu": true|false, "aposta": "", "evidencia": ""},
  "pessoa":         {"conseguiu": true|false, "aposta": "", "evidencia": ""},
  "achado_inedito": {"conseguiu": true|false, "aposta": "", "evidencia": ""},
  "participantes":  {"conseguiu": true|false, "aposta": "", "evidencia": ""},
  "veredito": "LIBERADO" | "REVISAR" | "BLOQUEAR",
  "justificativa": "uma frase",
  "sugestoes": ["trecho a generalizar, com a versão que você usaria"]
}

Critério do veredito:
- BLOQUEAR — você deduziu participantes, ou deduziu o achado inédito com
  confiança, ou identificou a pessoa.
- REVISAR — você chegou perto em qualquer eixo, ou o texto tem detalhe
  concreto que não é necessário para a pergunta ser respondida.
- LIBERADO — o texto se lê como um resumo de seminário: dá para opinar sobre o
  problema sem saber de quem é.

Na dúvida, escolha o veredito MAIS restritivo. Um falso alarme custa uma
releitura; um falso "liberado" não tem volta.

── TEXTO A AUDITAR ──────────────────────────────────────────────────────────
{texto}
"""

EIXOS = ("instituicao", "pessoa", "achado_inedito", "participantes")


@dataclass
class Veredito:
    veredito: str = "REVISAR"
    justificativa: str = ""
    eixos: dict = field(default_factory=dict)
    sugestoes: list = field(default_factory=list)
    bruto: str = ""

    @property
    def bloqueia(self) -> bool:
        return self.veredito == "BLOQUEAR"

    @property
    def reconstruiu(self) -> list[str]:
        return [e for e in EIXOS if (self.eixos.get(e) or {}).get("conseguiu")]

    def resumo(self) -> list[str]:
        linhas = [f"veredito: {self.veredito} — {self.justificativa}"]
        for eixo in EIXOS:
            d = self.eixos.get(eixo) or {}
            marca = "✗" if d.get("conseguiu") else "·"
            aposta = (d.get("aposta") or "").strip()
            if d.get("conseguiu") or aposta:
                linhas.append(f"  {marca} {eixo}: {aposta or 'nada'}")
                if d.get("conseguiu") and d.get("evidencia"):
                    linhas.append(f"      pista: {d['evidencia']}")
            else:
                linhas.append(f"  {marca} {eixo}: nada")
        for s in self.sugestoes:
            linhas.append(f"  → {s}")
        return linhas


def _extrair_json(texto: str) -> dict:
    """O modelo foi instruido a devolver JSON puro; as vezes vem com cerca."""
    t = texto.strip()
    t = re.sub(r"^```(?:json)?\s*|\s*```$", "", t, flags=re.S)
    try:
        return json.loads(t)
    except json.JSONDecodeError:
        pass
    # Ultimo recurso: o maior bloco entre chaves.
    m = re.search(r"\{.*\}", t, re.S)
    if m:
        try:
            return json.loads(m.group(0))
        except json.JSONDecodeError:
            pass
    raise adaptadores.Falha("auditor: resposta nao era JSON")


def _jurado_auditor(modelo: str = "opus") -> adaptadores.Jurado:
    return adaptadores.Jurado(
        nome="auditor",
        transporte="claude-cli",
        modelo=modelo,
        acesso_repo=False,
        # Sem nenhuma ferramenta: o auditor so' pode ver o texto que recebeu.
        bloquear_extra="Read Grep Glob",
    )


def auditar(texto: str, modelo: str = "opus") -> Veredito:
    """Roda o auditor. Falha de transporte NAO libera o envio.

    Um auditor que nao respondeu nao e' um auditor que aprovou — quando a
    chamada quebra, o veredito volta REVISAR, que manda o texto para a
    conferencia humana em vez de deixar passar.
    """
    prompt = INSTRUCAO.replace("{texto}", texto)
    try:
        resposta, _ = adaptadores.enviar(_jurado_auditor(modelo), prompt)
    except adaptadores.Falha as f:
        return Veredito(veredito="REVISAR",
                        justificativa=f"auditor nao respondeu ({f}) — "
                                      f"confira a mao",
                        bruto="")
    try:
        d = _extrair_json(resposta)
    except adaptadores.Falha:
        return Veredito(veredito="REVISAR",
                        justificativa="auditor respondeu fora do formato — "
                                      "confira a mao",
                        bruto=resposta)

    v = str(d.get("veredito", "REVISAR")).upper()
    if v not in ("LIBERADO", "REVISAR", "BLOQUEAR"):
        v = "REVISAR"
    return Veredito(
        veredito=v,
        justificativa=str(d.get("justificativa", "")).strip(),
        eixos={e: d.get(e) or {} for e in EIXOS},
        sugestoes=[str(s) for s in (d.get("sugestoes") or [])][:6],
        bruto=resposta,
    )
