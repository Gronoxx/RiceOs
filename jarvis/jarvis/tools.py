"""
Ferramentas do Jarvis.

Cada funcao aqui e' um verbo que o modelo pode propor. Nenhuma delas checa
permissao: quem decide e' o supervisor, e este modulo so' e' chamado depois
que uma Decision saiu como ALLOW (ou CONFIRM aprovado). Manter a decisao fora
daqui evita o erro classico de ter duas politicas divergindo com o tempo.
"""

from __future__ import annotations

import json
import os
import shutil
import subprocess
from pathlib import Path

from .supervisor import (
    BINARY_SUFFIXES,
    HOME,
    MAX_READ_BYTES,
    check_read,
    check_write,
    resolve,
)

TIMEOUT = 20


def _run(cmd: list[str], timeout: int = TIMEOUT) -> str:
    try:
        out = subprocess.run(cmd, capture_output=True, text=True, timeout=timeout)
        return (out.stdout or out.stderr).strip()
    except FileNotFoundError:
        return f"(comando indisponivel: {cmd[0]})"
    except subprocess.TimeoutExpired:
        return "(a operacao demorou demais e foi interrompida)"


def _short(p: Path | str) -> str:
    p = Path(p)
    try:
        return "~/" + str(p.relative_to(HOME))
    except ValueError:
        return str(p)


# ── leitura ──────────────────────────────────────────────────────────────

def find_files(query: str, directory: str = "~", limit: int = 40) -> str:
    """Procura por nome. `fd` respeita .gitignore, o que evita despejar
    node_modules e .venv na resposta."""
    base = check_read(directory)
    if not base.is_dir():
        return f"nao e' uma pasta: {_short(base)}"

    out = _run([
        "fd", "--hidden", "--follow",
        "--exclude", ".git", "--exclude", "node_modules", "--exclude", ".venv",
        "--max-results", str(limit),
        query, str(base),
    ])
    if not out:
        return f"nada encontrado para '{query}' em {_short(base)}"

    lines = [_short(l) for l in out.splitlines()]
    head = f"{len(lines)} resultado(s) para '{query}':"
    return head + "\n" + "\n".join(lines)


def list_dir(path: str = "~", limit: int = 60) -> str:
    p = check_read(path)
    if not p.is_dir():
        return f"nao e' uma pasta: {_short(p)}"

    entries = sorted(p.iterdir(), key=lambda e: (not e.is_dir(), e.name.lower()))
    lines = []
    for e in entries[:limit]:
        if e.is_dir():
            lines.append(f"  {e.name}/")
        else:
            try:
                size = e.stat().st_size
                lines.append(f"  {e.name}  ({_human(size)})")
            except OSError:
                lines.append(f"  {e.name}")

    more = len(entries) - limit
    body = "\n".join(lines)
    if more > 0:
        body += f"\n  … e mais {more}"
    return f"{_short(p)} — {len(entries)} item(ns):\n{body}"


def read_file(path: str) -> str:
    p = check_read(path)
    if not p.exists():
        return f"nao existe: {_short(p)}"
    if p.is_dir():
        return list_dir(str(p))
    if p.suffix.lower() in BINARY_SUFFIXES:
        return (f"{_short(p)} e' binario ({_human(p.stat().st_size)}), "
                "nao vou tentar ler como texto.")

    try:
        data = p.read_bytes()[:MAX_READ_BYTES]
        text = data.decode("utf-8", errors="replace")
    except OSError as exc:
        return f"nao consegui ler: {exc}"

    truncated = p.stat().st_size > MAX_READ_BYTES
    header = f"{_short(p)} ({_human(p.stat().st_size)})"
    if truncated:
        header += " — mostrando apenas o inicio"
    return f"{header}:\n\n{text}"


def disk_usage() -> str:
    return _run(["df", "-h", "-x", "tmpfs", "-x", "devtmpfs"])


