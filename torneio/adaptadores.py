"""Transporte ate cada jurado.

O orquestrador nao sabe como a resposta chegou: ele chama
`enviar(jurado, prompt)` e recebe texto ou uma `Falha`. E' isso que permite
trocar de jurado editando `jurados.toml` em vez de mexer em codigo.

Falha de API chega como codigo HTTP, nao como texto na tela — o que deixa o
disjuntor distinguir cota esgotada (nao adianta insistir) de erro transitorio.
"""

from __future__ import annotations

import json
import os
import subprocess
import threading
import time
import tomllib
import urllib.error
import urllib.request
from collections.abc import MutableMapping
from dataclasses import dataclass, field
from pathlib import Path

BASE = Path(__file__).parent
SEGREDOS = Path.home() / ".config" / "rice" / "secrets.env"


def _carregar_segredos() -> None:
    """Le as chaves de `~/.config/rice/secrets.env` para o ambiente.

    Existe para que a chave nunca precise morar no `.bashrc` — foi assim que o
    GITHUB_TOKEN acabou versionado. O arquivo tem permissao 600 e fica fora do
    repositorio; variavel ja' definida no ambiente tem precedencia, entao da'
    para sobrescrever pontualmente sem editar nada.
    """
    if not SEGREDOS.exists():
        return
    for linha in SEGREDOS.read_text().splitlines():
        linha = linha.strip()
        if not linha or linha.startswith("#") or "=" not in linha:
            continue
        chave, _, valor = linha.partition("=")
        chave, valor = chave.strip(), valor.strip().strip('"').strip("'")
        if valor and not os.environ.get(chave):
            os.environ[chave] = valor


_carregar_segredos()
JURADOS = BASE / "jurados.toml"
# ── ONDE FICA O VAULT ────────────────────────────────────────────────────────
# Vem do ambiente, com `~/vault` como padrao.
#
# Antes esta linha trazia um caminho fixo de uma maquina especifica. Caminho
# pessoal dentro do codigo e' defeito por dois motivos: quebra para qualquer
# outra pessoa que rode isto, e publica a arvore de diretorios de quem escreveu.
VAULT = Path(os.environ.get("TORNEIO_VAULT", Path.home() / "vault"))

class _PorThread(MutableMapping):
    """Dicionario cujo conteudo e' privado de cada thread.

    Existia como dicionario global simples enquanto a rodada consultava um
    jurado por vez. Com os jurados de navegador a rodada passou a ser paralela
    — voce cola nas tres abas de uma vez, nao uma depois da outra — e dois
    transportes escrevendo no mesmo dicionario embaralhavam a telemetria: o
    consumo do Claude aparecia no registro do Gemini.

    Continua sendo um canal lateral, e nao um parametro de `enviar()`, pelo
    motivo de sempre: alargar a assinatura para carregar telemetria e caminho de
    arquivo contaminaria todo chamador, inclusive os que nao usam nenhum dos
    dois. A API de dicionario e' preservada, entao nenhum ponto de uso mudou.
    """

    def __init__(self):
        self._local = threading.local()

    @property
    def _d(self) -> dict:
        if not hasattr(self._local, "d"):
            self._local.d = {}
        return self._local.d

    def __getitem__(self, k): return self._d[k]
    def __setitem__(self, k, v): self._d[k] = v
    def __delitem__(self, k): del self._d[k]
    def __iter__(self): return iter(self._d)
    def __len__(self): return len(self._d)
    def __repr__(self): return repr(self._d)


ULTIMO_USO = _PorThread()

TIMEOUT = 600  # 10 min: raciocinio estendido em briefing longo demora mesmo.

# Quanto tempo o transporte manual espera voce colar e trazer a resposta.
# Quatro horas: e' um jurado humano no circuito, nao uma chamada HTTP.
TIMEOUT_MANUAL = 4 * 3600
INTERVALO_MANUAL = 1.0

