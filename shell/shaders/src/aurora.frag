// aurora — cortinas de luz fria em deriva lenta.  Tema: nocturne
//
// Tres camadas de "cortina" em profundidades diferentes, cada uma com sua
// propria velocidade. O mouse desloca o campo de leve — presenca, nao
// interatividade obvia. Os graves fazem o fundo respirar, sem piscar.

void main() {
    vec2  uv     = qt_TexCoord0;
    float aspect = resolution.x / max(resolution.y, 1.0);
    vec2  p      = (uv - 0.5) * vec2(aspect, 1.0);

    float t      = time * speed;
    vec2  m      = (mouse - 0.5) * warp * 0.35;
    float energy = 1.0 + audio * audioReact * 1.4;
    float bass   = audioBass * audioReact;

    vec3 col = c0.rgb;

    for (int i = 0; i < 3; i++) {
        float fi    = float(i);
        float depth = 1.0 - fi * 0.28;

        // A camada de tras se move menos: o parallax vem daqui, nao de
        // deslocar a imagem inteira.
        vec2 q = p * vec2(0.9, 1.6) + m * depth;
        q.x += t * (0.06 + fi * 0.02);
        q.y -= t * 0.03;

        float w = flowNoise(q * (1.1 + fi * 0.35), t * 0.7 + fi * 12.0);

        float band = smoothstep(0.62, 0.98, w * energy);
        band *= smoothstep(-0.85, 0.15, -p.y + w * 0.6);

        vec3 tint = (i == 0) ? c2.rgb : ((i == 1) ? c3.rgb : c4.rgb);
        col = mixLinear(col, tint, band * 0.42 * depth);
    }

    float glow = fbm(p * 1.4 + vec2(0.0, t * 0.05), 4);
    col = mixLinear(col, c1.rgb, glow * 0.25);
    col += c2.rgb * bass * 0.06;

    col *= vignette(uv, 0.35);
    // Cenario, nao protagonista: puxa o campo de volta ao fundo.
    col = calm(col, c0.rgb, 0.62);

    col = dither(col, gl_FragCoord.xy);

    fragColor = vec4(col, 1.0) * qt_Opacity;
}