def system_status() -> str:
    parts = []

    load = os.getloadavg()
    parts.append(f"carga: {load[0]:.2f} {load[1]:.2f} {load[2]:.2f}")

    try:
        mem = Path("/proc/meminfo").read_text()
        total = int(_grep(mem, "MemTotal")) // 1024
        avail = int(_grep(mem, "MemAvailable")) // 1024
        parts.append(f"memoria: {total - avail}MB em uso de {total}MB")
    except (OSError, ValueError, TypeError):
        pass

    gpu = _run(["nvidia-smi", "--query-gpu=utilization.gpu,memory.used,memory.total,temperature.gpu",
                "--format=csv,noheader"], timeout=8)
    if gpu and "indisponivel" not in gpu:
        parts.append(f"gpu: {gpu}")

    root = shutil.disk_usage("/")
    parts.append(f"disco /: {_human(root.free)} livres de {_human(root.total)}")

    home = shutil.disk_usage(HOME)
    parts.append(f"disco ~: {_human(home.free)} livres de {_human(home.total)}")

    uptime = _run(["uptime", "-p"], timeout=5)
    if uptime:
        parts.append(f"ligado ha {uptime.replace('up ', '')}")

    return "\n".join(parts)


def current_theme() -> str:
    marker = HOME / ".rice/state/current"
    if not marker.exists():
        return "nenhum tema aplicado"
    name = marker.read_text().strip()
    cfg = HOME / ".config/rice/theme.json"
    if cfg.exists():
        try:
            d = json.loads(cfg.read_text())
            return (f"tema ativo: {d['meta']['label']} ({name}), "
                    f"shader {d['shader']['name']}")
        except (json.JSONDecodeError, KeyError):
            pass
    return f"tema ativo: {name}"


def media_control(action: str = "status") -> str:
    """play, pause, toggle, next, previous, status."""
    mapping = {
        "play": ["play"], "pause": ["pause"], "toggle": ["play-pause"],
        "next": ["next"], "previous": ["previous"], "prev": ["previous"],
    }
    if action in ("status", ""):
        title = _run(["playerctl", "metadata", "--format",
                      "{{artist}} — {{title}} [{{status}}]"], timeout=6)
        return title or "nada tocando"
    if action not in mapping:
        return f"acao desconhecida: {action}"
    _run(["playerctl", *mapping[action]], timeout=6)
    return _run(["playerctl", "metadata", "--format",
                 "{{artist}} — {{title}} [{{status}}]"], timeout=6) or "ok"


def search_web(query: str, limit: int = 5) -> str:
    """Busca sem chave de API e sem container — o ddgs fala direto com o
    DuckDuckGo."""
    try:
        from ddgs import DDGS
    except ImportError:
        return "busca na web indisponivel (pacote 'ddgs' nao instalado)"

    try:
        with DDGS() as ddgs:
            results = list(ddgs.text(query, max_results=limit))
    except Exception as exc:                      # a rede falha de muitas formas
        return f"a busca falhou: {exc}"

    if not results:
        return f"nada encontrado para '{query}'"

    lines = []
    for i, r in enumerate(results, 1):
        lines.append(f"{i}. {r.get('title', '(sem titulo)')}")
        body = (r.get('body') or "").strip().replace("\n", " ")
        if body:
            lines.append(f"   {body[:220]}")
        if r.get("href"):
            lines.append(f"   {r['href']}")
    return "\n".join(lines)


