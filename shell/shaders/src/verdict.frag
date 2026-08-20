// verdict — tribunal.  Tema: higuruma
//
// O mais quieto dos cinco de personagem, e o unico com simetria: uma balanca
// que oscila e assenta no centro. Luz de teto vinda de cima, poeira suspensa
// no facho e documentos a deriva. Sepia e preto, sem neon.

void main() {
    vec2  uv     = qt_TexCoord0;
    float aspect = resolution.x / max(resolution.y, 1.0);
    vec2  p      = (uv - 0.5) * vec2(aspect, 1.0);

    float t      = time * speed;
    vec2  m      = (mouse - 0.5) * warp * 0.2;
    float energy = audio * audioReact;

    vec3 col = c0.rgb;

    // ── facho de luz de cima ─────────────────────────────────────────────
    // Cone que abre para baixo, com poeira suspensa dentro.
    float coneW = 0.16 + (0.5 - uv.y) * 0.55;
    float cone = smoothstep(coneW, coneW * 0.25, abs(p.x - m.x * 0.5));
    cone *= smoothstep(-0.55, 0.5, 0.55 - p.y);

    float dust = fbm(vec2(p.x * 9.0, p.y * 5.0 - t * 0.10), 4);
    col = mixLinear(col, c1.rgb, cone * (0.30 + dust * 0.35));
    col += c4.rgb * cone * dust * 0.10;

    // ── balanca ──────────────────────────────────────────────────────────
    // Oscila e assenta: amplitude decai com o tempo e volta a crescer quando
    // o audio bate. E' o unico elemento que "julga" o que esta tocando.
    float settle = exp(-mod(t, 14.0) * 0.35);
    float tilt = sin(t * 0.9) * (0.05 + settle * 0.16 + energy * 0.06);

    vec2 bp = p - vec2(0.0, 0.06);
    // braco
    vec2 rot = vec2(bp.x * cos(tilt) - bp.y * sin(tilt),
                    bp.x * sin(tilt) + bp.y * cos(tilt));
    float beam = smoothstep(0.006, 0.0, abs(rot.y)) * smoothstep(0.34, 0.31, abs(rot.x));
    // pratos
    float panL = smoothstep(0.020, 0.0, length(rot - vec2(-0.30, -0.055)) - 0.045);
    float panR = smoothstep(0.020, 0.0, length(rot - vec2( 0.30, -0.055)) - 0.045);
    // haste
    float post = smoothstep(0.005, 0.0, abs(bp.x)) * smoothstep(0.30, 0.0, abs(bp.y + 0.15));

    float scale = clamp(beam + panL + panR + post, 0.0, 1.0);
    col = mixLinear(col, c2.rgb, scale * 0.55);
    col += c2.rgb * scale * (0.12 + energy * 0.25);

    // ── documentos a deriva ──────────────────────────────────────────────
    float papers = 0.0;
    for (int i = 0; i < 6; i++) {
        float fi = float(i);
        float seed = fi * 23.7;
        vec2 c = vec2((hash11(seed) - 0.5) * aspect * 1.7,
                      fract(hash11(seed + 1.0) - t * (0.03 + hash11(seed + 2.0) * 0.04)) * 1.5 - 0.75);
        float ang = t * 0.15 + seed;
        vec2 q = p - c;
        q = vec2(q.x * cos(ang) - q.y * sin(ang), q.x * sin(ang) + q.y * cos(ang));
        papers += smoothstep(0.004, 0.0, sdBox(q, vec2(0.022, 0.030)));
    }
    col = mixLinear(col, c3.rgb, papers * 0.30);

    col = composeArt(col, artTexture, uv, mouse, t, energy, c2.rgb, c3.rgb);

    col *= vignette(uv, 0.60);
    // Cenario, nao protagonista: puxa o campo de volta ao fundo.
    col = calm(col, c0.rgb, 0.55);

    col = dither(col, gl_FragCoord.xy);
    fragColor = vec4(col, 1.0) * qt_Opacity;
}
