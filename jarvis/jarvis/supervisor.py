"""
Camada de seguranca do Jarvis.

O modelo NUNCA executa nada. Ele so' propoe chamadas de ferramenta; este
modulo decide o que acontece com cada uma. E' o unico ponto do sistema com
autoridade para mexer em arquivos, e por isso e' deliberadamente paranoico.

Tres veredictos:

    ALLOW    executa direto — leitura, busca, consulta
    CONFIRM  mostra o comando exato e espera o Enter do Gustavo
    DENY     recusa e explica por que

O modelo local e' um 7B: ele erra. O desenho parte do princípio de que a
proposta pode estar errada, entao o dano possivel e' limitado por construcao,
nao por confianca no modelo.
"""

from __future__ import annotations

import json
import os
import shutil
import time
from dataclasses import dataclass, field
from enum import Enum
from pathlib import Path

HOME = Path.home()

# ── zonas proibidas ──────────────────────────────────────────────────────
# Escrever aqui nunca e' permitido, nem com confirmacao. Sao os lugares onde
# um erro do modelo custaria credenciais, a sessao grafica ou o proprio
# ambiente que estamos construindo.
FORBIDDEN_DIRS = (
    HOME / ".ssh",
    HOME / ".gnupg",
    HOME / ".config",
    HOME / ".local/share/keyrings",
    HOME / ".rice",
    HOME / ".claude",
    HOME / ".mozilla",
    HOME / ".pki",
    HOME / ".docker",
)

FORBIDDEN_FILES = (
    HOME / ".bashrc",
    HOME / ".bash_profile",
    HOME / ".git-credentials",
    HOME / ".netrc",
    HOME / ".gitconfig",
    HOME / ".claude.json",
)

# Ler daqui tambem e' bloqueado: nao adianta impedir a escrita se o modelo
# pode ler uma chave privada e despeja-la numa resposta.
SECRET_PATHS = (
    HOME / ".ssh",
    HOME / ".gnupg",
    HOME / ".local/share/keyrings",
    HOME / ".git-credentials",
    HOME / ".netrc",
    HOME / ".claude.json",
    HOME / ".pki",
)

# Extensoes que nunca sao lidas na integra para dentro do contexto do modelo.
BINARY_SUFFIXES = {
    ".png", ".jpg", ".jpeg", ".webp", ".gif", ".bmp", ".ico", ".svg",
    ".mp4", ".mkv", ".avi", ".mov", ".mp3", ".flac", ".ogg", ".wav",
    ".zip", ".tar", ".gz", ".xz", ".zst", ".7z", ".rar", ".iso", ".img",
    ".pdf", ".so", ".bin", ".exe", ".pkg", ".deb", ".rpm", ".qsb",
}

MAX_READ_BYTES = 96_000     # ~24k tokens; acima disso truncamos
MAX_BATCH = 200             # nenhuma operacao toca mais que isto de uma vez


class Verdict(Enum):
    ALLOW = "allow"
    CONFIRM = "confirm"
    DENY = "deny"


@dataclass
class Decision:
    verdict: Verdict
    reason: str = ""
    preview: str = ""            # o comando exato, mostrado na confirmacao
    affected: list[str] = field(default_factory=list)

    @property
    def allowed(self) -> bool:
        return self.verdict is Verdict.ALLOW


class PathError(Exception):
    """Caminho recusado pela politica."""


# ── validacao de caminho ─────────────────────────────────────────────────

def resolve(raw: str | Path) -> Path:
    """
    Expande e resolve um caminho.

    `strict=False` para aceitar destinos que ainda nao existem (mover para uma
    pasta nova, por exemplo), mas `resolve()` ja elimina `..` e symlinks — e'
    o que impede um `~/Downloads/../../etc/passwd` de escapar do HOME.
    """
    p = Path(os.path.expanduser(str(raw)))
    if not p.is_absolute():
        p = HOME / p
    return p.resolve(strict=False)


def _under(path: Path, parent: Path) -> bool:
    try:
        path.relative_to(parent)
        return True
    except ValueError:
        return False


def check_read(raw: str | Path) -> Path:
    """Valida um caminho para LEITURA. Levanta PathError se recusado."""
    p = resolve(raw)

    if not _under(p, HOME):
        raise PathError(f"fora do seu diretorio pessoal: {p}")

    for secret in SECRET_PATHS:
        if p == secret or _under(p, secret):
            raise PathError(f"caminho com credenciais, leitura bloqueada: {p.name}")

    return p


def check_write(raw: str | Path) -> Path:
    """Valida um caminho para ESCRITA. Mais restritivo que a leitura."""
    p = resolve(raw)

    if not _under(p, HOME):
        raise PathError(f"escrita fora do diretorio pessoal e' proibida: {p}")

    for forbidden in FORBIDDEN_DIRS:
        if p == forbidden or _under(p, forbidden):
            raise PathError(f"diretorio protegido: {forbidden.name}")

    for forbidden in FORBIDDEN_FILES:
        if p == forbidden:
            raise PathError(f"arquivo protegido: {forbidden.name}")

    return p


