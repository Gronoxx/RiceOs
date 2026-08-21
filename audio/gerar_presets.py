#!/usr/bin/env python3
"""Gera os presets do EasyEffects a partir da tabela de bandas.

O JSON do EasyEffects e' verboso e repetitivo — dez bandas com sete campos cada,
duplicadas por canal. Escrever isso a mao convida a erro de digito num numero
que ninguem confere depois. Aqui a fonte da verdade e' a tabela no topo, em
unidades que se le' (Hz, dB, Q), e o JSON e' derivado.

Rodar depois de mexer: python3 ~/.rice/audio/gerar_presets.py && rice-eq install
"""

import json
from pathlib import Path

SAIDA = Path.home() / ".rice/audio/presets/output"
ENTRADA = Path.home() / ".rice/audio/presets/input"


def banda(freq, ganho, q, tipo="Bell", modo="RLC (BT)", slope="x1"):
    return {"type": tipo, "mode": modo, "slope": slope,
            "frequency": float(freq), "gain": float(ganho), "quality": float(q),
            "solo": False, "mute": False, "width": 4.0}


def equalizador(bandas, entrada=0.0, saida=0.0):
    """Bandas nao usadas viram 'Off' — o EasyEffects espera as dez sempre
    presentes, e uma banda ausente e' erro de carregamento, nao default."""
    eq = {"bypass": False, "input-gain": entrada, "output-gain": saida,
          "mode": "IIR", "num-bands": 10, "split-channels": False,
          "balance": 0.0, "pitch-left": 0.0, "pitch-right": 0.0}
    cheias = list(bandas) + [banda(1000, 0, 1, tipo="Off")] * (10 - len(bandas))
    # Os dois canais recebem os mesmos valores: com `split-channels: false` o
    # EasyEffects usa o esquerdo, mas preencher ambos evita que ligar o split
    # depois produza um canal mudo.
    for lado in ("left", "right"):
        eq[lado] = {f"band{i}": b for i, b in enumerate(cheias)}
    return eq


def limitador(teto=-0.5):
    return {"bypass": False, "input-gain": 0.0, "output-gain": 0.0,
            "mode": "Herm Thin", "oversampling": "None", "threshold": float(teto),
            "sidechain-preamp": 0.0, "lookahead": 5.0, "attack": 5.0,
            "release": 5.0, "stereo-link": 100.0, "alr": True,
            "alr-attack": 5.0, "alr-release": 50.0, "alr-knee": 0.0,
            "gain-boost": True, "dithering": "None", "external-sidechain": False}


def compressor(razao, limiar, ataque, alivio, makeup):
    return {"bypass": False, "input-gain": 0.0, "output-gain": 0.0,
            "mode": "Downward", "attack": float(ataque), "release": float(alivio),
            "release-threshold": -100.0, "threshold": float(limiar),
            "ratio": float(razao), "knee": -6.0, "makeup": float(makeup),
            "boost-threshold": -72.0, "boost-amount": 6.0, "stereo-split": False,
            "wet": 0.0, "dry": -100.0, "sidechain": {
                "type": "Feed-forward", "mode": "RMS", "source": "Middle",
                "stereo-split-source": "Left/Right", "preamp": 0.0,
                "reactivity": 10.0, "lookahead": 0.0, "preset": "Downward",
                "level": 0.0}}


def escrever(pasta, nome, plugins, ordem):
    pasta.mkdir(parents=True, exist_ok=True)
    chave = "output" if pasta == SAIDA else "input"
    doc = {chave: {"blocklist": [], "plugins_order": ordem, **plugins}}
    alvo = pasta / f"{nome}.json"
    alvo.write_text(json.dumps(doc, indent=4) + "\n")
    print(f"  {chave}/{nome}.json  ({len(ordem)} plugin(s))")


