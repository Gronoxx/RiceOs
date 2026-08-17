"""
Voz do Jarvis: push-to-talk.

O microfone SO' grava enquanto voce segura a tecla. Nao ha escuta continua,
nao ha palavra de ativacao, e nada de audio sai da maquina — whisper e piper
rodam local.

Fluxo:
    Super+V (pressiona)  -> `jarvis-voice start`  grava em background
    Super+V (solta)      -> `jarvis-voice stop`   transcreve, pergunta, fala

O estado entre os dois comandos vive num arquivo de PID em $XDG_RUNTIME_DIR,
porque sao dois processos diferentes disparados pelo compositor.
"""

from __future__ import annotations

import os
import subprocess
import sys
import wave
from pathlib import Path

RUNTIME = Path(os.environ.get("XDG_RUNTIME_DIR", f"/run/user/{os.getuid()}"))
REC_PID = RUNTIME / "jarvis-rec.pid"
REC_WAV = RUNTIME / "jarvis-rec.wav"

MODELS = Path.home() / ".rice/jarvis/models"
WHISPER_SIZE = "small"          # base erra demais em portugues; small compensa
SAMPLE_RATE = 16000             # o que o whisper espera


# ── gravacao ─────────────────────────────────────────────────────────────

def start_recording() -> int:
    """Dispara a gravacao em background e sai. O parecord grava ate morrer."""
    if REC_PID.exists():
        stop_recording(discard=True)

    REC_WAV.unlink(missing_ok=True)
    proc = subprocess.Popen(
        ["parecord", "--rate", str(SAMPLE_RATE), "--channels", "1",
         "--file-format=wav", str(REC_WAV)],
        stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
    )
    REC_PID.write_text(str(proc.pid))
    _notify("Jarvis", "ouvindo…", timeout=30000, category="jarvis-listening")
    return 0


def stop_recording(discard: bool = False) -> int:
    if not REC_PID.exists():
        return 1

    try:
        pid = int(REC_PID.read_text().strip())
        os.kill(pid, 15)
    except (ValueError, ProcessLookupError, PermissionError):
        pass
    REC_PID.unlink(missing_ok=True)

    # Fecha a notificacao de "ouvindo".
    subprocess.run(["makoctl", "dismiss", "-g"], capture_output=True)

    return 0 if not discard else 0


# ── transcricao ──────────────────────────────────────────────────────────

_model = None


def transcribe(path: Path) -> str:
    global _model

    if not path.exists() or path.stat().st_size < 4000:
        return ""      # menos de ~0,1s de audio: foi toque acidental na tecla

    # Descarta gravacao silenciosa antes de gastar CPU com o whisper.
    try:
        with wave.open(str(path)) as wav:
            frames = wav.getnframes()
            if frames / wav.getframerate() < 0.35:
                return ""
    except wave.Error:
        return ""

    try:
        from faster_whisper import WhisperModel
    except ImportError:
        return "(faster-whisper nao instalado no venv do Jarvis)"

    if _model is None:
        MODELS.mkdir(parents=True, exist_ok=True)
        # int8 na CPU: a GPU esta ocupada com o LLM, e a transcricao de uma
        # frase curta leva menos de um segundo assim mesmo.
        _model = WhisperModel(
            WHISPER_SIZE, device="cpu", compute_type="int8",
            download_root=str(MODELS),
        )

    segments, _info = _model.transcribe(
        str(path), language="pt", beam_size=1, vad_filter=True,
    )
    return " ".join(s.text for s in segments).strip()


# ── fala ─────────────────────────────────────────────────────────────────

