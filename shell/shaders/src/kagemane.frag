// kagemane — sombras que se estendem.  Tema: shikamaru
//
// Kagemane e' captura por sombra, e sombra em ninjutsu se move em ANGULOS
// RETOS. Entao o campo aqui e' quantizado numa grade: as sombras avancam das
// bordas em degraus, param, e recuam. Nada de curvas — e' o unico dos cinco
// shaders sem nenhuma forma organica.

void main() {
    vec2  uv     = qt_TexCoord0;
    float aspect = resolution.x / max(resolution.y, 1.0);
    vec2  p      = (uv - 0.5) * vec2(aspect, 1.0);

    float t      = time * speed;
    vec2  m      = (mouse - 0.5) * warp * 0.3;
    float energy = audio * audioReact;

    vec3 col = c0.rgb;

    // Fumaca lenta ao fundo — a unica coisa organica, e bem apagada.
    float smoke = fbm(vec2(p.x * 1.1 + t * 0.03, p.y * 1.8 - t * 0.05), 4);
    col = mixLinear(col, c1.rgb, smoke * 0.28);

    // ── sombras em degraus ───────────────────────────────────────────────
    // Quantizar as coordenadas transforma o gradiente continuo em degraus.
    float steps = 26.0;
    vec2 g = floor((p + m) * steps) / steps;

    float shadow = 0.0;
    for (int i = 0; i < 3; i++) {
        float fi = float(i);
        // Cada camada avanca de uma borda diferente, em ritmo proprio.
        float reach = 0.5 + 0.5 * sin(t * (0.25 + fi * 0.1) + fi * 2.1);
        float dir = mod(fi, 2.0) < 1.0 ? (g.x + 0.5 * aspect) : (0.5 - g.y);
        float lane = hash21(vec2(mod(fi, 2.0) < 1.0 ? g.y : g.x, fi));

        // A sombra so' avanca em algumas faixas, nunca no bloco inteiro.
        // `active` e' palavra reservada em GLSL — daí `engaged`.
        float engaged = step(0.42, lane);
        shadow += engaged * smoothstep(reach + 0.10, reach - 0.02, dir) / 3.0;
    }

    col = mixLinear(col, c2.rgb, shadow * 0.55);

    // Fio de luz na ponta da sombra: e' onde o jutsu esta "tocando".
    float tip = smoothstep(0.35, 0.5, shadow) - smoothstep(0.5, 0.62, shadow);
    col += c3.rgb * tip * (0.35 + energy * 0.4);

    // Linhas de conexao horizontais, muito sutis.
    float wire = smoothstep(0.004, 0.0, abs(fract(p.y * 14.0 + t * 0.05) - 0.5) - 0.49);
    col += c4.rgb * wire * 0.05;

    col = composeArt(col, artTexture, uv, mouse, t, energy, c3.rgb, c2.rgb);

    col *= vignette(uv, 0.42);
    // Cenario, nao protagonista: puxa o campo de volta ao fundo.
    col = calm(col, c0.rgb, 0.6);

    col = dither(col, gl_FragCoord.xy);
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
