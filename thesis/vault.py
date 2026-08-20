"""
Leitura do vault da tese.

Determinístico: só `git`, regex e aritmética de data. Sem LLM, sem rede, sem
heurística. É um alarme — e alarme que às vezes inventa número não serve.

Regra de falha, deliberada: fonte ausente ou formato mudado devolve `None`,
nunca zero. Um contador mostrando `0⬜` porque o regex quebrou é pior que um
travessão, porque parece boa notícia.
"""

from __future__ import annotations

import re
import subprocess
from dataclasses import dataclass, field
from datetime import date, datetime
from pathlib import Path

VAULT = Path.home() / "vault"

OPEN_MARK = "⬜"
DONE_MARK = "✅"
BOX_OPEN = "☐"
BOX_DONE = "☑"

PRIORITIES = ("CRITICAL", "HIGH", "MEDIUM", "LOW")

# IDs como 1.2, 2.2e, 3.15 — o sufixo de letra existe no arquivo real e seria
# perdido por um \d+\.\d+ ingênuo.
ID_RE = re.compile(r"^\s*([0-9]+\.[0-9]+[a-z]?)\s*$")

# "### CM-D3: título — **deadline 31/07/2026**"  ou  "**gate set/2026**"
CM_RE = re.compile(r"^###\s+(CM-D[0-9a-z/]+):\s*(.+)$")
DEADLINE_RE = re.compile(r"\*\*(?:deadline|prazo)\s+([0-9]{1,2}/[0-9]{1,2}/[0-9]{4})\*\*", re.I)
GATE_RE = re.compile(r"\*\*gate\s+([a-zç]{3,10})/([0-9]{4})\*\*", re.I)

MONTHS = {
    "jan": 1, "fev": 2, "mar": 3, "abr": 4, "mai": 5, "jun": 6,
    "jul": 7, "ago": 8, "set": 9, "out": 10, "nov": 11, "dez": 12,
}


@dataclass
class Decision:
    ident: str
    line: int                 # desambigua IDs repetidos entre seções
    text: str
    priority: str | None
    section: str
    done: bool

    @property
    def handle(self) -> str:
        """Identificador estável para o `tese fechar`."""
        return f"{self.ident}@{self.line}"


@dataclass
class VaultState:
    decisions: list[Decision] = field(default_factory=list)
    decisions_age_days: int | None = None
    applications_open: int | None = None
    applications_done: int | None = None
    applications_age_days: int | None = None
    mobility: list[dict] = field(default_factory=list)
    last_session: str | None = None
    last_session_age_days: int | None = None
    errors: list[str] = field(default_factory=list)

    @property
    def open_decisions(self) -> list[Decision]:
        return [d for d in self.decisions if not d.done]


# ── util ─────────────────────────────────────────────────────────────────

def git_age_days(path: Path) -> int | None:
    """
    Idade pela data do ÚLTIMO COMMIT que tocou o arquivo — não pelo mtime.

    O mtime mente depois de um `git pull`: arquivos sincronizados hoje passam a
    marcar hoje, apagando meses de abandono. Foi exatamente o que aconteceu em
    20/08/2026, quando o DECISION_REGISTER parado desde março passou a marcar
    a data do pull.
    """
    try:
        out = subprocess.run(
            ["git", "-C", str(VAULT), "log", "-1", "--format=%ct", "--", str(path)],
            capture_output=True, text=True, timeout=10,
        )
        stamp = out.stdout.strip()
        if not stamp:
            return None
        return (datetime.now() - datetime.fromtimestamp(int(stamp))).days
    except (subprocess.SubprocessError, ValueError, OSError):
        return None


def split_row(line: str) -> list[str]:
    """Células de uma linha de tabela markdown."""
    if not line.lstrip().startswith("|"):
        return []
    parts = line.strip().strip("|").split("|")
    return [p.strip() for p in parts]


def marker_column(cells: list[str]) -> int | None:
    """
    Índice da célula que carrega o marcador de status.

    Procurar em vez de assumir posição fixa: o arquivo real tem quatro
    cabeçalhos de tabela diferentes, e num deles o status está na 4ª coluna,
    não na 5ª.
    """
    for i, cell in enumerate(cells):
        if OPEN_MARK in cell or DONE_MARK in cell:
            return i
    return None


def find_priority(cells: list[str]) -> str | None:
    for cell in cells:
        upper = cell.upper().strip()
        for p in PRIORITIES:
            if upper == p or upper.startswith(p + " "):
                return p
    return None


