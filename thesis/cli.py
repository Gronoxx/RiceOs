"""
CLI `tese` — espelha o idioma do `rice` / `rice-doctor`.

    tese pendencias        decisões ⬜ com idade e prioridade
    tese prazos            contagem regressiva
    tese retomar           sincroniza, mostra a última sessão e o que venceu
    tese fechar <ID> "…"   ⬜ → ✅ e commita

`fechar` é o motivo deste arquivo existir. Ratificar uma decisão custava abrir
o arquivo, achar a linha entre 151, editar a célula, salvar e commitar — e é
por isso que 122 itens acumularam 142 dias. Fechamento precisa custar uma
linha de comando, ou não acontece.
"""

from __future__ import annotations

import json
import subprocess
import sys
from datetime import date, datetime
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import vault  # noqa: E402

THESIS_JSON = Path.home() / ".config" / "rice" / "thesis.json"
REGISTER = vault.VAULT / "outputs" / "DECISION_REGISTER.md"

BOLD = "\033[1m"; DIM = "\033[2m"; RESET = "\033[0m"
RED = "\033[31m"; YELLOW = "\033[33m"; GREEN = "\033[32m"; BLUE = "\033[34m"

PRIORITY_COLOR = {
    "CRITICAL": RED, "HIGH": YELLOW, "MEDIUM": BLUE, "LOW": DIM,
}


def load_json() -> dict | None:
    if not THESIS_JSON.is_file():
        return None
    try:
        return json.loads(THESIS_JSON.read_text())
    except (OSError, json.JSONDecodeError):
        return None


def regenerate() -> None:
    subprocess.run([sys.executable, str(Path(__file__).parent / "gerar.py"), "--quiet"],
                   capture_output=True, timeout=60)


# ── pendencias ───────────────────────────────────────────────────────────

def cmd_pendencias(args: list[str]) -> int:
    state = vault.load()
    if state.errors:
        for err in state.errors:
            print(f"{RED}{err}{RESET}", file=sys.stderr)
        if not state.decisions:
            return 1

    opened = state.open_decisions
    order = {"CRITICAL": 0, "HIGH": 1, "MEDIUM": 2, "LOW": 3, None: 4}
    opened.sort(key=lambda d: (order.get(d.priority, 4), d.line))

    limit = 20
    for arg in args:
        if arg.isdigit():
            limit = int(arg)
        elif arg.lstrip("-").upper() in PRIORITY_COLOR:
            wanted = arg.lstrip("-").upper()
            opened = [d for d in opened if d.priority == wanted]

    age = state.decisions_age_days
    print(f"\n  {BOLD}{len(opened)} decisões abertas{RESET}"
          f"{DIM} · registro parado há {age} dias{RESET}\n" if age is not None
          else f"\n  {BOLD}{len(opened)} decisões abertas{RESET}\n")

    section = None
    for d in opened[:limit]:
        if d.section != section:
            section = d.section
            print(f"  {DIM}{section[:72]}{RESET}")
        color = PRIORITY_COLOR.get(d.priority, DIM)
        prio = (d.priority or "—")[:8]
        print(f"    {color}{prio:<8}{RESET} {BOLD}{d.handle:<12}{RESET} {d.text[:60]}")

    if len(opened) > limit:
        print(f"\n  {DIM}… e mais {len(opened) - limit}. Use `tese pendencias {len(opened)}`"
              f" ou filtre: `tese pendencias --critical`{RESET}")

    print(f"\n  {DIM}fechar:  tese fechar <ID> \"a decisão numa linha\"{RESET}\n")
    return 0


# ── prazos ───────────────────────────────────────────────────────────────

def cmd_prazos(_args: list[str]) -> int:
    regenerate()
    data = load_json()
    if not data:
        print("não consegui gerar o estado", file=sys.stderr)
        return 1

    print()
    overdue = data.get("vencidos", [])
    if overdue:
        print(f"  {RED}{BOLD}VENCIDOS{RESET}")
        for v in overdue:
            print(f"    {RED}{v['id']:<10} {v['dias']:+5d}d{RESET}  {v['titulo'][:58]}")
        print()

    futuros = [p for p in data.get("prazos", []) if p["dias"] >= 0]
    if futuros:
        print(f"  {BOLD}prazos{RESET}")
        for p in futuros:
            days = p["dias"]
            # RESET só quando houve cor: senão sobra escape órfão na saída.
            color = RED if days <= 14 else (YELLOW if days <= 45 else "")
            end = RESET if color else ""
            print(f"    {color}{p['sigla']:<10} {days:+5d}d{end}  {DIM}{p['data']}{RESET}"
                  f"  {p['titulo'][:52]}")
    else:
        # Silêncio aqui seria pior que erro: quem clonou o repositório veria uma
        # seção vazia e concluiria que a ferramenta está quebrada. Diga qual é o
        # caso e onde criar o arquivo.
        #
        # E note a diferença deliberada em relação ao sanitizar.py, que falha
        # FECHADO sem a lista dele: aquele, sem os literais, vazaria. Este não
        # publica nada, então travar seria só estorvo.
        import gerar
        if gerar.DEADLINES.is_file():
            print(f"  {DIM}nenhum prazo futuro configurado{RESET}")
        else:
            print(f"  {BOLD}prazos{RESET}")
            print(f"    {DIM}nenhum prazo configurado.{RESET}")
            print(f"    {DIM}copie thesis/prazos.example.toml para{RESET}")
            print(f"    {DIM}{gerar.DEADLINES}{RESET}")

    mob = [m for m in data.get("mobilidade", []) if m.get("days") is not None and m["days"] >= 0]
    if mob:
        print(f"\n  {BOLD}gates de mobilidade{RESET}")
        for m in sorted(mob, key=lambda x: x["days"]):
            print(f"    {m['id']:<10} {m['days']:+5d}d  {m['title'][:52]}")

    print()
    return 0


