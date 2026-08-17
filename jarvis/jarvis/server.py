"""
Servidor do Jarvis: um socket Unix que fala JSON linha a linha.

Existe para que o modelo fique carregado entre perguntas. Subir o Ollama e
encher a VRAM a cada pergunta custaria varios segundos; com o servico vivo, a
segunda pergunta responde na hora.

Protocolo — uma linha JSON por mensagem, nos dois sentidos:

    -> {"cmd": "ask", "text": "onde estao meus pdfs?"}
    <- {"kind": "tool", "tool": "find_files", "text": "procurando…"}
    <- {"kind": "text", "text": "estao em ~/Downloads"}
    <- {"kind": "done"}

    -> {"cmd": "confirm", "approved": true}
    -> {"cmd": "reset"}
    -> {"cmd": "undo"}
"""

from __future__ import annotations

import json
import os
import socket
import threading
from pathlib import Path

from .agent import Agent
from .supervisor import Journal


def socket_path() -> Path:
    runtime = os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}")
    return Path(runtime) / "jarvis.sock"


class Server:
    def __init__(self) -> None:
        self.agent = Agent()
        self.journal = Journal()
        # Uma conversa por vez: duas perguntas simultaneas disputariam a VRAM
        # e as duas ficariam lentas.
        self.lock = threading.Lock()

    def serve_forever(self) -> None:
        path = socket_path()
        if path.exists():
            path.unlink()

        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as srv:
            srv.bind(str(path))
            path.chmod(0o600)          # so' o dono fala com o Jarvis
            srv.listen(4)
            print(f"jarvis escutando em {path}", flush=True)

            while True:
                conn, _ = srv.accept()
                threading.Thread(target=self._handle, args=(conn,), daemon=True).start()

    def _handle(self, conn: socket.socket) -> None:
        with conn:
            buffer = b""
            while True:
                chunk = conn.recv(8192)
                if not chunk:
                    return
                buffer += chunk
                while b"\n" in buffer:
                    line, buffer = buffer.split(b"\n", 1)
                    if line.strip():
                        self._dispatch(conn, line)

    def _dispatch(self, conn: socket.socket, raw: bytes) -> None:
        try:
            msg = json.loads(raw)
        except json.JSONDecodeError:
            self._send(conn, {"kind": "error", "text": "json invalido"})
            return

        cmd = msg.get("cmd", "")

        if cmd == "ping":
            self._send(conn, {"kind": "pong"})
            return

        if cmd == "reset":
            self.agent.reset()
            self._send(conn, {"kind": "done"})
            return

        if cmd == "undo":
            ok, message = self.journal.undo_last()
            self._send(conn, {"kind": "text", "text": message})
            self._send(conn, {"kind": "done"})
            return

        if cmd == "ask":
            text = (msg.get("text") or "").strip()
            if not text:
                self._send(conn, {"kind": "error", "text": "pergunta vazia"})
                return
            with self.lock:
                for event in self.agent.ask(text):
                    self._send_raw(conn, event.to_json())
            return

        if cmd == "confirm":
            with self.lock:
                for event in self.agent.confirm(bool(msg.get("approved"))):
                    self._send_raw(conn, event.to_json())
            return

        self._send(conn, {"kind": "error", "text": f"comando desconhecido: {cmd}"})

    @staticmethod
    def _send(conn: socket.socket, payload: dict) -> None:
        Server._send_raw(conn, json.dumps(payload, ensure_ascii=False))

    @staticmethod
    def _send_raw(conn: socket.socket, line: str) -> None:
        try:
            conn.sendall(line.encode() + b"\n")
        except BrokenPipeError:
            pass          # cliente fechou o overlay no meio da resposta


def main() -> None:
    Server().serve_forever()


if __name__ == "__main__":
    main()