def speak(text: str) -> None:
    if not text.strip():
        return

    voice = _find_piper_voice()
    if voice:
        # O piper vem do venv do Jarvis, nao do PATH do sistema.
        piper_bin = Path(sys.executable).parent / "piper"
        try:
            piper = subprocess.Popen(
                [str(piper_bin), "--model", str(voice), "--output_raw"],
                stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                stderr=subprocess.DEVNULL,
            )
            player = subprocess.Popen(
                ["pacat", "--rate=22050", "--channels=1", "--format=s16le"],
                stdin=piper.stdout, stderr=subprocess.DEVNULL,
            )
            piper.stdin.write(text.encode())
            piper.stdin.close()
            player.wait(timeout=90)
            return
        except (FileNotFoundError, subprocess.TimeoutExpired, BrokenPipeError):
            pass

    # espeak-ng como reserva: robotico, mas melhor que silencio
    subprocess.run(["espeak-ng", "-v", "pt-br", "-s", "165", text],
                   capture_output=True, timeout=90)


def _find_piper_voice() -> Path | None:
    for candidate in sorted(MODELS.glob("*.onnx")):
        if "pt" in candidate.name.lower():
            return candidate
    return None


# ── util ─────────────────────────────────────────────────────────────────

def _notify(title: str, body: str, timeout: int = 4000, category: str = "jarvis") -> None:
    subprocess.run(
        ["notify-send", "-a", "jarvis", "-c", category, "-t", str(timeout), title, body],
        capture_output=True,
    )


def main() -> int:
    if len(sys.argv) < 2:
        print("uso: jarvis-voice start|stop", file=sys.stderr)
        return 1

    action = sys.argv[1]

    if action == "start":
        return start_recording()

    if action != "stop":
        print(f"acao desconhecida: {action}", file=sys.stderr)
        return 1

    stop_recording()

    text = transcribe(REC_WAV)
    REC_WAV.unlink(missing_ok=True)

    if not text:
        _notify("Jarvis", "nao entendi — segure a tecla enquanto fala")
        return 0

    _notify("Jarvis", text, timeout=6000)

    # Pergunta pelo mesmo caminho da digitada — inclusive a confirmacao de
    # escrita, que continua exigindo aprovacao. Voz nao e' atalho para pular
    # a politica de seguranca.
    answer = _ask_and_collect(text)

    if answer:
        _notify("Jarvis", answer, timeout=9000)
        speak(answer)
    return 0


def _ask_and_collect(question: str) -> str:
    """Faz a pergunta e devolve so' o texto da resposta, para ser falado."""
    import json
    import socket as sock_mod

    path = RUNTIME / "jarvis.sock"
    if not path.exists():
        return "o servico do Jarvis nao esta no ar."

    chunks: list[str] = []
    try:
        with sock_mod.socket(sock_mod.AF_UNIX, sock_mod.SOCK_STREAM) as sock:
            sock.settimeout(180)
            sock.connect(str(path))
            sock.sendall(json.dumps({"cmd": "ask", "text": question},
                                    ensure_ascii=False).encode() + b"\n")

            buffer = b""
            while True:
                data = sock.recv(8192)
                if not data:
                    break
                buffer += data
                while b"\n" in buffer:
                    line, buffer = buffer.split(b"\n", 1)
                    if not line.strip():
                        continue
                    try:
                        event = json.loads(line)
                    except json.JSONDecodeError:
                        continue
                    kind = event.get("kind")
                    if kind == "text":
                        chunks.append(event.get("text", ""))
                    elif kind == "error":
                        return event.get("text", "algo deu errado")
                    elif kind == "confirm":
                        # Acao de escrita pedida por voz: avisa e devolve a
                        # decisao ao overlay ou ao terminal, sem executar.
                        return ("preciso da sua confirmacao para "
                                + event.get("preview", "isso")
                                + ". aprove no overlay ou com jarvis --sim.")
                    elif kind == "done":
                        return " ".join(c for c in chunks if c).strip()
    except (OSError, sock_mod.timeout):
        return "nao consegui falar com o servico."

    return " ".join(c for c in chunks if c).strip()


if __name__ == "__main__":
    raise SystemExit(main())
