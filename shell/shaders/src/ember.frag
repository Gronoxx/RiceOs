// ember — calor subindo e fagulhas.  Tema: ember
//
// O calor nasce do rodape e sobe. As fagulhas sao uma grade hasheada: cada
// celula sorteia se tem brasa e quando ela apaga, entao nunca ha um padrao
// repetido visivel. Os graves alimentam o fogo.

void main() {
    vec2  uv     = qt_TexCoord0;
    float aspect = resolution.x / max(resolution.y, 1.0);
    vec2  p      = (uv - 0.5) * vec2(aspect, 1.0);

    float t      = time * speed;
    vec2  m      = (mouse - 0.5) * warp * 0.3;
    float bass   = audioBass * audioReact;
    float energy = 1.0 + audio * audioReact;

    vec3 col = c0.rgb;

    float heat = fbm(vec2(p.x * 2.0 + m.x, p.y * 1.4 - t * 0.35), 4);
    float rise = smoothstep(0.55, -0.50, p.y);

    col = mixLinear(col, c1.rgb, heat * rise * 0.55);
    col = mixLinear(col, c2.rgb, smoothstep(0.55, 0.95, heat) * rise * 0.50 * energy);

    // Fagulhas em tres alturas, cada uma com velocidade propria.
    float sparks = 0.0;
    for (int i = 0; i < 3; i++) {
        float fi = float(i);
        vec2  g  = vec2(p.x * (7.0 + fi * 3.0),
                        p.y * (5.0 + fi * 2.0) - t * (0.9 + fi * 0.35));
        vec2  id = floor(g);
        vec2  f  = fract(g) - 0.5;
        vec2  o  = (hash22(id + fi * 31.7) - 0.5) * 0.7;
        float life = hash21(id + fi * 11.3);

        // step(0.82, life): so' ~18% das celulas acendem — brasa e' esparsa.
        float s = smoothstep(0.16, 0.0, length(f - o)) * step(0.82, life);
        sparks += s * (0.6 + 0.4 * sin(t * 3.0 + life * TAU));
    }

    col += c2.rgb * sparks * (0.5 + bass * 0.8);
    col += c3.rgb * sparks * 0.2;

    col *= vignette(uv, 0.45);
    // Cenario, nao protagonista: puxa o campo de volta ao fundo.
    col = calm(col, c0.rgb, 0.5);

    col = dither(col, gl_FragCoord.xy);

    fragColor = vec4(col, 1.0) * qt_Opacity;
}
