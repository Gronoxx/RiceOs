#!/usr/bin/env python3
"""
Gera ~/.config/rice/thesis.json a partir do vault.

Consumido pelo módulo de barra e pela ferramenta do Jarvis — os dois leem este
arquivo, ninguém reimplementa o parser.

Rodado por timer do systemd (30 min + no login), no mesmo idioma de
rice-schedule / rice-rotate, e desligável do mesmo jeito.
"""

from __future__ import annotations

import json
import sys
import tomllib
from datetime import date, datetime
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import vault  # noqa: E402

OUTPUT = Path.home() / ".config" / "rice" / "thesis.json"
# ── PRAZOS FICAM FORA DO GIT ─────────────────────────────────────────────────
# Eram um arquivo versionado com sigla, data e descricao de cada prazo de
# candidatura. Isso nao e' falha de seguranca: e' informacao de carreira, e
# publicar diz a um avaliador para onde mais voce se candidatou e quando se
# forma. O README existe justamente para ser lido por esse tipo de leitor.
#
# Mesmo lugar dos outros dados que nao se versionam neste projeto:
# ~/.config/rice/. Ausente, `load_deadlines` devolve lista vazia e o resto do
# relatorio continua funcionando.
DEADLINES = Path.home() / ".config" / "rice" / "thesis-prazos.toml"


def load_deadlines() -> list[dict]:
    """Prazos fixos, com dias restantes calculados agora."""
    if not DEADLINES.is_file():
        return []

    try:
        with DEADLINES.open("rb") as fh:
            data = tomllib.load(fh)
    except (OSError, tomllib.TOMLDecodeError):
        return []

    today = date.today()
    out = []
    for item in data.get("prazo", []):
        raw = str(item.get("data", ""))
        try:
            # aceita "2026-11-01" e "2026-11-29T23:39:00-12:00"
            when = datetime.fromisoformat(raw).date()
        except ValueError:
            continue
        out.append({
            "sigla": item.get("sigla", "?"),
            "titulo": item.get("titulo", ""),
            "data": when.isoformat(),
            "dias": (when - today).days,
        })

    out.sort(key=lambda d: d["dias"])
    return out


def build() -> dict:
    state = vault.load()
    deadlines = load_deadlines()

    opened = state.open_decisions

    # Contagem por prioridade — o que é CRITICAL e está aberto há meses é o
    # que merece aparecer primeiro em qualquer lugar.
    by_priority: dict[str, int] = {}
    for d in opened:
        key = d.priority or "SEM"
        by_priority[key] = by_priority.get(key, 0) + 1

    # Itens vencidos: prazos fixos já passados + CM-D com deadline vencido.
    overdue = [
        {"id": d["sigla"], "dias": d["dias"], "titulo": d["titulo"]}
        for d in deadlines if d["dias"] < 0
    ]
    overdue += [
        {"id": m["id"], "dias": m["days"], "titulo": m["title"]}
        for m in state.mobility
        if m.get("days") is not None and m["days"] < 0
    ]
    overdue.sort(key=lambda x: x["dias"])

    nearest = deadlines[0] if deadlines else None

    # Lista para o painel: urgência = prioridade primeiro, idade como desempate.
    rank = {"CRITICAL": 0, "HIGH": 1, "MEDIUM": 2, "LOW": 3}
    items = [
        {
            "id": d.handle,
            "texto": d.text,
            "prioridade": d.priority,
            "dias": d.age_days,
            "secao": d.section,
        }
        for d in sorted(
            opened,
            key=lambda d: (rank.get(d.priority or "", 9), -(d.age_days or 0)),
        )
    ]

    return {
        "gerado_em": datetime.now().isoformat(timespec="seconds"),
        "ok": not state.errors,
        "erros": state.errors,

        "decisoes": {
            # None em vez de 0 quando o parse falhou: um contador zerado por
            # regex quebrado parece boa notícia, e é o oposto.
            "abertas": len(opened) if state.decisions else None,
            "fechadas": (len(state.decisions) - len(opened)) if state.decisions else None,
            "idade_dias": state.decisions_age_days,
            # A idade vem da primeira aparição do item no histórico, não do
            # mtime nem do último commit do arquivo — senão zera no dia em que
            # alguém finalmente fecha alguma coisa.
            "idade_e_piso": state.decisions_age_is_floor,
            "mais_antiga": state.oldest_open,
            "por_prioridade": by_priority or None,
            "criticas_abertas": by_priority.get("CRITICAL"),
            "itens": items,
        },

        "candidaturas": {
            "abertas": state.applications_open,
            "enviadas": state.applications_done,
            "idade_dias": state.applications_age_days,
        },

        "prazos": deadlines,
        "proximo_prazo": nearest,
        "vencidos": overdue,
        "mobilidade": state.mobility,

        "sessao": {
            "ultima": state.last_session,
            "idade_dias": state.last_session_age_days,
        },
    }


def main() -> int:
    payload = build()
    OUTPUT.parent.mkdir(parents=True, exist_ok=True)

    # Escrita atômica: o módulo de barra observa este arquivo e não pode ler
    # um JSON pela metade.
    tmp = OUTPUT.with_suffix(".json.tmp")
    tmp.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n")
    tmp.replace(OUTPUT)

    if "--quiet" not in sys.argv:
        d = payload["decisoes"]
        print(f"{OUTPUT}: {d['abertas']}⬜ · {d['idade_dias']}d"
              f" · {len(payload['vencidos'])} vencido(s)")
        for err in payload["erros"]:
            print(f"  aviso: {err}", file=sys.stderr)

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