# Resposta curta demais quase sempre e' evento espurio do vigia de clipboard —
# um "Copiar" clicado no botao errado, um trecho selecionado sem querer. Em vez
# de aceitar e poluir a rodada, o transporte continua esperando.
MIN_CARACTERES_MANUAL = 40

# Contexto da chamada em curso, preenchido pelo orquestrador antes de `enviar`.
#
# E' um global pelo mesmo motivo do ULTIMO_USO: `enviar(jurado, prompt)` e' a
# interface que permite trocar de jurado sem tocar em codigo, e alargar a
# assinatura so' para o transporte manual saber onde gravar contaminaria todos
# os outros. Quem nao precisa, ignora.
CONTEXTO = _PorThread()

# Tudo que possa alterar estado, dentro ou fora da maquina. A lista e' explicita
# em vez de "tudo menos X" porque um nome novo do harness deve chegar bloqueado
# por omissao, nao liberado.
BLOQUEADAS = " ".join([
    "Write", "Edit", "NotebookEdit",              # escrita em disco
    "Bash", "BashOutput", "KillShell",            # execucao
    "Task", "Workflow", "Skill", "SlashCommand",  # delegam a agentes com outra politica
    "ToolSearch",                                 # carregaria as diferidas
    "WebFetch", "WebSearch", "Artifact",          # saida para a rede
    "CronCreate", "CronDelete", "CronList",       # persistencia de tarefas
    "RemoteTrigger", "SendMessage", "PushNotification", "ScheduleWakeup",
    "DesignSync", "EnterWorktree", "ExitWorktree",
    "Monitor", "TaskOutput", "TaskStop", "ReportFindings", "ListAgents",
])


class Falha(Exception):
    """Envio nao produziu resposta utilizavel."""

    def __init__(self, mensagem: str, definitiva: bool = False):
        super().__init__(mensagem)
        # `definitiva` distingue "nao adianta tentar de novo" (cota, chave
        # invalida, modelo inexistente) de "pode ser transitorio" (rede, 5xx).
        # O disjuntor aborta na hora quando e' definitiva.
        self.definitiva = definitiva


@dataclass
class Jurado:
    nome: str
    transporte: str
    modelo: str
    titular: bool = True
    acesso_repo: bool = False
    ferramentas: str = ""
    base_url: str = ""
    chave_env: str = ""
    alternativa: str = ""
    # Bloqueios ALEM da lista padrao, para papeis que precisam de menos que um
    # jurado. O auditor usa isto para rodar sem Read/Grep/Glob: ele so' pode
    # valer alguma coisa se enxergar exatamente o que o juri vai enxergar, e
    # nada mais. Com acesso ao disco ele "descobriria" a instituicao lendo o
    # vault, e o veredito nao mediria nada.
    bloquear_extra: str = ""
    # URL do chat, para os jurados de navegador. O widget abre o que estiver
    # aqui; o codigo nunca conhece endereco de servico.
    url: str = ""
    extra: dict = field(default_factory=dict)


def carregar_jurados() -> dict[str, Jurado]:
    with JURADOS.open("rb") as fh:
        dados = tomllib.load(fh)
    return {j["nome"]: Jurado(**j) for j in dados.get("jurado", [])}


# ── transportes ──────────────────────────────────────────────────────────────

