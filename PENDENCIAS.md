# Pendências

O que ficou em aberto, com contexto suficiente para retomar sem reler o
histórico. Ordenado por quem precisa agir, não por importância.

Última revisão: 27/08/2026.

---

## Decisões que são suas

Nada aqui está quebrado. São escolhas com custo, e a escolha é sua.

### Serviço de segredos — hoje não existe
O KWallet foi desligado em 25/08/2026 porque guardava **apenas** o token
inválido do `gh` e ficava pedindo senha para destrancar um cofre vazio. Sob o
Hyprland o diálogo dele abre sem janela-pai e some atrás das outras janelas.

Enquanto nada precisar de cofre, tudo bem — o git usa o helper `store`, o Zen
tem banco próprio. Se um dia quiser (por exemplo, para o `gh` guardar token
cifrado), vai precisar de um chaveiro que funcione fora do Plasma, com agente
que mostre o desbloqueio. Backup do conteúdo antigo em `~/.rice-backup-carteira/`;
reverter é `Enabled=true` no `~/.config/kwalletrc`.

### Suspensão está mascarada
`sleep.target`, `suspend.target` e `hibernate.target` são links para `/dev/null`
desde **21/05/2026**, antes deste projeto. Vale para o Plasma também, então não
é lacuna do Hyprland. Provavelmente foi por causa da NVIDIA travando ao voltar.
O menu de energia já esconde o botão sozinho quando o logind diz que não pode.

### Criptografia de disco
Nenhuma partição LUKS. É o único item desta lista que muda de verdade o
resultado do cenário "levaram meu computador" — nenhuma tela de login protege
dados em repouso. Projeto à parte, invasivo.

### Remover o Plasma
Custa ~184 MiB de disco e nada mais: parado, não consome RAM, VRAM nem boot.
Recomendação: usar uma semana como único desktop antes de decidir. Se for
remover, é em etapas — trocar `polkit-kde-agent` por `hyprpolkitagent`, trocar o
tema do SDDM (o `eos-breeze-sddm` depende de `plasma-workspace`), e preservar
Dolphin, Okular e kwallet explicitamente.

### `thesis/prazos.toml`: resolvido em 25/08/2026
Era um bloqueador. Sete prazos de candidatura, com sigla, data e descrição,
versionados e presentes no histórico.

Não é identificador, e por isso nenhuma varredura de literal o encontrava. O que
ele conta é estratégia: para onde a candidatura foi enviada, quando a formatura
se ratifica, qual é o plano B. Muda de valor conforme quem lê, e o README em
inglês existe justamente para ser lido por avaliador de programa de pesquisa.

Aplicado o padrão que este repositório já usava para o torneio: o dado real mora
fora do git, em `~/.config/rice/thesis-prazos.toml`. O formato ficou em
`thesis/prazos.example.toml`, o caminho antigo entrou no `.gitignore`, e o
arquivo saiu de todo o histórico com `filter-repo --path ... --invert-paths`.

Diferença deliberada em relação ao sanitizador: **aqui a ausência não trava**.
Sem a lista de identidades o sanitizador vazaria, então ali faltar é falha. O
relator de prazos não publica nada, então faltar é aviso: o `tese` diz onde criar
o arquivo e continua funcionando, e o `rice-doctor` marca com `!`, não com `X`.

---

## Torneio — falta só o seu lado

O sistema está pronto; o roteiro completo está em `torneio/ROTEIRO.md`.

**Ensaiado em 27/08/2026, e o encanamento está inteiro verde.** O caminho de
navegador foi exercitado pela primeira vez com `torneio ensaio` — briefing
sintético e público, uma rodada, nada da tese. Passaram todos os passos:
`rice-torneio janelas` abriu as duas abas no perfil do torneio e casou cada
janela com seu jurado (as duas nasceram com o título "Zen Browser", o que
confirma na prática por que a associação não pode ser por título);
`rice-torneio copiar` entregou o prompt pelo clipboard e focou a aba certa; o
vigia resolveu o dono **pela janela focada** com os dois jurados pendentes ao
mesmo tempo, que é a desambiguação que importa; o cancelamento soltou a espera
e deixou o estado `ABORTADO` limpo. Relatório em
`~/.local/share/torneio/ensaio/ENSAIO.md`.

Dois defeitos saíram do ensaio, ambos corrigidos:

