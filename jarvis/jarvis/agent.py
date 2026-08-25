"""
O agente: conversa com o Ollama e orquestra as ferramentas.

Fluxo de uma pergunta:

    pergunta -> modelo -> [propoe ferramenta] -> supervisor
                                                  |
                          ALLOW ---- executa -----+
                          CONFIRM -- pergunta ao usuario -> executa se aprovar
                          DENY ----- devolve o motivo ao modelo
                            |
                          resultado volta ao modelo -> resposta final

O modelo e' um 7B rodando local: ele nao e' confiavel o bastante para ter
autoridade, so' para propor. Toda a autoridade mora no supervisor.
"""

from __future__ import annotations

import json
from collections.abc import Iterator
from dataclasses import dataclass

from . import tools
from .supervisor import Journal, Supervisor, Verdict

MODEL = "qwen2.5:7b-instruct-q4_K_M"
FAST_MODEL = "qwen2.5:3b"

# num_ctx moderado de proposito: a GTX 1660 SUPER tem 6GB e o modelo ocupa
# ~4,7GB. Contexto grande empurraria camadas para a CPU e a resposta cairia
# de segundos para dezenas de segundos.
NUM_CTX = 4096

# TODAS as camadas na GPU.
#
# Medido em 24/08/2026, com a sessao grafica ocupando VRAM: deixado por conta
# propria, o Ollama coloca 26 das 29 camadas na GPU e deixa 1,1GB de VRAM
# SOBRANDO. As 3 camadas na CPU custam latencia em toda pergunta, e a memoria
# que ele guardou nao e' usada por ninguem. Forcando, o modelo carrega inteiro
# (4,6GB, 100% GPU) e ainda sobram ~580MB — e isso com o Plasma ligado ao mesmo
# tempo, que e' o pior caso.
#
# 999 e' o idioma do Ollama para "todas": ele corta no numero real de camadas,
# entao o valor continua certo se o modelo mudar de tamanho.
#
# LIMITE: isto so' vale porque o Jarvis usa modelos que CABEM (o 7B e o 3B).
# Se um dia MODEL apontar para algo como o phi4:14b (9GB), esta linha vira uma
# tentativa de enfiar 9GB numa placa de 6 — tire-a junto com a troca.
NUM_GPU = 999

SYSTEM_PROMPT = """\
Voce e' o Jarvis, assistente local do Gustavo, rodando na maquina dele.
Responda SEMPRE em portugues do Brasil, de forma curta e direta.

Voce tem ferramentas para buscar arquivos, ler conteudo, pesquisar na web e
ver o estado do sistema. Use-as quando a resposta depender de algo real da
maquina ou da internet — nunca invente caminho de arquivo, tamanho, resultado
de busca nem estado do sistema. Se nao sabe, diga que nao sabe.

Limites que voce NAO pode contornar, e nem deve tentar:
- voce nao apaga nada, em hipotese alguma
- voce nao executa comandos de shell arbitrarios, nem sudo, nem chmod
- voce nao le nem escreve fora da pasta pessoal do Gustavo
- mover, renomear e criar pasta exigem a confirmacao dele; e' normal e
  esperado, nao e' um erro

Se o pedido envolver algo que voce nao pode fazer, diga isso em uma frase e
ofereca o comando pronto para ele mesmo rodar.

Ao terminar uma acao, confirme o que aconteceu em uma linha. Nao repita a
pergunta, nao se desculpe, nao explique o obvio."""


