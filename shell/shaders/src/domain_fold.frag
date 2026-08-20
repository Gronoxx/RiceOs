// domain_fold — o espaco se dobra.  Tema: gojo
//
// A ideia e' Infinito: perto do cursor o espaco nunca chega, ele se comprime.
// Implementado como lente gravitacional — as coordenadas sao puxadas para o
// centro com forca inversamente proporcional a distancia, e o campo de ruido
// e' amostrado NAS COORDENADAS DOBRADAS, entao o padrao inteiro se curva.

void main() {
    vec2  uv     = qt_TexCoord0;
    float aspect = resolution.x / max(resolution.y, 1.0);
    vec2  p      = (uv - 0.5) * vec2(aspect, 1.0);

    float t    = time * speed;
    vec2  mp   = (mouse - 0.5) * vec2(aspect, 1.0);
    float bass = audioBass * audioReact;
    float energy = audio * audioReact;

    // ── a dobra ──────────────────────────────────────────────────────────
    vec2  toC = p - mp;
    float d   = length(toC);
    float pull = warp * 0.16 / (d * d + 0.035);
    vec2  folded = p - normalize(toC + 1e-5) * pull;

    // ── campo ────────────────────────────────────────────────────────────
    float f  = flowNoise(folded * 1.9 + vec2(t * 0.08, -t * 0.05), t * 0.6);
    float f2 = fbm(folded * 3.4 - vec2(t * 0.06, t * 0.04), 4);

    vec3 col = c0.rgb;
    col = mixLinear(col, c1.rgb, smoothstep(0.28, 0.78, f) * 0.7);
    col = mixLinear(col, c2.rgb, smoothstep(0.55, 0.95, f) * 0.45 * (1.0 + energy));
    col = mixLinear(col, c3.rgb, smoothstep(0.62, 0.98, f2) * 0.30);

    // ── aneis do infinito ────────────────────────────────────────────────
    // Nunca se fecham: o raio cresce e some, sugerindo distancia infinita.
    float rings = 0.0;
    for (int i = 0; i < 3; i++) {
        float fi = float(i);
        float phase = fract(t * 0.15 + fi * 0.333);
        float radius = phase * 1.1;
        float ring = smoothstep(0.012, 0.0, abs(d - radius));
        rings += ring * (1.0 - phase);   // desvanece ao se afastar
    }
    col += c2.rgb * rings * (0.28 + bass * 0.5);

    // ── halo frio no cursor ──────────────────────────────────────────────
    col += c4.rgb * exp(-d * 3.2) * (0.10 + bass * 0.25);

    col = composeArt(col, artTexture, uv, mouse, t, energy, c2.rgb, c3.rgb);

    col *= vignette(uv, 0.48);
    // Cenario, nao protagonista: puxa o campo de volta ao fundo.
    col = calm(col, c0.rgb, 0.58);

    col = dither(col, gl_FragCoord.xy);
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