def tese_pendencias() -> str:
    """
    Estado do vault da tese: decisoes abertas, prazos e o que venceu.

    Le o mesmo ~/.config/rice/thesis.json que a barra usa — o parser vive em
    ~/.rice/thesis/vault.py e nao e' reimplementado aqui. Se o arquivo nao
    existir ou estiver velho, diz isso em vez de inventar numero.
    """
    path = Path.home() / ".config" / "rice" / "thesis.json"
    if not path.is_file():
        return ("o estado da tese ainda nao foi gerado. "
                "rode: ~/.rice/thesis/gerar.py")

    try:
        data = json.loads(path.read_text())
    except (OSError, json.JSONDecodeError) as exc:
        return f"nao consegui ler o estado da tese: {exc}"

    linhas = []
    dec = data.get("decisoes", {})
    if dec.get("abertas") is None:
        linhas.append("decisoes: nao foi possivel contar (formato mudou?)")
    else:
        parte = f"{dec['abertas']} decisoes abertas"
        if dec.get("criticas_abertas"):
            parte += f", {dec['criticas_abertas']} CRITICAL"
        if dec.get("idade_dias") is not None:
            parte += f"; o registro esta parado ha {dec['idade_dias']} dias"
        linhas.append(parte)

    cand = data.get("candidaturas", {})
    if cand.get("abertas") is not None:
        linhas.append(f"candidaturas: {cand['abertas']} em aberto, "
                      f"{cand.get('enviadas', 0)} enviada(s)"
                      + (f", paradas ha {cand['idade_dias']} dias"
                         if cand.get("idade_dias") is not None else ""))

    vencidos = data.get("vencidos") or []
    if vencidos:
        linhas.append("VENCIDOS:")
        for v in vencidos[:5]:
            linhas.append(f"  {v['id']}: {v['dias']} dias — {v['titulo'][:70]}")

    prox = data.get("proximo_prazo")
    if prox:
        linhas.append(f"proximo prazo: {prox['sigla']} em {prox['dias']} dias "
                      f"({prox['data']}) — {prox['titulo'][:70]}")

    sess = data.get("sessao", {})
    if sess.get("ultima"):
        linhas.append(f"ultima sessao de trabalho: {sess['ultima']} "
                      f"({sess.get('idade_dias')} dias atras)")

    if data.get("erros"):
        linhas.append("avisos do gerador: " + "; ".join(data["erros"][:3]))

    return "\n".join(linhas)


# ── escrita (so' apos confirmacao) ───────────────────────────────────────

def create_dir(path: str) -> tuple[str, list[tuple[str, str]]]:
    p = check_write(path)
    p.mkdir(parents=True, exist_ok=True)
    return f"pasta criada: {_short(p)}", []


def move_files(sources: list[str] | str, destination: str) -> tuple[str, list[tuple[str, str]]]:
    if isinstance(sources, str):
        sources = [sources]

    dest = check_write(destination)
    dest.mkdir(parents=True, exist_ok=True)

    moves: list[tuple[str, str]] = []
    errors: list[str] = []

    for raw in sources:
        src = check_write(check_read(raw))
        target = dest / src.name
        if target.exists():
            errors.append(f"{src.name} (ja existe no destino)")
            continue
        try:
            shutil.move(str(src), str(target))
            moves.append((str(src), str(target)))
        except OSError as exc:
            errors.append(f"{src.name} ({exc})")

    msg = f"{len(moves)} item(ns) movido(s) para {_short(dest)}"
    if errors:
        msg += "\nnao movidos: " + ", ".join(errors[:5])
        if len(errors) > 5:
            msg += f" e mais {len(errors) - 5}"
    return msg, moves


def rename(source: str, destination: str) -> tuple[str, list[tuple[str, str]]]:
    src = check_write(check_read(source))
    dst = check_write(destination)
    if dst.exists():
        return f"ja existe: {_short(dst)} — nao sobrescrevo", []
    dst.parent.mkdir(parents=True, exist_ok=True)
    shutil.move(str(src), str(dst))
    return f"{_short(src)} -> {_short(dst)}", [(str(src), str(dst))]


def organize(sources: list[str], destination: str) -> tuple[str, list[tuple[str, str]]]:
    """Igual a move_files; existe como verbo separado porque e' assim que o
    pedido costuma chegar ('organiza meus PDFs')."""
    return move_files(sources, destination)


# ── util ─────────────────────────────────────────────────────────────────

def _grep(text: str, key: str) -> str | None:
    for line in text.splitlines():
        if line.startswith(key):
            return line.split()[1]
    return None


def _human(n: float) -> str:
    for unit in ("B", "KB", "MB", "GB", "TB"):
        if n < 1024 or unit == "TB":
            return f"{n:.0f}{unit}" if unit == "B" else f"{n:.1f}{unit}"
        n /= 1024
    return f"{n:.1f}TB"


# Mapa nome -> funcao, consumido pelo executor.
READERS = {
    "find_files": find_files,
    "list_dir": list_dir,
    "read_file": read_file,
    "search_web": search_web,
    "system_status": system_status,
    "disk_usage": disk_usage,
    "media_control": media_control,
    "current_theme": current_theme,
    "tese_pendencias": tese_pendencias,
}

WRITERS = {
    "create_dir": create_dir,
    "move_files": move_files,
    "rename": rename,
    "organize": organize,
}
