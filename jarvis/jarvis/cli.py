"""
Cliente de linha de comando do Jarvis.

Fala com o servico pelo socket e formata os eventos para leitura humana. O
overlay QML consome o mesmo protocolo, mas o JSON cru.
"""

from __future__ import annotations

import json
import os
import socket
import sys
from pathlib import Path

DIM = "\033[2m"
BOLD = "\033[1m"
YELLOW = "\033[33m"
RED = "\033[31m"
RESET = "\033[0m"


def socket_path() -> Path:
    runtime = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
    return Path(runtime) / "jarvis.sock"


def send(payload: dict) -> int:
    path = socket_path()
    if not path.exists():
        print("jarvis: o servico nao esta rodando.", file=sys.stderr)
        print("        ligue com:  systemctl --user start jarvis", file=sys.stderr)
        return 1

    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
            sock.settimeout(180)
            sock.connect(str(path))
            sock.sendall(json.dumps(payload, ensure_ascii=False).encode() + b"\n")
            return _read(sock)
    except (ConnectionRefusedError, FileNotFoundError):
        print("jarvis: nao consegui falar com o servico.", file=sys.stderr)
        return 1
    except socket.timeout:
        print("jarvis: o modelo demorou demais.", file=sys.stderr)
        return 1


def _read(sock: socket.socket) -> int:
    buffer = b""
    while True:
        try:
            chunk = sock.recv(8192)
        except socket.timeout:
            print("jarvis: sem resposta.", file=sys.stderr)
            return 1
        if not chunk:
            return 0

        buffer += chunk
        while b"\n" in buffer:
            line, buffer = buffer.split(b"\n", 1)
            if not line.strip():
                continue
            try:
                event = json.loads(line)
            except json.JSONDecodeError:
                continue

            kind = event.get("kind")

            if kind == "tool":
                print(f"  {DIM}{event.get('text', '')}{RESET}", flush=True)

            elif kind == "confirm":
                print(f"\n  {YELLOW}{BOLD}confirmar:{RESET} {event.get('preview', '')}",
                      flush=True)
                print(f"  {DIM}jarvis --sim   para aprovar"
                      f"   ·   jarvis --nao   para cancelar{RESET}\n", flush=True)
                return 0

            elif kind == "text":
                text = event.get("text", "")
                if text:
                    print(text, flush=True)

            elif kind == "error":
                print(f"  {RED}{event.get('text', '')}{RESET}", file=sys.stderr, flush=True)

            elif kind == "pong":
                print("  o servico esta no ar", flush=True)
                return 0

            elif kind == "done":
                return 0


USAGE = """uso:
  jarvis "sua pergunta"      pergunta ao assistente
  jarvis --sim | --nao       responde a uma confirmacao pendente
  jarvis --undo              desfaz a ultima acao de arquivo
  jarvis --reset             esquece a conversa
  jarvis --ping              verifica se o servico esta no ar"""


def main() -> int:
    args = sys.argv[1:]
    if not args:
        print(USAGE, file=sys.stderr)
        return 1

    flags = {
        "--sim": {"cmd": "confirm", "approved": True},
        "--yes": {"cmd": "confirm", "approved": True},
        "--nao": {"cmd": "confirm", "approved": False},
        "--no":  {"cmd": "confirm", "approved": False},
        "--undo":  {"cmd": "undo"},
        "--reset": {"cmd": "reset"},
        "--ping":  {"cmd": "ping"},
    }

    if args[0] in flags:
        return send(flags[args[0]])
    if args[0] in ("-h", "--help"):
        print(USAGE)
        return 0

    return send({"cmd": "ask", "text": " ".join(args)})


if __name__ == "__main__":
    raise SystemExit(main())