# ── WH-1000XM5 no cabo, com o fone LIGADO ────────────────────────────────────
# Espelha a assinatura conhecida: derruba o degrau de grave abaixo de 100 Hz,
# devolve o vale de 4-6 kHz e reabre a regiao de 6-10 kHz que a Sony suaviza.
#
# ATENCAO: assume o fone LIGADO. No cabo com ele desligado o DSP interno nao
# age, a resposta e' outra (mais baixa, mais fina, medios a' frente) e este
# preset soa errado. Nesse caso, duplicar e recalibrar por ouvido.
#
# Os numeros vem da assinatura publicada do modelo, NAO de medicao desta
# unidade nem deste caminho de sinal. Sao ponto de partida — o A/B com
# `rice-eq bypass` e' o que converge.
XM5 = [
    banda(   40, -3.0, 0.7, tipo="Lo-shelf"),
    banda(   70, -3.0, 0.9),
    banda(  140, -2.0, 1.0),
    banda(  300, -1.5, 1.2),
    banda(  900, +0.5, 1.0),
    banda( 2000, +1.0, 1.2),
    banda( 4000, +2.5, 1.5),
    banda( 6300, +3.0, 1.6),
    banda( 9000, +2.0, 2.0),
    banda(12000, +2.5, 0.7, tipo="Hi-shelf"),
]

# output-gain -4 dB NAO e' opcional: o sink e' S16_LE, o headroom acaba no
# conversor, e +3 dB em 6,3 kHz sobre material ja' normalizado clipa audivel.
# O limitador em -0,5 dBFS e' a rede embaixo disso.
escrever(SAIDA, "xm5-cabo",
         {"equalizer#0": equalizador(XM5, saida=-4.0),
          "limiter#0": limitador(-0.5)},
         ["equalizer#0", "limiter#0"])

# Sem efeito nenhum. Existe para HDMI e SPDIF terem para onde apontar no mapa —
# sem ele, trocar para o monitor deixaria o EQ do fone ligado.
escrever(SAIDA, "referencia", {}, [])

# Reuniao: corta ruido de sala, levanta a regiao da fala, nivela quem fala baixo
# demais e quem grita.
VOZ = [
    banda(   90,  0.0, 0.7, tipo="Hi-pass"),
    banda(  250, -3.0, 1.0),
    banda( 2500, +3.0, 1.2),
    banda( 4000, +2.0, 1.4),
    banda( 9000, -3.0, 0.7, tipo="Hi-shelf"),
]
escrever(SAIDA, "voz",
         {"equalizer#0": equalizador(VOZ),
          "compressor#0": compressor(3.0, -20.0, 15.0, 200.0, 4.0)},
         ["equalizer#0", "compressor#0"])

# Madrugada: grave e' o que atravessa parede, entao ele desce; o compressor
# levanta o dialogo baixo sem deixar a explosao acordar ninguem.
NOITE = [banda(80, -6.0, 0.7, tipo="Lo-shelf")]
escrever(SAIDA, "noite",
         {"equalizer#0": equalizador(NOITE),
          "compressor#0": compressor(4.0, -28.0, 20.0, 300.0, 8.0),
          "limiter#0": limitador(-1.0)},
         ["equalizer#0", "compressor#0", "limiter#0"])

# ── entrada ──────────────────────────────────────────────────────────────────
# `rnnoise` ja' vem instalado como dependencia do EasyEffects.
#
# Efeito colateral util: com o EE processando a entrada, a fonte padrao vira
# `easyeffects_source`, e o Jarvis grava do padrao sem especificar dispositivo
# (voice.py:42) — entao ele passa a receber o microfone tratado de graca.
MIC = [
    banda(  80, 0.0, 0.7, tipo="Hi-pass"),
    banda(3000, +3.0, 1.2),
]
escrever(ENTRADA, "microfone-limpo",
         {"rnnoise#0": {"bypass": False, "input-gain": 0.0, "output-gain": 0.0,
                        "model-path": "", "wet": 0.0, "release": 20.0,
                        "vad-thres": 50.0, "enable-vad": False},
          "equalizer#0": equalizador(MIC),
          "compressor#0": compressor(3.0, -18.0, 10.0, 150.0, 3.0),
          "limiter#0": limitador(-1.0)},
         ["rnnoise#0", "equalizer#0", "compressor#0", "limiter#0"])
