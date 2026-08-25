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
import os
from pathlib import Path

# ── ONDE FICA O VAULT ────────────────────────────────────────────────────────
# Vem do ambiente, com `~/vault` como padrao.
#
# Antes esta linha trazia um caminho fixo de uma maquina especifica. Caminho
# pessoal dentro do codigo e' defeito por dois motivos: quebra para qualquer
# outra pessoa que rode isto, e publica a arvore de diretorios de quem escreveu.
VAULT = Path(os.environ.get("TORNEIO_VAULT", Path.home() / "vault"))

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
    opened_at: int | None = None   # epoch da primeira aparicao no historico
    age_days: int | None = None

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
    decisions_age_is_floor: bool = False
    oldest_open: dict | None = None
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


def _table_ids(text: str) -> set[tuple[str, str]]:
    """(ident, secao) de cada linha de tabela que carrega marcador de status."""
    found: set[tuple[str, str]] = set()
    section = ""
    for raw in text.splitlines():
        if raw.startswith("#"):
            section = raw.lstrip("#").strip()
            continue
        cells = split_row(raw)
        if len(cells) < 3 or marker_column(cells) is None:
            continue
        match = ID_RE.match(cells[0])
        found.add(((match.group(1) if match else cells[0][:16]), section))
    return found


def first_seen(path: Path, wanted: set[tuple[str, str]]) -> tuple[dict, int | None]:
    """
    Epoch em que cada (ident, secao) apareceu pela primeira vez no historico.

    Por que nao o mtime nem a data do ultimo commit do arquivo: os dois medem
    "quando o ARQUIVO foi tocado" e zeram assim que alguem fecha qualquer item.
    Em 20/08/2026 tres decisoes foram ratificadas e o contador caiu de 143 para
    0 — justamente no dia em que o trabalho de fechamento comecou. O que o
    alarme precisa dizer e' ha quanto tempo a DECISAO MAIS ANTIGA espera, e isso
    nao muda porque uma outra decisao foi fechada.

    Varre do commit mais antigo para o mais novo e sai assim que todos os itens
    procurados ja apareceram — na pratica o primeiro commit resolve quase tudo.
    """
    try:
        rel = str(path.relative_to(VAULT))
    except ValueError:
        return {}, None

    try:
        log = subprocess.run(
            ["git", "-C", str(VAULT), "log", "--reverse", "--format=%H %ct", "--", rel],
            capture_output=True, text=True, timeout=30,
        ).stdout.strip().splitlines()
    except (subprocess.SubprocessError, OSError):
        return {}, None

    seen: dict[tuple[str, str], int] = {}
    oldest_stamp: int | None = None

    for entry in log:
        parts = entry.split()
        if len(parts) != 2:
            continue
        sha = parts[0]
        try:
            stamp = int(parts[1])
        except ValueError:
            continue
        if oldest_stamp is None:
            oldest_stamp = stamp
        try:
            blob = subprocess.run(
                ["git", "-C", str(VAULT), "show", f"{sha}:{rel}"],
                capture_output=True, text=True, timeout=30,
            ).stdout
        except (subprocess.SubprocessError, OSError):
            continue
        for key in _table_ids(blob):
            seen.setdefault(key, stamp)
        if wanted and wanted <= seen.keys():
            break

    return seen, oldest_stamp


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

    wanted = {(d.ident, d.section) for d in state.decisions}
    ages, oldest_stamp = first_seen(path, wanted)
    now = datetime.now()

    for d in state.decisions:
        stamp = ages.get((d.ident, d.section))
        if stamp is not None:
            d.opened_at = stamp
            d.age_days = (now - datetime.fromtimestamp(stamp)).days

    aged = [d for d in state.open_decisions if d.age_days is not None]
    if aged:
        eldest = max(aged, key=lambda d: d.age_days or 0)
        state.decisions_age_days = eldest.age_days
        state.oldest_open = {
            "id": eldest.handle,
            "texto": eldest.text[:90],
            "prioridade": eldest.priority,
            "dias": eldest.age_days,
        }
        # Piso, nao valor exato: o historico do vault comeca num squash de
        # ~1000 snapshots (30/03/2026), que achatou tudo que veio antes.
        state.decisions_age_is_floor = (
            oldest_stamp is not None and eldest.opened_at == oldest_stamp
        )
    else:
        # Sem datacao possivel: travessao, nunca zero.
        state.decisions_age_days = None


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
