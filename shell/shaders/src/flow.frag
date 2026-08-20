// flow — fluido de neon com filamentos.  Tema: neon-void
//
// Mais dramatico que o aurora: o campo se CURVA em direcao ao cursor, e os
// filamentos finos (onde duas camadas de ruido se cruzam) acendem no ritmo
// dos graves. E' o shader que mais pede a GPU dos cinco de paleta.

void main() {
    vec2  uv     = qt_TexCoord0;
    float aspect = resolution.x / max(resolution.y, 1.0);
    vec2  p      = (uv - 0.5) * vec2(aspect, 1.0);

    float t = time * speed;
    vec2  mp = (mouse - 0.5) * vec2(aspect, 1.0);

    // Atracao pelo cursor: perto dele o campo se dobra, longe nao muda nada.
    vec2  toMouse = p - mp;
    float d       = length(toMouse);
    p += normalize(toMouse + 1e-5) * warp * 0.12 / (1.0 + d * 6.0);

    float energy = 1.0 + audio * audioReact * 2.0;
    float bass   = audioBass * audioReact;

    float f  = flowNoise(p * 2.2 + vec2(t * 0.15, -t * 0.09), t);
    float f2 = flowNoise(p * 3.6 - vec2(t * 0.11,  t * 0.07), t * 1.3);

    vec3 col = c0.rgb;
    col = mixLinear(col, c1.rgb, smoothstep(0.30, 0.75, f));
    col = mixLinear(col, c2.rgb, smoothstep(0.55, 0.92, f)  * 0.55 * energy);
    col = mixLinear(col, c3.rgb, smoothstep(0.62, 0.96, f2) * 0.40 * energy);

    // Filamentos: a linha fina onde as duas camadas de ruido se encontram.
    float thread = smoothstep(0.035, 0.0, abs(f - f2));
    col += c4.rgb * thread * (0.35 + bass * 0.5);

    // Halo em volta do cursor, pulsando com os graves.
    col += c2.rgb * exp(-d * 2.4) * bass * 0.30;

    col *= vignette(uv, 0.50);
    // Cenario, nao protagonista: puxa o campo de volta ao fundo.
    col = calm(col, c0.rgb, 0.52);

    col = dither(col, gl_FragCoord.xy);

    fragColor = vec4(col, 1.0) * qt_Opacity;
}