def _claude_cli(j: Jurado, prompt, sessao: str | None) -> tuple[str, str | None]:
    # O `claude -p` recebe um texto so'. Quando ha' sessao viva, a propria
    # resposta anterior JA' esta' no historico do processo — entao mandamos
    # apenas a mensagem nova. Sem sessao, achatamos a conversa em texto para
    # nao perder o que ele disse antes.
    if isinstance(prompt, list):
        if sessao:
            prompt = prompt[-1]["content"]
        else:
            partes = []
            for m in prompt:
                papel = "Você respondeu antes:" if m["role"] == "assistant" else ""
                partes.append((papel + "\n" + m["content"]).strip())
            prompt = "\n\n---\n\n".join(partes)

    cmd = ["claude", "-p", prompt, "--model", j.modelo, "--output-format", "json"]

    # A trava de ferramentas nao e' zelo: este processo roda sozinho de
    # madrugada dentro de um repositorio com 172 commits de trabalho. Le tudo,
    # escreve nada — condicao 4 do ADR-021.
    #
    # Foram precisas TRES camadas, e a descoberta de cada uma veio de testar:
    #
    # 1. `--allowed-tools` sozinho NAO basta. Com so' ele, o Write continua
    #    carregado e a tentativa de escrita chega a acontecer — o que a barra
    #    foi o sistema de permissoes por a sessao ser nao-interativa. Depender
    #    disso e' depender de um detalhe do harness, nao de uma trava.
    #
    # 2. `--disallowed-tools` tira Write/Edit/Bash da sessao de fato. Mas com
    #    apenas as duas primeiras camadas, uma consulta de teste listou **26
    #    ferramentas MCP do GitHub carregadas**, incluindo
    #    `create_or_update_file`, `create_pull_request` e `create_repository`.
    #    Um jurado de madrugada poderia escrever no repositorio remoto da tese.
    #
    # 3. `--strict-mcp-config` com config vazia fecha isso. So' entao a sessao
    #    respondeu "Glob, Grep, Read — sao so' essas tres".
    #
    # ToolSearch tambem esta na lista de bloqueio de proposito: sem ele, nao ha'
    # como carregar nenhuma ferramenta diferida.
    if j.ferramentas:
        cmd += ["--allowed-tools", j.ferramentas]
    bloqueadas = BLOQUEADAS
    if j.bloquear_extra:
        bloqueadas += " " + j.bloquear_extra
    cmd += ["--disallowed-tools", bloqueadas,
            "--mcp-config", '{"mcpServers":{}}', "--strict-mcp-config"]

    # Reusar a sessao entre rounds evita recarregar o repositorio a cada
    # chamada. Medido: uma pergunta trivial custou 18.816 tokens de cache
    # creation so' para montar o contexto. Cinco rounds sem reuso pagam isso
    # cinco vezes.
    if sessao:
        cmd += ["--resume", sessao]

    cwd = VAULT if j.acesso_repo else Path.home()
    try:
        r = subprocess.run(cmd, capture_output=True, text=True,
                           timeout=TIMEOUT, cwd=str(cwd))
    except subprocess.TimeoutExpired:
        raise Falha(f"{j.nome}: estourou {TIMEOUT}s sem responder")
    except FileNotFoundError:
        raise Falha("comando `claude` nao encontrado no PATH", definitiva=True)

    if r.returncode != 0:
        raise Falha(f"{j.nome}: claude saiu com codigo {r.returncode}: "
                    f"{r.stderr.strip()[:300]}")
    try:
        d = json.loads(r.stdout)
    except json.JSONDecodeError:
        raise Falha(f"{j.nome}: saida nao era JSON: {r.stdout.strip()[:300]}")

    if d.get("is_error"):
        raise Falha(f"{j.nome}: {str(d.get('result'))[:300]}")

    texto = d.get("result") or ""
    if not texto.strip():
        raise Falha(f"{j.nome}: resposta vazia")
    uso = d.get("usage") or {}
    ULTIMO_USO.clear()
    ULTIMO_USO.update({
        "prompt_tokens": uso.get("input_tokens"),
        "completion_tokens": uso.get("output_tokens"),
        "cache_read": uso.get("cache_read_input_tokens"),
        "cache_creation": uso.get("cache_creation_input_tokens"),
        # O Claude ja' entrega o custo calculado. Com assinatura isso e' cota,
        # nao dinheiro — mas serve de referencia comparavel.
        "custo_usd": d.get("total_cost_usd"),
    })
    return texto, d.get("session_id")