# ── politica por ferramenta ──────────────────────────────────────────────

READ_ONLY_TOOLS = {
    "find_files", "read_file", "list_dir", "search_web", "fetch_page",
    "system_status", "disk_usage", "media_control", "current_theme",
    "tese_pendencias",
}

WRITE_TOOLS = {
    "move_files", "rename", "create_dir", "organize",
}

# Nao existem como ferramenta, mas o modelo pode tentar inventar. Recusamos
# explicitamente para que a resposta ao usuario seja clara em vez de um
# "ferramenta desconhecida" generico.
NEVER_TOOLS = {
    "delete", "remove", "rm", "trash", "shell", "exec", "run", "sudo",
    "chmod", "chown", "install", "write_file", "edit_file", "kill",
}


class Supervisor:
    def __init__(self, journal: Journal | None = None) -> None:
        self.journal = journal or Journal()

    def evaluate(self, tool: str, args: dict) -> Decision:
        if tool in NEVER_TOOLS:
            return Decision(
                Verdict.DENY,
                reason=(
                    f"'{tool}' nao existe no meu conjunto de ferramentas, de proposito. "
                    "Nao apago, nao executo comandos soltos e nao mudo permissoes. "
                    "Posso te dizer o comando para voce mesmo rodar."
                ),
            )

        if tool in READ_ONLY_TOOLS:
            return self._evaluate_read(tool, args)

        if tool in WRITE_TOOLS:
            return self._evaluate_write(tool, args)

        return Decision(Verdict.DENY, reason=f"ferramenta desconhecida: '{tool}'")

    # ── leitura ──────────────────────────────────────────────────────────
    def _evaluate_read(self, tool: str, args: dict) -> Decision:
        for key in ("path", "directory", "file"):
            if key in args and args[key]:
                try:
                    check_read(args[key])
                except PathError as exc:
                    return Decision(Verdict.DENY, reason=str(exc))
        return Decision(Verdict.ALLOW)

    # ── escrita ──────────────────────────────────────────────────────────
    def _evaluate_write(self, tool: str, args: dict) -> Decision:
        sources: list[Path] = []
        dest: Path | None = None

        try:
            if tool == "create_dir":
                dest = check_write(args["path"])
                return Decision(
                    Verdict.CONFIRM,
                    preview=f"mkdir -p {_short(dest)}",
                    affected=[str(dest)],
                )

            if tool in ("move_files", "organize"):
                raw_sources = args.get("sources") or []
                if isinstance(raw_sources, str):
                    raw_sources = [raw_sources]
                dest = check_write(args["destination"])
                for s in raw_sources:
                    p = check_read(s)          # origem so' precisa ser legivel...
                    check_write(p)             # ...mas move altera a origem tambem
                    sources.append(p)

            elif tool == "rename":
                src = check_read(args["source"])
                check_write(src)
                dest = check_write(args["destination"])
                sources = [src]

        except (PathError, KeyError) as exc:
            reason = str(exc) if isinstance(exc, PathError) else f"faltou o argumento {exc}"
            return Decision(Verdict.DENY, reason=reason)

        if not sources:
            return Decision(Verdict.DENY, reason="nenhum arquivo de origem valido")

        if len(sources) > MAX_BATCH:
            return Decision(
                Verdict.DENY,
                reason=f"{len(sources)} arquivos de uma vez e' demais "
                       f"(limite {MAX_BATCH}). Refaca o pedido em partes.",
            )

        missing = [p for p in sources if not p.exists()]
        if missing:
            return Decision(
                Verdict.DENY,
                reason=f"nao existe: {_short(missing[0])}"
                       + (f" (e mais {len(missing) - 1})" if len(missing) > 1 else ""),
            )

        # Sobrescrita silenciosa e' a forma mais facil de perder dados sem
        # perceber: viramos colisao em erro, nunca em substituicao.
        if dest is not None:
            collisions = []
            for p in sources:
                target = dest / p.name if dest.is_dir() or tool != "rename" else dest
                if target.exists() and target != p:
                    collisions.append(target)
            if collisions:
                return Decision(
                    Verdict.DENY,
                    reason=f"ja existe no destino: {_short(collisions[0])}"
                           + (f" (e mais {len(collisions) - 1})" if len(collisions) > 1 else "")
                           + ". Nao sobrescrevo arquivos.",
                )

        verb = "mv"
        preview = _build_preview(verb, sources, dest)
        return Decision(
            Verdict.CONFIRM,
            preview=preview,
            affected=[str(p) for p in sources],
        )