# ── retomar ──────────────────────────────────────────────────────────────

def cmd_retomar(_args: list[str]) -> int:
    """
    Sincroniza ANTES de qualquer coisa e recusa continuar se houver
    divergência.

    O buraco de 82 dias veio de push esquecido no Mac. O risco simétrico é
    começar a trabalhar aqui sobre uma cópia velha e criar divergência real.
    Este comando existe para tornar isso impossível de esquecer.
    """
    print(f"\n  {DIM}sincronizando o vault…{RESET}")

    status = subprocess.run(["git", "-C", str(vault.VAULT), "status", "--porcelain"],
                            capture_output=True, text=True, timeout=30)
    dirty = [l for l in status.stdout.splitlines() if l.strip()]
    if dirty:
        print(f"  {YELLOW}há {len(dirty)} arquivo(s) modificado(s) sem commit:{RESET}")
        for line in dirty[:5]:
            print(f"    {line}")
        print(f"\n  {RED}não sincronizo por cima de alteração local.{RESET}")
        print(f"  {DIM}commite ou descarte antes:  git -C '{vault.VAULT}' status{RESET}\n")
        return 1

    pull = subprocess.run(["git", "-C", str(vault.VAULT), "pull", "--rebase"],
                          capture_output=True, text=True, timeout=120)
    if pull.returncode != 0:
        print(f"  {RED}o pull falhou — resolva antes de trabalhar:{RESET}")
        print("    " + (pull.stderr.strip().splitlines() or ["erro desconhecido"])[0])
        print()
        return 1

    first = pull.stdout.strip().splitlines()[0] if pull.stdout.strip() else "sem novidades"
    print(f"  {GREEN}{first}{RESET}")

    regenerate()
    data = load_json() or {}

    sess = data.get("sessao", {})
    if sess.get("ultima"):
        print(f"\n  {BOLD}última sessão{RESET}  {sess['ultima']}"
              f"{DIM} · {sess.get('idade_dias')} dias atrás{RESET}")
        path = vault.VAULT / "hub" / "sessions" / f"{sess['ultima']}.md"
        if path.is_file():
            try:
                lines = path.read_text(encoding="utf-8").splitlines()
            except OSError:
                lines = []
            grab = False
            shown = 0
            for line in lines:
                low = line.lower()
                if any(k in low for k in ("próximos passos", "proximos passos", "next steps")):
                    grab = True
                    continue
                if grab:
                    if line.startswith("#") or shown >= 6:
                        break
                    if line.strip():
                        print(f"    {line.strip()[:74]}")
                        shown += 1

    overdue = data.get("vencidos", [])
    if overdue:
        print(f"\n  {RED}{BOLD}venceu desde então{RESET}")
        for v in overdue:
            print(f"    {RED}{v['id']:<10} {v['dias']:+4d}d{RESET}  {v['titulo'][:58]}")

    dec = data.get("decisoes", {})
    if dec.get("abertas"):
        crit = dec.get("criticas_abertas") or 0
        print(f"\n  {dec['abertas']} decisões abertas"
              + (f"{RED} · {crit} CRITICAL{RESET}" if crit else "")
              + f"{DIM} · registro parado há {dec.get('idade_dias')} dias{RESET}")

    print(f"\n  {DIM}tese pendencias · tese prazos · tese fechar <ID>{RESET}\n")
    return 0


# ── fechar ───────────────────────────────────────────────────────────────