def _http_json(url: str, corpo: dict, cabecalhos: dict, nome: str) -> dict:
    dados = json.dumps(corpo).encode()
    req = urllib.request.Request(url, data=dados, headers=cabecalhos, method="POST")
    try:
        with urllib.request.urlopen(req, timeout=TIMEOUT) as resp:
            return json.loads(resp.read().decode())
    except urllib.error.HTTPError as e:
        detalhe = e.read().decode(errors="replace")[:300]
        # 401/403 = credencial; 402/429 = cota. Insistir em qualquer um deles
        # so' gasta tentativa — e, no caso de cota, chama atencao a' toa.
        definitiva = e.code in (401, 402, 403, 404, 429)
        raise Falha(f"{nome}: HTTP {e.code} — {detalhe}", definitiva=definitiva)
    except urllib.error.URLError as e:
        raise Falha(f"{nome}: rede indisponivel ({e.reason})")
    except json.JSONDecodeError:
        raise Falha(f"{nome}: resposta nao era JSON")


def _openai(j: Jurado, prompt: str) -> str:
    chave = os.environ.get(j.chave_env, "")
    if not chave:
        raise Falha(f"{j.nome}: variavel {j.chave_env} nao definida",
                    definitiva=True)

    # Endpoint por workspace, quando o provedor usa esse modelo.
    #
    # O DashScope tem duas formas de endereco: o generico
    # `dashscope-intl.aliyuncs.com` e um por conta,
    # `{WorkspaceId}.ap-southeast-1.maas.aliyuncs.com`. O generico AUTENTICA
    # (chega a listar 162 modelos) mas responde `AccessDenied.Unpurchased` em
    # todos eles — o que faz parecer conta sem credito quando o problema e' so'
    # estar falando com o endereco errado.
    #
    # O ID nao e' segredo, mas e' dado de conta: fica no mesmo secrets.env das
    # chaves, fora do repositorio.
    base = j.base_url
    if "{workspace}" in base:
        ws = os.environ.get("DASHSCOPE_WORKSPACE_ID", "").strip()
        if not ws:
            raise Falha(
                f"{j.nome}: falta DASHSCOPE_WORKSPACE_ID em "
                f"~/.config/rice/secrets.env — o endereco do QwenCloud inclui "
                f"o workspace, e sem ele o servidor nega todos os modelos",
                definitiva=True)
        base = base.replace("{workspace}", ws)

    # `prompt` pode ser texto simples ou ja' uma lista de mensagens. A segunda
    # forma existe para reproduzir a conversa do chat web: o jurado ve' a
    # PROPRIA resposta no papel de assistant e as dos outros como mensagem
    # nova, em vez de receber a propria de volta como texto anonimo.
    #
    # Efeito colateral que interessa: o prefixo da conversa fica estavel entre
    # as rodadas, e provedor que cobra cache cobra menos por prefixo repetido.
    mensagens = (prompt if isinstance(prompt, list)
                 else [{"role": "user", "content": prompt}])
    corpo = {"model": j.modelo, "messages": mensagens}
    corpo.update(j.extra)

    d = _http_json(base.rstrip("/") + "/chat/completions", corpo,
                   {"Content-Type": "application/json",
                    "Authorization": f"Bearer {chave}"}, j.nome)

    try:
        texto = d["choices"][0]["message"]["content"]
    except (KeyError, IndexError):
        raise Falha(f"{j.nome}: formato inesperado — {json.dumps(d)[:300]}")
    if not (texto or "").strip():
        raise Falha(f"{j.nome}: resposta vazia")
    # Guarda o consumo para o log. Quem paga por token quer saber quanto uma
    # deliberacao custou, e descobrir isso pela fatura no fim do mes e' tarde.
    ULTIMO_USO.clear()
    ULTIMO_USO.update(d.get("usage") or {})
    return texto