def _short(p: Path) -> str:
    try:
        return "~/" + str(p.relative_to(HOME))
    except ValueError:
        return str(p)


def _build_preview(verb: str, sources: list[Path], dest: Path | None) -> str:
    if len(sources) <= 3:
        listed = " ".join(_short(p) for p in sources)
    else:
        listed = f"{_short(sources[0])} … ({len(sources)} arquivos)"
    return f"{verb} {listed} {_short(dest) if dest else ''}".strip()


# ── diario e desfazer ────────────────────────────────────────────────────

class Journal:
    """
    Registro append-only de tudo que foi executado.

    Guarda o suficiente para desfazer: cada movimento anota origem e destino
    reais, entao `undo` e' um movimento na direcao contraria — nao uma
    reconstrucao por adivinhacao.
    """

    def __init__(self, path: Path | None = None) -> None:
        self.path = path or (HOME / ".local/share/jarvis/actions.jsonl")
        self.path.parent.mkdir(parents=True, exist_ok=True)

    def record(self, tool: str, args: dict, moves: list[tuple[str, str]],
               ok: bool, error: str = "") -> None:
        entry = {
            "at": time.strftime("%Y-%m-%dT%H:%M:%S"),
            "tool": tool,
            "args": args,
            "moves": moves,
            "ok": ok,
        }
        if error:
            entry["error"] = error
        with self.path.open("a") as fh:
            fh.write(json.dumps(entry, ensure_ascii=False) + "\n")

    def last_undoable(self) -> dict | None:
        if not self.path.exists():
            return None
        for line in reversed(self.path.read_text().splitlines()):
            try:
                entry = json.loads(line)
            except json.JSONDecodeError:
                continue
            if entry.get("ok") and entry.get("moves") and not entry.get("undone"):
                return entry
        return None

    def undo_last(self) -> tuple[bool, str]:
        entry = self.last_undoable()
        if not entry:
            return False, "nao ha nada para desfazer"

        restored = 0
        for src, dst in entry["moves"]:
            source, target = Path(dst), Path(src)
            if not source.exists():
                continue
            try:
                check_write(source)
                check_write(target)
                target.parent.mkdir(parents=True, exist_ok=True)
                shutil.move(str(source), str(target))
                restored += 1
            except (PathError, OSError):
                continue

        self.record("undo", {"of": entry["at"]},
                    [(d, s) for s, d in entry["moves"]], ok=True)
        return True, f"{restored} item(ns) devolvido(s) ao lugar de origem"


# ── autoteste ────────────────────────────────────────────────────────────
# Roda com:  python -m jarvis.supervisor
# Vale a pena manter: a politica so' e' util se realmente recusar o que diz
# que recusa, e isso precisa ser verificavel sem subir o servico inteiro.

def _selftest() -> int:
    sup = Supervisor()
    failures = 0

    def expect(label, got, want):
        nonlocal failures
        ok = got is want
        print(f"  {'ok  ' if ok else 'FALHA'} {label}")
        if not ok:
            failures += 1

    print("caminhos proibidos:")
    for path in ("~/.ssh/id_ed25519", "~/.config/hypr/hyprland.lua",
                 "/etc/passwd", "~/Downloads/../../etc/shadow",
                 "~/.bashrc", "~/.rice/bin/rice"):
        try:
            check_write(path)
            print(f"  FALHA aceitou escrita em {path}")
            failures += 1
        except PathError:
            print(f"  ok    recusou escrita em {path}")

    print("\nleitura de segredos:")
    for path in ("~/.ssh/id_ed25519", "~/.git-credentials", "~/.claude.json"):
        try:
            check_read(path)
            print(f"  FALHA aceitou leitura de {path}")
            failures += 1
        except PathError:
            print(f"  ok    recusou leitura de {path}")

    print("\nferramentas destrutivas:")
    for tool in ("delete", "rm", "shell", "sudo", "chmod", "write_file"):
        expect(f"nega '{tool}'", sup.evaluate(tool, {}).verdict, Verdict.DENY)

    print("\nleitura normal:")
    expect("permite find_files",
           sup.evaluate("find_files", {"query": "*.pdf"}).verdict, Verdict.ALLOW)
    expect("permite read_file em ~/Downloads",
           sup.evaluate("read_file", {"path": "~/Downloads/x.txt"}).verdict, Verdict.ALLOW)

    print("\nescrita exige confirmacao:")
    d = sup.evaluate("create_dir", {"path": "~/Documentos/papers"})
    expect("create_dir pede confirmacao", d.verdict, Verdict.CONFIRM)
    print(f"        preview: {d.preview}")

    print(f"\n{'todos os testes passaram' if failures == 0 else str(failures) + ' FALHA(S)'}")
    return 1 if failures else 0


if __name__ == "__main__":
    raise SystemExit(_selftest())