TOOL_SCHEMAS = [
    {
        "type": "function",
        "function": {
            "name": "find_files",
            "description": "Procura arquivos e pastas por nome ou padrao dentro da pasta pessoal.",
            "parameters": {
                "type": "object",
                "properties": {
                    "query": {"type": "string", "description": "nome ou padrao, ex: '*.pdf' ou 'relatorio'"},
                    "directory": {"type": "string", "description": "onde procurar; padrao ~"},
                },
                "required": ["query"],
            },
        },
    },
    {
        "type": "function",
        "function": {
            "name": "list_dir",
            "description": "Lista o conteudo de uma pasta.",
            "parameters": {
                "type": "object",
                "properties": {"path": {"type": "string"}},
                "required": ["path"],
            },
        },
    },
    {
        "type": "function",
        "function": {
            "name": "read_file",
            "description": "Le o conteudo de um arquivo de texto.",
            "parameters": {
                "type": "object",
                "properties": {"path": {"type": "string"}},
                "required": ["path"],
            },
        },
    },
    {
        "type": "function",
        "function": {
            "name": "search_web",
            "description": "Pesquisa na internet. Use para informacao que voce nao tem.",
            "parameters": {
                "type": "object",
                "properties": {"query": {"type": "string"}},
                "required": ["query"],
            },
        },
    },
    {
        "type": "function",
        "function": {
            "name": "system_status",
            "description": "Estado da maquina: carga, memoria, GPU, disco, tempo ligado.",
            "parameters": {"type": "object", "properties": {}},
        },
    },
    {
        "type": "function",
        "function": {
            "name": "tese_pendencias",
            "description": (
                "Estado do projeto de tese do Gustavo: quantas decisoes estao "
                "abertas, ha quanto tempo o registro esta parado, prazos de "
                "candidatura que se aproximam e itens que ja venceram. Use "
                "sempre que ele perguntar sobre a tese, sobre prazos, sobre o "
                "que esta pendente ou sobre onde ele parou."
            ),
            "parameters": {"type": "object", "properties": {}},
        },
    },
    {
        "type": "function",
        "function": {
            "name": "current_theme",
            "description": "Qual tema visual esta ativo no ambiente.",
            "parameters": {"type": "object", "properties": {}},
        },
    },
    {
        "type": "function",
        "function": {
            "name": "media_control",
            "description": "Controla a musica: play, pause, toggle, next, previous, status.",
            "parameters": {
                "type": "object",
                "properties": {"action": {"type": "string"}},
                "required": ["action"],
            },
        },
    },
    {
        "type": "function",
        "function": {
            "name": "create_dir",
            "description": "Cria uma pasta. Exige confirmacao do usuario.",
            "parameters": {
                "type": "object",
                "properties": {"path": {"type": "string"}},
                "required": ["path"],
            },
        },
    },
    {
        "type": "function",
        "function": {
            "name": "move_files",
            "description": "Move arquivos para uma pasta. Exige confirmacao do usuario.",
            "parameters": {
                "type": "object",
                "properties": {
                    "sources": {"type": "array", "items": {"type": "string"}},
                    "destination": {"type": "string"},
                },
                "required": ["sources", "destination"],
            },
        },
    },
    {
        "type": "function",
        "function": {
            "name": "rename",
            "description": "Renomeia ou move um unico item. Exige confirmacao do usuario.",
            "parameters": {
                "type": "object",
                "properties": {
                    "source": {"type": "string"},
                    "destination": {"type": "string"},
                },
                "required": ["source", "destination"],
            },
        },
    },
]


@dataclass
class Event:
    """Um passo do raciocinio, entregue ao cliente conforme acontece."""
    kind: str            # thinking | tool | confirm | text | done | error
    text: str = ""
    tool: str = ""
    preview: str = ""
    args: dict | None = None

    def to_json(self) -> str:
        d = {"kind": self.kind}
        for key in ("text", "tool", "preview"):
            if getattr(self, key):
                d[key] = getattr(self, key)
        if self.args:
            d["args"] = self.args
        return json.dumps(d, ensure_ascii=False)


