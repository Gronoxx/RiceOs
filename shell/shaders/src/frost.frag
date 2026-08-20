// frost — vidro fosco em placas.  Tema: glass-mono
//
// O mais quieto dos cinco, de proposito: no tema monocromatico a hierarquia
// vem da tipografia, entao o fundo precisa se comportar. Placas grandes de
// "gelo" derivam quase imperceptivelmente; o unico acento e' a luz fina que
// se acumula nas bordas entre elas.

void main() {
    vec2  uv     = qt_TexCoord0;
    float aspect = resolution.x / max(resolution.y, 1.0);
    vec2  p      = (uv - 0.5) * vec2(aspect, 1.0);

    float t = time * speed;
    vec2  m = (mouse - 0.5) * warp;

    vec2 q = p * 1.6 + m * 0.25 + vec2(t * 0.020, t * 0.013);

    float plates = fbm(q, 4);
    float fine   = fbm(q * 5.5 + plates * 1.2, 3);

    // Borda das placas: diferenca finita do proprio ruido. Amostrar de novo
    // custa menos que dFdx aqui e da' um traco mais controlavel.
    float e = abs(fbm(q + vec2(0.02, 0.0), 4) - fbm(q - vec2(0.02, 0.0), 4)) * 22.0;
    float edge = smoothstep(0.25, 0.90, e);

    vec3 col = c0.rgb;
    col = mixLinear(col, c1.rgb, smoothstep(0.35, 0.85, plates) * 0.75);
    col = mixLinear(col, c2.rgb, edge * 0.14);
    col = mixLinear(col, c3.rgb, fine * 0.06);

    // Bruma horizontal, ainda mais lenta que as placas.
    float haze = fbm(vec2(p.x * 0.6 + t * 0.04, p.y * 2.2), 3);
    col = mixLinear(col, c4.rgb, haze * 0.05);

    // Resposta ao audio deliberadamente minima — aqui ela e' respiracao,
    // nao batida.
    col += vec3(1.0) * audio * audioReact * 0.02;

    col *= vignette(uv, 0.42);
    // Cenario, nao protagonista: puxa o campo de volta ao fundo.
    col = calm(col, c0.rgb, 0.7);

    col = dither(col, gl_FragCoord.xy);

    fragColor = vec4(col, 1.0) * qt_Opacity;
}