- **`rice-torneio fechar` podia fechar uma janela sua.** Ele focava e chamava
  `hl.dsp.window.close()` sem alvo. Com endereço obsoleto no mapa, o foco falha
  em silêncio — `hl.dsp.focus` avisa `window not found` e o dispatch ainda sai
  com sucesso — e o `close` acerta o que estiver na frente. Aconteceu de
  verdade: fechou uma janela do Zen sem relação com o torneio. Agora o `close`
  leva seletor (`hl.dsp.window.close({ window = ... })`, que ele aceita, ao
  contrário do que o comentário antigo afirmava) e o foco é confirmado antes.
  O `copiar` também confirma, porque colar o briefing na janela errada tem o
  mesmo tipo de dano.
- **Cada cópia gerava duas capturas.** O `cliphist store`, que também vigia o
  clipboard nesta máquina, re-oferece o conteúdo depois de arquivá-lo e o
  `wl-paste --watch` dispara outra vez. Conteúdo idêntico ao já gravado passou
  a ser ignorado.

**A decisão `3.1`, sugerida abaixo para estrear, não passa.** Medido no mesmo
dia: classifica AMARELO e o auditor devolve BLOQUEAR, tendo reconstruído o
achado inédito com confiança alta a partir do briefing gerado. Não é falha do
portão — é o portão funcionando. O que falta é um briefing que responda às seis
subperguntas de governança sem descrever a arquitetura, e ele não existe ainda.

1. **As contas dos titulares**, dentro do perfil `torneio` do Zen
   (`rice-zen-torneio`), com treino e histórico **desligados** em cada serviço.
   O júri mudou em 27/08/2026: `gemini-web` na **sua conta pessoal com Pro
   pago**, e `qwen-web` em conta dedicada, no lugar do `chatgpt-web`. O motivo
   de ambos é o mesmo — no plano gratuito, ChatGPT e Gemini rebaixam para um
   modelo menor quando o limite acaba, e não avisam; como `modelo` no
   `jurados.toml` é rótulo, o `FINAL.md` registraria uma deliberação que outro
   modelo fez. Desligar a Atividade dos apps Gemini deixa de ser higiene e
   passa a ser a defesa principal. Detalhes na emenda do ADR-021.
2. **Revisar as duas listas fora do git**: `~/.config/rice/torneio-identidades.toml`
   (12 literais) e `torneio-vermelhos.toml` (4 decisões). Leia procurando o que
   **não** está lá.
3. **Decidir sobre a emenda do ADR-021** (`torneio/ADR-021-emenda-proposta.md`).
   Aplicar significa editar o ADR dentro do vault, e isso é ato seu.
4. **Rodar o primeiro torneio** — depois que houver decisão que passe. A `3.1`
   está bloqueada pelo auditor (ver acima).
5. Sobrou um torneio `1.3` em `AGUARDANDO_APROVACAO` desde 21/08. Se era teste,
   ignore; se não, o `FINAL.md` dele está esperando leitura.

---

## Funcionalidades que faltam

### OSD de volume (Parte B4)
Não existe indicador na tela ao mudar o volume. Junto vinha a ideia do medidor
VU estéreo na barra.

### Wallpapers por imagem e por vídeo
O terreno já está levantado: `qt6-multimedia` e `qt6-multimedia-ffmpeg` estão
instalados com `QtMultimedia/Video.qml`, então dá para tocar vídeo dentro do
`Wallpaper.qml` sem processo extra, herdando a pausa que já existe em tela
cheia. **Falta o material**: as imagens baixadas do Pinterest são miniaturas
(736×1308, 735×410, 720×1273) e não servem em 1920×1080.

### A pasta `art/` está vazia
Nenhum PNG. O `composeArt` dos shaders fica inerte e o Quickshell avisa a cada
troca de tema (`Cannot open: .../art/<tema>.png`). Ou geramos a arte, ou o
`Wallpaper.qml` deveria calar o aviso quando o arquivo não existe.

### Fase 8 — SSD e Windows
O item grande que nunca começou.

---

## Dívidas técnicas conhecidas

### `gojo` produz pasta vermelha em vez de azul
Descoberto em 26/08/2026 ao refazer as capturas do `docs/rice-vista.html`.
`rice set gojo` grava `[Icons] Theme=Colloid-Dark` no `kdeglobals`, e o
`folder.svg` desse tema é azul `#60c0f0`. O Dolphin renderiza `#AA3840`,
vermelho escuro.

