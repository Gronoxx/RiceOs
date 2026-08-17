#version 440

// Cabecalho compartilhado por todos os shaders de wallpaper.
// Concatenado pelo build.sh — nao e' um shader valido sozinho.
//
// A ordem dos campos do UBO importa: ela precisa casar exatamente com a ordem
// das propriedades declaradas no ShaderEffect em QML. std140 alinha vec3 a 16
// bytes, entao usamos vec4 para as cores e evitamos padding-surpresa.

layout(location = 0) in  vec2 qt_TexCoord0;
layout(location = 0) out vec4 fragColor;

layout(std140, binding = 0) uniform buf {
    mat4  qt_Matrix;
    float qt_Opacity;

    float time;          // segundos desde o inicio
    float speed;         // [shader].speed do tema
    float warp;          // [shader].warp do tema
    float audioReact;    // [shader].audio_react do tema

    float audio;         // pico de audio agora, 0..1
    float audioBass;     // energia de graves, 0..1
    float themeMix;      // 0..1 durante a transicao entre temas

    vec2  resolution;    // pixels
    vec2  mouse;         // 0..1, canto inferior-esquerdo = (0,0)

    vec4  c0;            // bg
    vec4  c1;            // surface
    vec4  c2;            // accent
    vec4  c3;            // accent2
    vec4  c4;            // accent3

    // 0 quando o tema nao tem PNG de silhueta; 1 quando a imagem carregou.
    // Os shaders de personagem multiplicam a composicao da arte por isto,
    // entao o tema roda igual antes e depois de voce colocar o arquivo.
    float artAmount;
};

// A textura da arte do personagem. Quando o tema nao tem PNG, o QML entrega
// uma imagem 1x1 transparente e o `artAmount` vem zerado — o shader roda
// igual, so' sem a silhueta.
layout(binding = 1) uniform sampler2D artTexture;
