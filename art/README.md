# art/

PNGs das silhuetas dos personagens. **Nao versionados** (veja `.gitignore`).

Nomes esperados, um por tema:

    gojo.png  sukuna.png  shikamaru.png  killua.png  higuruma.png

Requisitos:

- **PNG com canal alpha** (fundo transparente) — o shader usa o alpha para
  recortar a silhueta, dissolver as bordas em particulas e desenhar o rim light
- altura de **1080px ou mais**; proporcao livre
- a figura preferencialmente deslocada para um dos lados, deixando o centro
  livre para as janelas

Enquanto o arquivo nao existir, o tema roda normalmente com a paleta e o
shader; `artAmount` fica em 0 e a silhueta simplesmente nao e' composta.
Assim que voce colocar o PNG, ele aparece na proxima troca de tema.
