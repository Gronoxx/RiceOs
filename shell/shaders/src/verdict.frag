// verdict — a sala do tribunal.  Tema: higuruma
//
// A versao anterior desenhava a balanca literalmente: um traco, dois circulos
// e uma haste, mais seis retangulos girando que deviam ser documentos. Nessa
// escala nada disso lia como balanca ou papel — lia como geometria solta, e os
// "documentos" viravam quadrados marrons flutuando (c3 = accent2 = #8B7355).
//
// Aqui o julgamento deixa de ser um OBJETO e passa a ser o MOVIMENTO da cena:
// o facho de luz de teto com poeira suspensa, e um horizonte que pende para um
// lado, hesita, e assenta. Sepia, quieto, sem forma nitida para competir com as
// janelas.

void main() {
    vec2  uv     = qt_TexCoord0;
    float aspect = resolution.x / max(resolution.y, 1.0);
    vec2  p      = (uv - 0.5) * vec2(aspect, 1.0);

    float t      = time * speed;
    vec2  m      = (mouse - 0.5) * warp * 0.2;
    float energy = audio * audioReact;

    vec3 col = c0.rgb;

    // ── o pender ─────────────────────────────────────────────────────────
    // Amplitude que decai ao longo de 14 s e recomeca: a cena inteira pende,
    // hesita e assenta. O audio reabre o movimento — e' o unico ponto em que o
    // que esta tocando "pesa" na decisao.
    float assenta = exp(-mod(t, 14.0) * 0.35);
    float pender  = sin(t * 0.55) * (0.035 + assenta * 0.10 + energy * 0.05);

    // ── facho de teto ────────────────────────────────────────────────────
    // Cone que abre para baixo e pende junto. As bordas do cone sao suaves nos
    // DOIS eixos: o corte reto que existia embaixo era o "retangulo fosco".
    float alturaN = 1.0 - uv.y;                     // 0 no teto, 1 no chao
    float larguraCone = 0.055 + alturaN * 0.40;
    float eixo = p.x - m.x * 0.5 - pender * (0.15 + alturaN * 0.85);

    float cone = smoothstep(larguraCone, larguraCone * 0.10, abs(eixo));
    // Desvanece na origem (o teto) e no fim (o chao), sem aresta.
    cone *= smoothstep(0.00, 0.28, alturaN) * smoothstep(1.10, 0.45, alturaN);

    // Poeira suspensa DENTRO do facho: sobe devagar e cintila de leve. Fora do
    // facho ela nao existe — poeira so' aparece onde ha luz para revela-la.
    float poeira = fbm(vec2(p.x * 8.0 + m.x, p.y * 4.5 - t * 0.14), 4);
    float brilho = fbm(vec2(p.x * 26.0, p.y * 26.0 - t * 0.35), 3);
    poeira = poeira * 0.75 + smoothstep(0.72, 0.98, brilho) * 0.45;

    col = mixLinear(col, c1.rgb, cone * (0.55 + poeira * 0.45));
    col += c4.rgb * cone * poeira * 0.30;
    // O ouro so' no nucleo do facho, nunca espalhado.
    col += c2.rgb * pow(cone, 2.2) * (0.22 + energy * 0.18);

    // ── horizonte ────────────────────────────────────────────────────────
    // Uma fronteira larga e de baixo contraste, inclinada pelo mesmo `pender`.
    // E' o que da' a ideia de balanca sem desenhar nenhuma: a sala inteira e'
    // que se inclina.
    float linha = p.y - 0.24 + p.x * pender * 0.55;
    float chao  = smoothstep(0.16, -0.10, linha);
    col = mixLinear(col, c3.rgb, chao * 0.14);
    // Fio de luz na fronteira — a unica aresta nitida da cena, e ela e' fina.
    col += c4.rgb * smoothstep(0.020, 0.0, abs(linha)) * (0.10 + assenta * 0.10);

    // Textura de madeira velha no chao, muito lavada.
    float veio = fbm(vec2(p.x * 3.0, p.y * 22.0), 3);
    col = mixLinear(col, c3.rgb, chao * veio * 0.10);

    // ── ar da sala ───────────────────────────────────────────────────────
    // Bruma fria fora do facho: impede que o resto da tela seja preto chapado.
    float ar = fbm(vec2(p.x * 1.2 + t * 0.015, p.y * 1.6 - t * 0.01), 4);
    col = mixLinear(col, c1.rgb, ar * 0.09 * (1.0 - cone * 0.8));

    col = composeArt(col, artTexture, uv, mouse, t, energy, c2.rgb, c3.rgb);

    col *= vignette(uv, 0.62);
    col = calm(col, c0.rgb, 0.80);

    col = dither(col, gl_FragCoord.xy);
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
