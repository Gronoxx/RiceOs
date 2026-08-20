// godspeed — arcos eletricos.  Tema: killua
//
// O raio e' construido como uma linha reta entre dois pontos, deslocada por
// ruido em varias frequencias. Isso e' o que da' o ziguezague irregular sem
// precisar simular fisica. Cada arco tem sua propria "vida" e reacende.

// Distancia de um ponto a um segmento — base do arco.
float sdSegment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a, ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
    return length(pa - ba * h);
}

void main() {
    vec2  uv     = qt_TexCoord0;
    float aspect = resolution.x / max(resolution.y, 1.0);
    vec2  p      = (uv - 0.5) * vec2(aspect, 1.0);

    float t      = time * speed;
    vec2  mp     = (mouse - 0.5) * vec2(aspect, 1.0);
    float energy = audio * audioReact;
    float bass   = audioBass * audioReact;

    vec3 col = c0.rgb;

    // Bruma eletrica de fundo.
    float haze = fbm(p * 2.6 + vec2(t * 0.05, -t * 0.03), 4);
    col = mixLinear(col, c1.rgb, haze * 0.30);

    // ── arcos ────────────────────────────────────────────────────────────
    float bolt = 0.0;
    for (int i = 0; i < 5; i++) {
        float fi = float(i);
        float seed = fi * 37.13;

        // Vida do arco: acende rapido, apaga devagar, reinicia em tempos
        // diferentes por arco.
        float cycle = fract(t * (0.5 + hash11(seed) * 0.6) + hash11(seed + 3.0));
        float life = smoothstep(0.0, 0.06, cycle) * smoothstep(0.55, 0.10, cycle);
        if (life < 0.01) continue;

        vec2 a = (hash22(vec2(seed, 1.0)) - 0.5) * vec2(aspect * 1.8, 1.6);
        vec2 b = (hash22(vec2(seed, 2.0)) - 0.5) * vec2(aspect * 1.8, 1.6);

        // Deslocamento por ruido em duas frequencias = ziguezague.
        vec2 q = p;
        q += vec2(vnoise(p * 7.0 + seed + t * 2.0) - 0.5,
                  vnoise(p * 7.0 - seed - t * 2.0) - 0.5) * 0.10;
        q += vec2(vnoise(p * 19.0 + seed) - 0.5,
                  vnoise(p * 19.0 - seed) - 0.5) * 0.035;

        float d = sdSegment(q, a, b);
        float core = smoothstep(0.012, 0.0, d);
        float glow = smoothstep(0.10, 0.0, d) * 0.30;
        bolt += (core + glow) * life;
    }

    col += c2.rgb * bolt * (0.75 + energy * 1.1);
    col += c3.rgb * bolt * 0.35;

    // ── rastro no cursor ─────────────────────────────────────────────────
    float dm = length(p - mp);
    col += c2.rgb * exp(-dm * 6.0) * (0.14 + bass * 0.4);

    col = composeArt(col, artTexture, uv, mouse, t, energy, c2.rgb, c3.rgb);

    col *= vignette(uv, 0.50);
    // Cenario, nao protagonista: puxa o campo de volta ao fundo.
    col = calm(col, c0.rgb, 0.45);

    col = dither(col, gl_FragCoord.xy);
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