def _gemini(j: Jurado, prompt: str) -> str:
    chave = os.environ.get(j.chave_env, "")
    if not chave:
        raise Falha(f"{j.nome}: variavel {j.chave_env} nao definida",
                    definitiva=True)

    url = ("https://generativelanguage.googleapis.com/v1beta/models/"
           f"{j.modelo}:generateContent")
    if isinstance(prompt, list):
        # O Gemini chama o papel do modelo de "model", nao "assistant".
        contents = [{"role": "model" if m["role"] == "assistant" else "user",
                     "parts": [{"text": m["content"]}]} for m in prompt]
    else:
        contents = [{"parts": [{"text": prompt}]}]
    corpo: dict = {"contents": contents}
    if "thinking_level" in j.extra:
        corpo["generationConfig"] = {
            "thinkingConfig": {"thinkingLevel": j.extra["thinking_level"]}
        }

    d = _http_json(url, corpo,
                   {"Content-Type": "application/json",
                    "x-goog-api-key": chave}, j.nome)

    try:
        uso = d.get("usageMetadata") or {}
        ULTIMO_USO.clear()
        ULTIMO_USO.update({
            "prompt_tokens": uso.get("promptTokenCount"),
            "completion_tokens": uso.get("candidatesTokenCount"),
            "total_tokens": uso.get("totalTokenCount"),
            # Tokens de raciocinio contam como saida na cobranca do Gemini, e
            # com thinking_level alto eles dominam o total — separar deixa
            # visivel de onde vem o gasto.
            "thinking_tokens": uso.get("thoughtsTokenCount"),
        })
        partes = d["candidates"][0]["content"]["parts"]
        texto = "".join(p.get("text", "") for p in partes)
    except (KeyError, IndexError):
        # Resposta bloqueada por filtro de seguranca chega com esta forma, e
        # confundi-la com erro de rede faria o disjuntor insistir a' toa.
        motivo = d.get("promptFeedback", {}).get("blockReason")
        if motivo:
            raise Falha(f"{j.nome}: bloqueado ({motivo})", definitiva=True)
        raise Falha(f"{j.nome}: formato inesperado — {json.dumps(d)[:300]}")
    if not texto.strip():
        raise Falha(f"{j.nome}: resposta vazia")
    return texto


