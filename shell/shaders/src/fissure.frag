// fissure — fissuras que rasgam e cicatrizam.  Tema: sukuna
//
// As rachaduras nao sao desenhadas: sao as CRISTAS de um ruido, isoladas com
// 1 - |ruido - 0.5|. Isso da' linhas ramificadas naturais, sem repeticao.
// A largura pulsa com os graves — na batida a tela racha, depois fecha.

void main() {
    vec2  uv     = qt_TexCoord0;
    float aspect = resolution.x / max(resolution.y, 1.0);
    vec2  p      = (uv - 0.5) * vec2(aspect, 1.0);

    float t      = time * speed;
    vec2  m      = (mouse - 0.5) * warp * 0.25;
    float bass   = audioBass * audioReact;
    float energy = audio * audioReact;

    vec3 col = c0.rgb;

    // Brasa de fundo, subindo devagar.
    float heat = fbm(vec2(p.x * 1.6, p.y * 1.2 - t * 0.12), 4);
    col = mixLinear(col, c1.rgb, heat * 0.35);

    // ── fissuras em tres escalas ─────────────────────────────────────────
    float crack = 0.0;
    for (int i = 0; i < 3; i++) {
        float fi = float(i);
        float scale = 2.0 + fi * 2.6;
        vec2  q = p * scale + m * (1.0 - fi * 0.3) + vec2(fi * 17.3, fi * 9.1);

        float n = fbm(q + vec2(t * 0.02, 0.0), 4);
        // cristas: onde o ruido cruza 0.5
        float ridge = 1.0 - abs(n - 0.5) * 2.0;

        // A largura respira com os graves — a rachadura abre e cicatriza.
        float width = 0.955 - bass * 0.055 - fi * 0.006;
        crack += smoothstep(width, 1.0, ridge) / (1.0 + fi * 0.6);
    }
    crack = clamp(crack, 0.0, 1.0);

    // Nucleo claro dentro da fissura, borda mais escura: da' profundidade.
    col = mixLinear(col, c2.rgb, crack * 0.85);
    col += c3.rgb * pow(crack, 3.0) * (0.5 + energy * 0.9);

    // ── marcas que acendem no ritmo ──────────────────────────────────────
    float marks = 0.0;
    for (int i = 0; i < 4; i++) {
        float fi = float(i);
        vec2 c = vec2(-0.30 + fi * 0.20, 0.18 - fi * 0.03);
        float bar = smoothstep(0.030, 0.0, abs(p.x - c.x) )
                  * smoothstep(0.16, 0.02, abs(p.y - c.y));
        marks += bar;
    }
    col += c2.rgb * marks * bass * 0.55;

    col = composeArt(col, artTexture, uv, mouse, t, energy, c2.rgb, c3.rgb);

    col *= vignette(uv, 0.55);
    col = dither(col, gl_FragCoord.xy);
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