class Agent:
    def __init__(self, model: str = MODEL) -> None:
        self.model = model
        self.supervisor = Supervisor()
        self.journal = self.supervisor.journal
        self.history: list[dict] = [{"role": "system", "content": SYSTEM_PROMPT}]
        self.pending: tuple[str, dict] | None = None

    # ── conversa ─────────────────────────────────────────────────────────
    def ask(self, prompt: str, max_rounds: int = 4) -> Iterator[Event]:
        try:
            import ollama
        except ImportError:
            yield Event("error", text="pacote 'ollama' nao instalado no venv do Jarvis")
            return

        self.history.append({"role": "user", "content": prompt})

        for _ in range(max_rounds):
            try:
                reply = ollama.chat(
                    model=self.model,
                    messages=self.history,
                    tools=TOOL_SCHEMAS,
                    options={"num_ctx": NUM_CTX, "num_gpu": NUM_GPU, "temperature": 0.4},
                )
            except Exception as exc:
                yield Event("error", text=f"o modelo nao respondeu: {exc}")
                return

            message = reply.get("message", {})
            self.history.append(message)

            calls = message.get("tool_calls") or []
            if not calls:
                content = (message.get("content") or "").strip()
                yield Event("text", text=content or "(sem resposta)")
                yield Event("done")
                return

            for call in calls:
                fn = call.get("function", {})
                name = fn.get("name", "")
                args = fn.get("arguments") or {}
                if isinstance(args, str):
                    try:
                        args = json.loads(args)
                    except json.JSONDecodeError:
                        args = {}

                yield from self._handle_call(name, args)

                # Uma acao que espera confirmacao interrompe o turno: o
                # resultado so' existe depois que o usuario decidir.
                if self.pending is not None:
                    return

        yield Event("text", text="me perdi no meio do caminho — pode reformular?")
        yield Event("done")

    # ── uma chamada de ferramenta ────────────────────────────────────────
    def _handle_call(self, name: str, args: dict) -> Iterator[Event]:
        decision = self.supervisor.evaluate(name, args)

        if decision.verdict is Verdict.DENY:
            yield Event("tool", tool=name, text=f"recusado: {decision.reason}")
            self._feed(name, f"RECUSADO PELA POLITICA DE SEGURANCA: {decision.reason}")
            return

        if decision.verdict is Verdict.CONFIRM:
            self.pending = (name, args)
            yield Event("confirm", tool=name, preview=decision.preview, args=args)
            return

        yield Event("tool", tool=name, text=_describe(name, args))
        result = self._execute_reader(name, args)
        self._feed(name, result)

    # ── confirmacao ──────────────────────────────────────────────────────
    def confirm(self, approved: bool) -> Iterator[Event]:
        if self.pending is None:
            yield Event("error", text="nao ha nada aguardando confirmacao")
            return

        name, args = self.pending
        self.pending = None

        if not approved:
            yield Event("text", text="ok, cancelei.")
            self._feed(name, "O USUARIO RECUSOU a acao. Nao insista.")
            yield Event("done")
            return

        fn = tools.WRITERS.get(name)
        if fn is None:
            yield Event("error", text=f"ferramenta de escrita desconhecida: {name}")
            return

        try:
            message, moves = fn(**args)
            self.journal.record(name, args, moves, ok=True)
            yield Event("tool", tool=name, text=message)
            self._feed(name, message)
        except Exception as exc:
            self.journal.record(name, args, [], ok=False, error=str(exc))
            yield Event("error", text=f"falhou: {exc}")
            self._feed(name, f"ERRO: {exc}")
            return

        yield from self._finish()

    def _finish(self) -> Iterator[Event]:
        """Deixa o modelo comentar o resultado em uma linha."""
        try:
            import ollama
            reply = ollama.chat(
                model=self.model, messages=self.history,
                options={"num_ctx": NUM_CTX, "num_gpu": NUM_GPU, "temperature": 0.3},
            )
            self.history.append(reply["message"])
            yield Event("text", text=(reply["message"].get("content") or "").strip())
        except Exception:
            pass          # a acao ja aconteceu; o comentario e' opcional
        yield Event("done")

    # ── util ─────────────────────────────────────────────────────────────
    def _execute_reader(self, name: str, args: dict) -> str:
        fn = tools.READERS.get(name)
        if fn is None:
            return f"ferramenta desconhecida: {name}"
        try:
            return fn(**args)
        except TypeError as exc:
            return f"argumentos invalidos para {name}: {exc}"
        except Exception as exc:
            return f"erro em {name}: {exc}"

    def _feed(self, name: str, content: str) -> None:
        self.history.append({"role": "tool", "name": name, "content": content})

    def reset(self) -> None:
        self.history = [{"role": "system", "content": SYSTEM_PROMPT}]
        self.pending = None


def _describe(name: str, args: dict) -> str:
    if name == "find_files":
        return f"procurando '{args.get('query', '')}'…"
    if name == "read_file":
        return f"lendo {args.get('path', '')}…"
    if name == "list_dir":
        return f"listando {args.get('path', '')}…"
    if name == "search_web":
        return f"pesquisando '{args.get('query', '')}'…"
    if name == "system_status":
        return "consultando o sistema…"
    if name == "tese_pendencias":
        return "conferindo o estado da tese…"
    if name == "current_theme":
        return "conferindo o tema…"
    if name == "media_control":
        return f"midia: {args.get('action', '')}…"
    return f"{name}…"