Não é o rice errando o nome, e não é cache. Medido: forçar `Colloid-Green-Dark`
no mesmo caminho dá verde, `Colloid-Red-Dark` dá `#F44336` como manda o SVG, e
`Colloid-Teal-Dark` dá teal. Só `Colloid-Dark`, a variante base sem sufixo de
cor, sai fora do seu próprio arquivo. O pacote está íntegro (`pacman -Qkk`, 0
arquivo alterado) e não há tema de mesmo nome em `~/.icons` sombreando o do
sistema.

Como não achei a causa, o documento passou a ilustrar a troca de cor com
`killua` (`Colloid-Teal-Dark`), que rende fiel. Quem for investigar começa por
descobrir qual arquivo o `KIconLoader` escolhe de fato — o `folder.svg` de
`places/scalable` não é o que aparece na tela.

### `docs/rice-vista.html`: resolvido em 27/08/2026
A captura do menu de aplicativos trazia o campo "digite para filtrar, ou clique
num ícone" e o contador "56 apps". Não era só uma versão anterior da interface:
era um lançador **aposentado**. Hoje `Super+Espaço` abre o `nwg-drawer`
(`hyprland.lua:328`), residente desde a inicialização — o
`shell/AppsButton.qml:46` diz isso com todas as letras, e não existe mais
lançador próprio em QML.

Refeita a captura na sessão viva e reescrita a legenda junto, que era exatamente
o custo que travava o item: ela descrevia a célula alta e a fonte do campo
daquela versão. A figura nova mostra o campo de busca no topo, a fileira de
categorias, os favoritos na primeira linha e o rodapé `61 entries (+152 hidden)`.
A barra do Quickshell foi recortada, para manter o enquadramento das outras
figuras da seção.

### ThemePicker duplica se houver um segundo monitor
`Bar` é instanciado por tela (`Variants` sobre `Quickshell.screens`), e o
`ThemePicker` mora dentro dele — com duas telas, dois `IpcHandler` com o mesmo
alvo `tema`, e o segundo é ignorado. Hoje é inofensivo porque só há um monitor;
se você plugar outro, o seletor precisa sair do `Bar` para o `shell.qml`.

### `docs/arquitetura.html`: resolvido em 27/08/2026
`Hyprland --verify-config` dá **falso positivo** com plugin carregado. Medido de
novo em 27/08/2026, e é pior do que estava registrado: além de acusar as treze
chaves `plugin.hyprbars.*` como desconhecidas, ele quebra o Lua logo depois em
`attempt to index a nil value (field 'hyprbars')` e sai com código 1 — enquanto
`hyprctl configerrors` devolve vazio na sessão viva, com o hyprbars carregado.

A receita "Adicionar uma tecla" e o resumo de comandos passaram a usar
`hyprctl configerrors`, e uma caixa de aviso no documento explica por que o
`--verify-config` não serve aqui.

### Clique numa janela sob o Zen maximizado — não confirmado
O botão verde deixou de usar o modo tela cheia do compositor (`rice-maximize`),
o que **pode** ter resolvido. Medi que o clique-para-focar comum funciona, mas o
seu cenário específico ainda não foi reproduzido. Se voltar a acontecer, dá para
medir com injeção de entrada (`ydotool`, já instalado; o daemon fica desligado).

---

## Candidatos a issue no Hyprland

Dois sobreviveram à triagem de 25/08/2026, com reprodução isolada e número.
Nenhum enviado ainda.

1. **`hyprctl descriptions` nunca reporta `true` em opção booleana.**
   0 de 174 booleanas trazem `current: true`, sendo que 68 têm `default: true`.
   75 divergem do `getoption`, todas na mesma direção. Repro de um comando.
2. **`--verify-config` acusa chave de plugin válida como desconhecida.**
   Config mínima de três linhas reproduz; o compositor aceita a mesma chave.

Um terceiro ficou de fora por falta de experimento de controle: o bind de
soltura em `Alt_L` dispara de forma intermitente (0 em 5 sem `non_consuming`,
~1 em 3 com ele). Falta saber se ele é confiável quando **não** existe um
Alt+Tab competindo pelo mesmo modificador.
