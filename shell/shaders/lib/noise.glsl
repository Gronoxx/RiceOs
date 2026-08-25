// Ruido e utilidades compartilhadas. Concatenado apos header.glsl.

const float PI  = 3.14159265359;
const float TAU = 6.28318530718;

float hash11(float p) {
    p = fract(p * 0.1031);
    p *= p + 33.33;
    return fract(p * (p + p));
}

float hash21(vec2 p) {
    p = fract(p * vec2(123.34, 456.21));
    p += dot(p, p + 45.32);
    return fract(p.x * p.y);
}

vec2 hash22(vec2 p) {
    vec3 a = fract(vec3(p.xyx) * vec3(0.1031, 0.1030, 0.0973));
    a += dot(a, a.yzx + 33.33);
    return fract((a.xx + a.yz) * a.zy);
}

// Ruido de valor com interpolacao suave (quintic — sem as bandas do cubico).
float vnoise(vec2 p) {
    vec2 i = floor(p);
    vec2 f = fract(p);
    vec2 u = f * f * f * (f * (f * 6.0 - 15.0) + 10.0);
    return mix(mix(hash21(i + vec2(0.0, 0.0)), hash21(i + vec2(1.0, 0.0)), u.x),
               mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), u.x), u.y);
}

float fbm(vec2 p, int octaves) {
    float value = 0.0;
    float amp   = 0.5;
    // rotacao entre oitavas quebra o alinhamento em grade do ruido de valor
    const mat2 rot = mat2(0.8, 0.6, -0.6, 0.8);
    for (int i = 0; i < octaves; i++) {
        value += amp * vnoise(p);
        p = rot * p * 2.03;
        amp *= 0.5;
    }
    return value;
}

float fbm(vec2 p) { return fbm(p, 5); }

// Ruido com deriva: usado para dar a sensacao de "vivo" sem loop perceptivel.
float flowNoise(vec2 p, float t) {
    vec2 q = vec2(fbm(p + vec2(0.0, 0.0)), fbm(p + vec2(5.2, 1.3)));
    vec2 r = vec2(fbm(p + 4.0 * q + vec2(1.7, 9.2) + 0.15 * t),
                  fbm(p + 4.0 * q + vec2(8.3, 2.8) + 0.126 * t));
    return fbm(p + 4.0 * r);
}

// Distancia com signo para uma caixa — base dos emblemas geometricos.
float sdBox(vec2 p, vec2 b) {
    vec2 d = abs(p) - b;
    return length(max(d, 0.0)) + min(max(d.x, d.y), 0.0);
}

float sdCircle(vec2 p, float r) { return length(p) - r; }

// Distancia de um ponto ate' um SEGMENTO. Base de tudo que e' tracado: arco
// eletrico, filete de sombra, rachadura ramificada. Vivia dentro do
// godspeed.frag; subiu para ca' quando o kagemane passou a precisar dela.
float sdSegment(vec2 p, vec2 a, vec2 b) {
    vec2 pa = p - a, ba = b - a;
    float h = clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0);
    return length(pa - ba * h);
}

// Conversao sRGB <-> linear. Interpolar cor em espaco linear evita o cinza
// lamacento que aparece ao misturar hex diretamente.
vec3 toLinear(vec3 c) {
    return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

vec3 toSRGB(vec3 c) {
    return mix(c * 12.92, 1.055 * pow(c, vec3(1.0 / 2.4)) - 0.055, step(0.0031308, c));
}

vec3 mixLinear(vec3 a, vec3 b, float t) {
    return toSRGB(mix(toLinear(a), toLinear(b), t));
}

// Vinheta suave: puxa o olho para o centro sem escurecer demais as bordas.
float vignette(vec2 uv, float amount) {
    vec2 d = uv - 0.5;
    return 1.0 - amount * dot(d, d) * 2.0;
}

// Dithering ordenado — mata o banding que aparece em gradientes escuros,
// que e' exatamente o caso de todos os temas deste ambiente.
vec3 dither(vec3 color, vec2 fragCoord) {
    float n = hash21(fragCoord) - 0.5;
    return color + n / 255.0;
}


// Domar o campo: puxa o resultado de volta em direcao ao fundo do tema.
//
// Um wallpaper e' cenario, nao protagonista. Sem isto os shaders mais
// energicos (fissure, flow, godspeed) brigam com as janelas por atencao — o
// oposto de "limpo". `amount` 0 = so' o fundo; 1 = efeito cheio.
vec3 calm(vec3 field, vec3 ground, float amount) {
    return mixLinear(ground, field, amount);
}

// Empurra a saturacao de uma cor sem mexer no matiz nem estourar o brilho.
//
// Serve para o caso em que a PALETA do tema e' de proposito discreta (a barra,
// o terminal e os apps GTK vivem dela) mas o wallpaper precisa de mais corpo.
// Assim o fundo ganha vibracao sem obrigar a interface inteira a mudar de cor.
//
// NAO chamar de `saturate`: o build.sh compila tambem para HLSL (--hlsl 50),
// onde `saturate` e' funcao interna da linguagem e o nome colidiria.
vec3 vibrance(vec3 c, float amount) {
    float l = dot(c, vec3(0.2126, 0.7152, 0.0722));
    return clamp(mix(vec3(l), c, amount), 0.0, 1.0);
}
