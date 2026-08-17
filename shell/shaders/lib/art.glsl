// Composicao da silhueta do personagem sobre o campo do shader.
//
// Concatenado depois de noise.glsl. Usado apenas pelos shaders de personagem;
// os de paleta ignoram (artAmount fica 0 e a funcao sai cedo).
//
// A arte nao e' "colada por cima": ela entra no mesmo campo que o resto,
// entao herda o movimento, a luz e a reacao ao audio.

// Parallax: a arte se desloca em sentido contrario ao mouse, mais devagar que
// o campo de fundo. E' o que cria a sensacao de profundidade sem 3D.
vec2 artUV(vec2 uv, vec2 mouseN, float depth) {
    vec2 offset = (mouseN - 0.5) * depth;
    // Preserva a proporcao da imagem dentro da tela (contain).
    return uv - offset;
}

// Dissolucao das bordas: onde o alpha da arte cai, o ruido come a silhueta em
// particulas. Sobe com o audio, entao a figura "desmancha" na batida.
float artDissolve(vec2 uv, float alpha, float t, float energy) {
    float grain = fbm(uv * 22.0 + vec2(t * 0.15, -t * 0.1), 3);
    float threshold = 0.06 + energy * 0.22;
    return smoothstep(threshold, threshold + 0.35, alpha * (0.75 + grain * 0.5));
}

// Rim light: um contorno luminoso que percorre a silhueta. O gradiente do
// alpha da a direcao da borda; `phase` faz a luz caminhar ao longo dela.
float artRim(sampler2D tex, vec2 uv, float alpha, float phase) {
    vec2 px = vec2(0.0022, 0.0022);
    float ax = texture(tex, uv + vec2(px.x, 0.0)).a - texture(tex, uv - vec2(px.x, 0.0)).a;
    float ay = texture(tex, uv + vec2(0.0, px.y)).a - texture(tex, uv - vec2(0.0, px.y)).a;
    float edge = clamp(length(vec2(ax, ay)) * 6.0, 0.0, 1.0);
    // varredura diagonal
    float sweep = 0.5 + 0.5 * sin((uv.x + uv.y) * 6.0 - phase * 2.0);
    return edge * (0.35 + 0.65 * sweep) * alpha;
}

// Compoe tudo. Devolve a cor final; se nao houver arte, devolve `base`.
vec3 composeArt(vec3 base, sampler2D tex, vec2 uv, vec2 mouseN,
                float t, float energy, vec3 rimColor, vec3 fillColor) {
    if (artAmount < 0.01) return base;

    vec2 auv = artUV(uv, mouseN, 0.035);
    if (auv.x < 0.0 || auv.x > 1.0 || auv.y < 0.0 || auv.y > 1.0) return base;

    // Aberracao cromatica nos graves: os canais se separam levemente.
    float ca = energy * 0.0035;
    float ar = texture(tex, auv + vec2(ca, 0.0)).a;
    float ag = texture(tex, auv).a;
    float ab = texture(tex, auv - vec2(ca, 0.0)).a;
    float alpha = (ar + ag + ab) / 3.0;

    float shape = artDissolve(auv, alpha, t, energy);
    float rim   = artRim(tex, auv, alpha, t);

    vec3 art = texture(tex, auv).rgb;
    // Tinge a arte com a paleta do tema para ela nao destoar do campo.
    art = mixLinear(art, fillColor, 0.35);

    vec3 col = mixLinear(base, art, shape * artAmount * 0.85);
    col += rimColor * rim * artAmount * (0.45 + energy * 0.4);
    return col;
}