# ── fontes ───────────────────────────────────────────────────────────────

def read_decisions(state: VaultState) -> None:
    path = VAULT / "outputs" / "DECISION_REGISTER.md"
    if not path.is_file():
        state.errors.append("DECISION_REGISTER.md ausente")
        return

    section = ""
    try:
        lines = path.read_text(encoding="utf-8").splitlines()
    except OSError as exc:
        state.errors.append(f"DECISION_REGISTER.md ilegível: {exc}")
        return

    for number, raw in enumerate(lines, start=1):
        if raw.startswith("#"):
            section = raw.lstrip("#").strip()
            continue

        cells = split_row(raw)
        if len(cells) < 3:
            continue

        column = marker_column(cells)
        if column is None:
            continue

        ident_match = ID_RE.match(cells[0])
        ident = ident_match.group(1) if ident_match else cells[0][:16]

        state.decisions.append(Decision(
            ident=ident,
            line=number,
            text=re.sub(r"\*\*", "", cells[1])[:160] if len(cells) > 1 else "",
            priority=find_priority(cells),
            section=section,
            done=DONE_MARK in cells[column],
        ))

    if not state.decisions:
        state.errors.append("DECISION_REGISTER.md sem linhas reconhecíveis")
        return

    state.decisions_age_days = git_age_days(path)


def read_applications(state: VaultState) -> None:
    path = VAULT / "career" / "applications" / "CANDIDATURAS_TRACKER.md"
    if not path.is_file():
        state.errors.append("CANDIDATURAS_TRACKER.md ausente")
        return

    try:
        text = path.read_text(encoding="utf-8")
    except OSError as exc:
        state.errors.append(f"CANDIDATURAS_TRACKER.md ilegível: {exc}")
        return

    opened = text.count(BOX_OPEN)
    done = text.count(BOX_DONE)
    if opened == 0 and done == 0:
        state.errors.append("CANDIDATURAS_TRACKER.md sem marcadores ☐/☑")
        return

    state.applications_open = opened
    state.applications_done = done
    state.applications_age_days = git_age_days(path)


def read_mobility(state: VaultState) -> None:
    path = VAULT / "hub" / "deferred" / "CAREER_MOBILITY.md"
    if not path.is_file():
        state.errors.append("CAREER_MOBILITY.md ausente")
        return

    try:
        lines = path.read_text(encoding="utf-8").splitlines()
    except OSError as exc:
        state.errors.append(f"CAREER_MOBILITY.md ilegível: {exc}")
        return

    today = date.today()
    for raw in lines:
        match = CM_RE.match(raw)
        if not match:
            continue
        ident, title = match.group(1), match.group(2)

        due: date | None = None
        kind = None

        deadline = DEADLINE_RE.search(raw)
        if deadline:
            try:
                day, month, year = (int(x) for x in deadline.group(1).split("/"))
                due, kind = date(year, month, day), "deadline"
            except ValueError:
                pass
        else:
            gate = GATE_RE.search(raw)
            if gate:
                month = MONTHS.get(gate.group(1).lower()[:3])
                if month:
                    # "gate set/2026" = até o fim daquele mês
                    year = int(gate.group(2))
                    nxt = date(year + (month == 12), (month % 12) + 1, 1)
                    due, kind = date.fromordinal(nxt.toordinal() - 1), "gate"

        entry = {
            "id": ident,
            "title": re.sub(r"\*\*", "", title)[:150],
            "due": due.isoformat() if due else None,
            "kind": kind,
            "days": (due - today).days if due else None,
        }
        state.mobility.append(entry)

    if not state.mobility:
        state.errors.append("CAREER_MOBILITY.md sem itens CM-D reconhecíveis")


def read_sessions(state: VaultState) -> None:
    folder = VAULT / "hub" / "sessions"
    if not folder.is_dir():
        state.errors.append("hub/sessions/ ausente")
        return

    names = sorted(p.stem for p in folder.glob("*.md"))
    if not names:
        state.errors.append("hub/sessions/ vazio")
        return

    newest = names[-1]
    state.last_session = newest
    try:
        stamp = datetime.strptime(newest[:10], "%Y-%m-%d").date()
        state.last_session_age_days = (date.today() - stamp).days
    except ValueError:
        pass


def load() -> VaultState:
    state = VaultState()
    if not VAULT.is_dir():
        state.errors.append(f"vault não encontrado em {VAULT}")
        return state
    read_decisions(state)
    read_applications(state)
    read_mobility(state)
    read_sessions(state)
    return state