def cmd_fechar(args: list[str]) -> int:
    if not args:
        print("uso: tese fechar <ID> \"a decisão numa linha\"", file=sys.stderr)
        return 1

    wanted = args[0]
    text = " ".join(args[1:]).strip()

    state = vault.load()
    if not state.decisions:
        print("não consegui ler o registro de decisões", file=sys.stderr)
        return 1

    # aceita "5.1" e a forma desambiguada "5.1@221"
    if "@" in wanted:
        ident, _, line_str = wanted.partition("@")
        matches = [d for d in state.decisions
                   if d.ident == ident and str(d.line) == line_str]
    else:
        matches = [d for d in state.decisions if d.ident == wanted]

    if not matches:
        print(f"{RED}ID '{wanted}' não existe no registro.{RESET}", file=sys.stderr)
        print(f"{DIM}veja os abertos com: tese pendencias{RESET}", file=sys.stderr)
        return 1

    # IDs se repetem entre seções no arquivo real (5.1 aparece duas vezes).
    # Fechar o errado seria pior que não fechar.
    if len(matches) > 1:
        print(f"{YELLOW}'{wanted}' aparece {len(matches)} vezes. "
              f"Use a forma com linha:{RESET}", file=sys.stderr)
        for d in matches:
            mark = "✅" if d.done else "⬜"
            print(f"  {mark} {BOLD}{d.handle}{RESET}  {DIM}{d.section[:40]}{RESET}"
                  f"  {d.text[:44]}", file=sys.stderr)
        return 1

    target = matches[0]
    if target.done:
        print(f"{YELLOW}{target.handle} já está fechado.{RESET}", file=sys.stderr)
        return 1

    if not text:
        print(f"{RED}falta a decisão.{RESET}", file=sys.stderr)
        print(f'{DIM}tese fechar {target.handle} "o que foi decidido"{RESET}', file=sys.stderr)
        return 1

    # ── edição cirúrgica ────────────────────────────────────────────────
    # Só a linha do item é reescrita; as outras 150 saem byte a byte iguais.
    try:
        original = REGISTER.read_text(encoding="utf-8")
    except OSError as exc:
        print(f"{RED}não consegui ler o registro: {exc}{RESET}", file=sys.stderr)
        return 1

    lines = original.split("\n")
    index = target.line - 1
    if index >= len(lines):
        print(f"{RED}o arquivo mudou desde a leitura — rode de novo.{RESET}", file=sys.stderr)
        return 1

    row = lines[index]
    cells = vault.split_row(row)
    column = vault.marker_column(cells)
    if column is None or vault.OPEN_MARK not in cells[column]:
        print(f"{RED}a linha {target.line} não tem marcador aberto. "
              f"O arquivo mudou?{RESET}", file=sys.stderr)
        return 1

    cells[column] = cells[column].replace(vault.OPEN_MARK, vault.DONE_MARK)

    # A decisão vai na última célula, preservando o que já houver lá.
    stamp = date.today().strftime("%d/%m/%Y")
    entry = f"**{text}** ({stamp})"
    if len(cells) > column + 1:
        existing = cells[-1].strip()
        cells[-1] = f"{existing} {entry}".strip() if existing else entry
    else:
        cells.append(entry)

    lines[index] = "| " + " | ".join(cells) + " |"
    REGISTER.write_text("\n".join(lines), encoding="utf-8")

    # ── verificação: exatamente uma linha mudou ─────────────────────────
    diff = subprocess.run(
        ["git", "-C", str(vault.VAULT), "diff", "--numstat", "--", str(REGISTER)],
        capture_output=True, text=True, timeout=30)
    numbers = diff.stdout.split()
    if len(numbers) >= 2 and (numbers[0] != "1" or numbers[1] != "1"):
        print(f"{RED}ABORTADO: o diff mudou {numbers[0]} linha(s), esperava 1. "
              f"Revertendo.{RESET}", file=sys.stderr)
        subprocess.run(["git", "-C", str(vault.VAULT), "checkout", "--", str(REGISTER)],
                       capture_output=True, timeout=30)
        return 1

    commit = subprocess.run(
        ["git", "-C", str(vault.VAULT), "commit", "-m",
         f"decision: fechar {target.ident} — {text[:60]}", "--", str(REGISTER)],
        capture_output=True, text=True, timeout=60)

    print(f"\n  {GREEN}✅ {target.handle} fechado{RESET}")
    print(f"  {DIM}{target.text[:66]}{RESET}")
    print(f"  {BOLD}{text[:70]}{RESET}")
    if commit.returncode == 0:
        print(f"  {DIM}commitado no vault{RESET}")
    else:
        print(f"  {YELLOW}editado, mas o commit falhou — commite à mão{RESET}")

    remaining = len(state.open_decisions) - 1
    print(f"\n  restam {remaining} abertas\n")
    return 0


USAGE = f"""{BOLD}tese{RESET} — ferramentas do vault da tese

  {BOLD}tese pendencias{RESET} [n] [--critical]   decisões abertas, por prioridade
  {BOLD}tese prazos{RESET}                        contagem regressiva
  {BOLD}tese retomar{RESET}                       sincroniza e mostra onde parou
  {BOLD}tese fechar{RESET} <ID> "decisão"         ⬜ → ✅ e commita
  {BOLD}tese gerar{RESET}                         regenera o thesis.json"""


def main() -> int:
    args = sys.argv[1:]
    if not args or args[0] in ("-h", "--help", "ajuda"):
        print(USAGE)
        return 0

    commands = {
        "pendencias": cmd_pendencias, "pend": cmd_pendencias,
        "prazos": cmd_prazos,
        "retomar": cmd_retomar,
        "fechar": cmd_fechar,
    }

    if args[0] == "gerar":
        regenerate()
        print(f"{THESIS_JSON} atualizado")
        return 0

    fn = commands.get(args[0])
    if fn is None:
        print(f"comando desconhecido: {args[0]}\n", file=sys.stderr)
        print(USAGE, file=sys.stderr)
        return 1

    return fn(args[1:])


if __name__ == "__main__":
    raise SystemExit(main())