def _manual(j: Jurado, prompt, sessao: str | None) -> tuple[str, str | None]:
    """Jurado humano no circuito: voce cola no chat e traz a resposta.

    O adaptador nao toca no navegador. Ele faz tres coisas e espera:

      1. grava o texto exato a colar em `pendente/<rodada>-<jurado>.md`;
      2. anuncia em `aguardando.json` quem esta' pendente e onde a resposta
         deve cair — e' o que o widget le' para desenhar o botao e o que o
         vigia de clipboard le' para saber em que arquivo escrever;
      3. observa `entrada/<rodada>-<jurado>.md` ate' aparecer.

    Nada aqui simula clique, tecla ou requisicao. Quem interage com o servico
    e' voce, sempre — e e' por isso que este caminho nao esbarra nos termos de
    uso que a automacao de web UI esbarrava.

    **Prompt encurtado a partir do round 2.** Com a aba ja' aberta, o modelo tem
    o briefing e a propria resposta anterior no historico DELE. Reenviar tudo
    seria colar de novo o que ja' esta' na tela. Entao, com `sessao` marcada, so'
    a mensagem nova e' escrita — que e' exatamente o que se faz a mao.
    """
    pasta = Path(CONTEXTO.get("pasta", ""))
    if not pasta.exists():
        raise Falha(f"{j.nome}: transporte manual sem pasta de trabalho",
                    definitiva=True)
    rotulo = CONTEXTO.get("rodada") or "r"

    if isinstance(prompt, list):
        prompt = (prompt[-1]["content"] if sessao
                  else "\n\n---\n\n".join(
                      m["content"] for m in prompt if m["role"] != "assistant"))

    pend = pasta / "pendente"; pend.mkdir(parents=True, exist_ok=True)
    ent = pasta / "entrada";  ent.mkdir(parents=True, exist_ok=True)
    arq_prompt = pend / f"{rotulo}-{j.nome}.md"
    arq_resp = ent / f"{rotulo}-{j.nome}.md"
    # Sobra de uma execucao anterior seria lida como resposta de agora.
    if arq_resp.exists():
        arq_resp.unlink()
    arq_prompt.write_text(prompt)

    # Um arquivo POR JURADO, e nao um `aguardando.json` unico: na rodada
    # paralela ha' tres transportes esperando ao mesmo tempo, e um arquivo so'
    # significaria o ultimo a escrever apagando o pedido dos outros.
    avisos = pasta / "aguardando"; avisos.mkdir(parents=True, exist_ok=True)
    aviso = avisos / f"{j.nome}.json"
    aviso.write_text(json.dumps({
        "jurado": j.nome, "url": j.url, "rodada": rotulo,
        "prompt": str(arq_prompt), "resposta": str(arq_resp),
        "aba_aberta": bool(sessao), "desde": time.time(),
        "caracteres_prompt": len(prompt),
    }, indent=2, ensure_ascii=False))

    cancelar = pasta / "cancelar"
    limite = time.time() + TIMEOUT_MANUAL
    try:
        while time.time() < limite:
            if cancelar.exists():
                # NAO apaga o sinal: com varios jurados esperando em paralelo,
                # o primeiro a ve-lo consumiria o cancelamento e os outros
                # ficariam presos ate' o tempo limite. Quem criou e' quem limpa.
                raise Falha(f"{j.nome}: cancelado", definitiva=True)
            if arq_resp.exists():
                texto = arq_resp.read_text().strip()
                if len(texto) >= MIN_CARACTERES_MANUAL:
                    ULTIMO_USO.clear()
                    ULTIMO_USO.update({"transporte": "manual",
                                       "caracteres_prompt": len(prompt),
                                       "caracteres_resposta": len(texto)})
                    # "aba" marca que existe historico do outro lado: a partir
                    # daqui, so' a mensagem nova precisa ser colada.
                    return texto, "aba"
                # Curta demais: provavelmente clipboard espurio. Descarta e
                # segue esperando, em vez de sujar a rodada.
                arq_resp.unlink(missing_ok=True)
            time.sleep(INTERVALO_MANUAL)
    finally:
        aviso.unlink(missing_ok=True)

    raise Falha(f"{j.nome}: {TIMEOUT_MANUAL // 3600}h sem resposta colada")


# ── interface unica ──────────────────────────────────────────────────────────

SOBRECARGA = ("503", "429", "high demand", "UNAVAILABLE", "RESOURCE_EXHAUSTED")


def _despachar(j: Jurado, prompt: str,
               sessao: str | None) -> tuple[str, str | None]:
    if j.transporte == "claude-cli":
        return _claude_cli(j, prompt, sessao)
    if j.transporte == "openai":
        return _openai(j, prompt), None
    if j.transporte == "gemini":
        return _gemini(j, prompt), None
    if j.transporte == "manual":
        return _manual(j, prompt, sessao)
    raise Falha(f"{j.nome}: transporte desconhecido {j.transporte!r}",
                definitiva=True)


def enviar(j: Jurado, prompt: str,
           sessao: str | None = None) -> tuple[str, str | None]:
    """Devolve (resposta, nova_sessao). `nova_sessao` so' existe no Claude."""
    try:
        return _despachar(j, prompt, sessao)
    except Falha as f:
        # Sobrecarga do provedor nao e' problema nosso nem tem conserto do
        # nosso lado — e' fila. Se o jurado declarou um modelo alternativo,
        # vale mais entregar com ele do que perder a rodada inteira. Trocar de
        # modelo aqui NAO e' silencioso: o log do torneio registra a queda.
        if not j.alternativa or not any(s in str(f) for s in SOBRECARGA):
            raise
        reserva = Jurado(**{**j.__dict__, "modelo": j.alternativa,
                            "alternativa": ""})
        texto, nova = _despachar(reserva, prompt, sessao)
        return texto, nova
