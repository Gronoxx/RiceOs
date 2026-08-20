// canopy — luz filtrada por copa de arvore.  Tema: nature-green
//
// Duas camadas de folhagem se movem em ritmos diferentes, como se houvesse
// vento. Onde as duas coincidem abre-se um vao e a luz passa. E' o mesmo
// truque dos filamentos do `flow`, mas invertido: ali a interseccao acende
// uma linha, aqui ela abre um buraco.

void main() {
    vec2  uv     = qt_TexCoord0;
    float aspect = resolution.x / max(resolution.y, 1.0);
    vec2  p      = (uv - 0.5) * vec2(aspect, 1.0);

    float t = time * speed;
    vec2  m = (mouse - 0.5) * warp * 0.4;

    // Duas senoides incomensuraveis: o vento nunca repete o mesmo ciclo.
    float wind = sin(t * 0.60) * 0.04 + sin(t * 0.23) * 0.03;

    vec2 q1 = p * 2.4 + vec2(wind,        t * 0.020) + m * 0.50;
    vec2 q2 = p * 4.1 - vec2(wind * 1.6,  t * 0.031) + m * 0.25;

    float l1 = fbm(q1, 4);
    float l2 = fbm(q2, 3);
    float gap = smoothstep(0.52, 0.95, l1) * smoothstep(0.45, 0.90, l2);

    vec3 col = c0.rgb;
    col = mixLinear(col, c1.rgb, l1 * 0.45);
    col = mixLinear(col, c2.rgb, gap * 0.55);
    col = mixLinear(col, c4.rgb, gap * gap * 0.40);

    // Feixes diagonais, como sol atravessando a poeira.
    float ray = fbm(vec2((p.x + p.y) * 3.0 + t * 0.05, (p.x - p.y) * 0.6), 3);
    col = mixLinear(col, c3.rgb, smoothstep(0.60, 0.95, ray) * 0.12);

    col += c2.rgb * audio * audioReact * 0.05;

    col *= vignette(uv, 0.38);
    // Cenario, nao protagonista: puxa o campo de volta ao fundo.
    col = calm(col, c0.rgb, 0.58);

    col = dither(col, gl_FragCoord.xy);

    fragColor = vec4(col, 1.0) * qt_Opacity;
}
