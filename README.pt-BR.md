# rice

*Versão em inglês: [README.md](README.md)*

Ambiente autoral do Gustavo, EndeavourOS · Hyprland (ao lado do Plasma) · NVIDIA.

Uma fonte unica de verdade governa a aparencia de tudo. Um comando troca o mundo
inteiro, ao vivo, sem logout.

```
themes/<nome>.toml  ──(templates)──>  ~/.config/*  ──(hooks + OSC)──>  recarga ao vivo
```

## Uso

```bash
rice list           # temas disponiveis, com swatch de cores
rice set ember      # aplica
rice next / prev    # anda no ciclo
rice random         # sorteia outro
rice undo           # volta ao anterior
rice show <nome>    # imprime a paleta inteira
rice render <nome>  # renderiza sem aplicar (diagnostico)
```

## Estrutura

| Pasta | O que e' |
|---|---|
| `themes/` | **fonte unica**: paleta, vidro, parametros do shader, arte |
| `templates/` | um `.tmpl` por app consumidor, a 1a linha declara o destino |
| `hooks/` | executaveis rodados apos aplicar o tema (recarregar Hyprland, Quickshell…) |
| `bin/rice` | o motor (Python, stdlib apenas) |
| `shell/` | config Quickshell: wallpaper, barra, launcher, overlay do Jarvis |
| `art/` | PNGs dos personagens (nao versionados) |
| `state/` | tema atual e anterior (nao versionado) |

## Templates

A primeira linha declara para onde o arquivo renderizado vai:

```
#!out: ~/.config/ghostty/theme-rice
background = {{palette.bg}}
```

Placeholders sao `{{secao.chave}}` com filtros opcionais encadeados por `|`:

| Filtro | `#1A1B26` vira |
|---|---|
| *(nenhum)* | `#1A1B26` |
| `nohash` | `1A1B26` |
| `rgb` | `26, 27, 38` |
| `rgbfloat` | `0.1020, 0.1059, 0.1490` (para shaders GLSL) |
| `hypr` | `rgba(1a1b26ff)` |
| `hypr:0.8` | `rgba(1a1b26cc)` |
| `hyprsolid` | `rgb(1a1b26)` |
| `alpha:0.5` | `rgba(26, 27, 38, 0.5)` |
| `mix:#FFFFFF:0.2` | clareia 20% em direcao ao branco |
| `contrast` | `#FFFFFF` ou `#000000`, o que ler melhor sobre a cor |
| `pct` / `int` | para numeros (`glass.opacity` -> `86`) |

## Como as cores chegam a cada app

| App | Mecanismo | Recarga |
|---|---|---|
| Ghostty | `templates/ghostty.tmpl` -> `theme-rice` | **OSC 4/10/11** nos `/dev/pts` abertos: instantanea, sem reiniciar |
| starship | *nenhum*: usa nomes ANSI (`blue`, `purple`) | automatica, junto com o OSC do terminal |
| Hyprland | `templates/hypr-colors.tmpl` | hook: `hyprctl reload` |
| Quickshell | `templates/shell-theme.tmpl` (JSON) | hook: IPC, interpola em ~800ms |
| GTK / Qt | templates proprios | hook: `gsettings` / `kdeglobals` |

O truque do starship e' deliberado: como o prompt so' usa nomes de cor ANSI, e o
`rice` reescreve a paleta ANSI do terminal via OSC, o prompt acompanha o tema sem
regenerar arquivo nenhum e sem reiniciar o shell.

## Notas de hardware

**NVIDIA (GTX 1660 SUPER, driver 595 `nvidia-open`)**, o driver ja suporta explicit
sync, entao o Hyprland roda bem. Se aparecer congelamento de tela, o escape conhecido
e' desligar explicit sync em `hypr/hyprland.conf`:

```
render { explicit_sync = 0 }
```

**Bluetooth**: codecs em `~/.config/wireplumber/wireplumber.conf.d/51-bluez.conf`,
na ordem LDAC > aptX HD > aptX > AAC > SBC-XQ > SBC. O auto-switch para HFP esta
**desligado** para nao derrubar a musica para qualidade de telefone, o custo e' que
o microfone do fone BT fica indisponivel. Para reverter:

```bash
wpctl settings bluetooth.autoswitch-to-headset-profile true
```

**Shell**: `$SHELL` continua sendo `bash`, de proposito: scripts, cron, ssh e o
Claude Code nao mudam de comportamento. O `fish` e' lancado pelo Ghostty via
`command = /usr/bin/fish`. Para tornar definitivo: `chsh -s /usr/bin/fish`.

## Estado

- [x] Fase 0: limpeza de disco, Bluetooth, repo
- [x] Fase 1: terminal (Ghostty, fish, starship, ferramentas)
- [x] Fase 2: Hyprland (config Lua, valida com 0 erros)
- [x] Fase 3: Quickshell: barra, notificacoes, paineis de audio e bluetooth
- [x] Fase 4: motor de temas (13 consumidores, gatilhos por horario e rotacao)
- [x] Fase 5: shader wallpaper reativo (6 shaders, um por tema)
- [x] Fase 6: Jarvis (texto + push-to-talk, supervisor de seguranca)
- [x] Fase 7: Zen Browser (falta rodar `rice-setup-zen` apos o 1o uso)
- [ ] Fase 8: SSD / Windows (sessao dedicada, com backup)

## Atalhos

| Tecla | Acao |
|---|---|
| `Super`+`Enter` | terminal |
| `Super`+`Espaco` | grade de aplicativos, com busca |
| `Super`+`R` | abrir pelo nome, numa linha so' |
| `Super`+`T` / `Shift`+`T` | proximo / anterior tema |
| as 3 bolinhas da barra | clique: lista de temas · roda: ciclar · meio: sortear |
| `Super`+`A` | Jarvis por texto |
| `Super`+`V` (segurar) | Jarvis por voz |
| `Super`+`Q` | fecha janela · `Super`+`Shift`+`Q` sai |
| `Super`+`X` | menu de energia · tambem no botao da ponta direita da barra |
| `Super`+`G` / `Shift`+`G` | organizar em grade / soltar todas |
| `Super`+`1`..`0` | workspaces |
| `Super`+`C` | historico de area de transferencia |
| `Super`+`Shift`+`S` | recorte de tela, com anotacao |
| `Super`+`Shift`+`Print` | recorte para arquivo (caminho no clipboard) |

## Area de trabalho

Tres pecas da comunidade, vestidas com a paleta do tema pelo mesmo motor de
templates que veste o terminal e a barra:

| Peca | O que e' | Vestida por |
|---|---|---|
| **nwg-dock-hyprland** | dock na base, apps fixados + janelas abertas | `templates/dock.tmpl` |
| **nwg-drawer** | grade de aplicativos em tela cheia, com busca | `templates/drawer.tmpl` |
| **hyprbars** | barra de titulo com os tres botoes, em toda janela | `hypr/hyprland.lua` |

O dock vive na camada `top`, acima das janelas. Era `bottom` ate' 25/08/2026,
com a ideia de que ele mora NA area de trabalho. So' que ai' bastava maximizar
uma janela para ele sumir inteiro, e sem ele nao ha' como abrir aplicativo pelo
mouse. O preco de `top` e' a faixa de 65px na base cobrir o rodape de uma janela
maximizada a mao. Pelo botao verde isso nao acontece, porque o `rice-maximize`
para antes do dock.

Fixar e soltar aplicativo e' botao direito, no dock ou na grade. Os dois
arquivos ficam em `~/.cache/` e guardam **nomes de arquivo** `.desktop`
(`zen.desktop`), nao caminhos completos: com caminho, os dois aceitam a
entrada e mostram a fileira vazia, sem reclamar.

O hyprbars e' plugin, entao depende da versao do compositor. O pacote
(`hyprland-plugin-hyprbars`) declara `hyprland>=0.56.0 <0.57.0`, o que faz o
pacman bloquear um upgrade que dessincronizaria os dois. Se mesmo assim ele
nao carregar, o `rice-doctor` avisa em vermelho, sem barra, nenhuma janela
tem botao de fechar.

## Jarvis

```bash
jarvis "onde estao meus pdfs?"    # pergunta
jarvis --sim | --nao              # responde a uma confirmacao
jarvis --undo                     # desfaz a ultima acao de arquivo
jarvis --test                     # autoteste da camada de seguranca
```

O modelo nunca executa nada: propoe, e o supervisor decide. Leitura e busca
sao livres, qualquer alteracao em disco mostra o comando exato e espera
aprovacao, `rm`, `sudo`, `chmod` e shell arbitrario sao recusados sempre.
Tudo vai para `~/.local/share/jarvis/actions.jsonl`, com desfazer.

## Diagnostico

```bash
rice-doctor      # estado do ambiente inteiro
```

## Ver o ambiente sem trocar de sessao

```bash
rice-shot saida.png                       # a barra, no tema atual
rice-shot ajuda.png gojo help toggle      # troca de tema e abre um painel
rice-shot energia.png "" power toggle
```

Fotografa o shell de verdade, os mesmos `shell/*.qml` da sessao, sem o
usuario sair do que esta fazendo.

Nao e' o Hyprland aninhado, e nao e' por falta de tentar. O compositor filho
aparece como janela dentro do KWin, mas o KWin suspende os frame callbacks
dela, e um compositor que nao recebe frame callback nao renderiza: `grim` e
`wf-recorder` esperam um quadro que nunca chega, mesmo com a janela ativa,
visivel e com DPMS ligado. Empilhar outro compositor por baixo tambem nao
resolve, sway e weston expoem `xdg_wm_base` v5 e o aquamarine exige v6, entao
o Hyprland aborta em `CBackend::create()`, e esta versao nao tem backend
headless.

O que destrava e' notar que o SHELL nao depende do Hyprland, depende de
layer-shell. O sway em modo headless tem layer-shell, nao tem janela para
ficar oculta (entao sempre renderiza) e implementa `wlr-screencopy`. O
Quickshell roda dentro dele igual a sessao real.

    sway (headless, sem tela)  ->  quickshell  ->  grim

Fica de fora so' o que vem do Hyprland: workspaces e lista de janelas, cuja
capsula aparece vazia. Todo o resto e' fiel, inclusive o wallpaper com shader,
que e' como os shaders foram calibrados.

Para apps que nao sao do shell (Dolphin, por exemplo), o caminho e' um X
virtual, que tambem nao toca a sessao do usuario:

```bash
Xvfb :99 -screen 0 1500x950x24 &
DISPLAY=:99 QT_QPA_PLATFORM=xcb QT_QPA_PLATFORMTHEME=kde dolphin ~ &
DISPLAY=:99 import -window root tela.png
```

## Gerenciador de arquivos

```bash
rice-setup-dolphin      # roda uma vez
```

O Dolphin sai de fabrica na vista de detalhes, com icones de 16px e nenhuma
previa ligada, e' isso, e nao o tema, que faz as pastas parecerem retangulos.
Os geradores de miniatura ja' vem instalados no EndeavourOS, ninguem os liga.

As CORES continuam vindo do motor de temas pelo `kdeglobals`. O tema de ICONES
tambem: o hook `22-appearance` escolhe a variante do Colloid pelo matiz do
acento, entao com Sukuna as pastas ficam vermelhas, com Gojo azuis, com Nature
Green verdes.

## Torneio de IAs

```bash
torneio briefing <ID> --so-preview   # mostra o que sairia. NAO envia nada
torneio novo <ID> [--jurados a,b,c] [--rounds 1|2]
torneio estado [<ID>]                # lista, ou detalha um
torneio retomar <ID>                 # continua de onde parou
torneio jurados                      # quem joga, por qual via, e se da' para usar

rice-torneio estado | janelas | copiar <jurado> | alerta | cancelar
```

Ou `Super + D`, que abre o widget: escolher a decisao entre as abertas da tese,
marcar quem julga, e conduzir dali.

Submete a mesma decisao a varios modelos e os faz convergir em rodadas:

    briefing -> round 1 -> round 2 [-> 2.1] -> votacao -> FINAL.md

Quantas rodadas de sintese acontecem e' parametro de abertura (`--rounds`), nao
deteccao heuristica. Estado numa pasta por decisao em
`~/.local/share/torneio/<ID>/`, sem banco de dados.

**O sistema entrega `FINAL.md` e PARA.** Nada entra no `DECISION_REGISTER` sem
ato humano.

### Tres vias, e a do meio e' a principal

| via | quem | como responde |
|---|---|---|
| `local` | Claude | `claude -p` dentro do repositorio, travado em leitura |
| `navegador` | Gemini, ChatGPT, Kimi, Qwen, MiMo | o sistema prepara o texto, **voce cola** |
| `api` | sobra dos experimentos | chave propria, nao e' o caminho |

O juri de navegador existe por duas razoes. Pela web voce usa os modelos
completos (Gemini 3.1 Pro, Qwen3.8-Max, Kimi K3) de graca, enquanto por API os
mesmos custariam caro ou nem existem em tier gratuito. E o custo em dinheiro
fica **zero**, que foi o que decidiu a arquitetura.

Com uma ressalva que so' aparece no uso: nos planos gratuitos, esgotado o
limite do modelo forte, ChatGPT e Gemini nao recusam — respondem com um modelo
menor e nao dizem. Como `modelo` no `jurados.toml` e' rotulo, e quem escolhe e'
voce na interface, o `FINAL.md` registraria uma deliberacao que outro modelo
fez. Foi o que tirou o ChatGPT da titularidade em 27/08/2026.

Nada aqui interage com servico nenhum. O sistema poe texto no clipboard,
abre janelas do compositor, le arquivos e compara pixels da propria tela. Quem
cola e envia e' voce, em toda rodada, e e' isso que separa este caminho da
automacao de web UI, que continua recusada (veja abaixo).

### O fluxo, na pratica

1. `Super + D` -> escolha a decisao e os jurados -> **abrir torneio**.
2. O briefing e' gerado, classificado e auditado. Em vermelho, para aqui: o
   texto nao sai da maquina.
3. **Abrir as abas** -> um workspace `torneio` com uma janela por jurado, no
   perfil do navegador que voce configurou.
4. Para cada jurado: **copiar** -> a aba e' focada, voce cola e envia.
5. Quando cada IA termina de responder, um alerta sonoro avisa. Voce clica no
   botao de copiar da resposta e ela e' **arquivada sozinha** no lugar certo 
   quem decide de quem e' a resposta e' a janela que estava focada.
6. Round 2 em diante o texto a colar e' so' a mensagem nova: o briefing e a
   resposta anterior ja' estao no historico daquela conversa.

A rodada e' paralela: os prompts dos tres saem juntos, para voce colar nas tres
abas e ir fazer outra coisa em vez de esperar uma terminar por vez.

### Privacidade

O `CLAUDE.md` do vault da tese classifica conteudo de tese como T1 e manda
"Claude only". O torneio abre uma excecao nomeada e delimitada, registrada
em `hub/adr/ADR-021-torneio-ia-excecao-privacidade.md` do proprio vault.
Proposta de emenda para o transporte por navegador em
`torneio/ADR-021-emenda-proposta.md`.

Sao cinco camadas, e nenhuma garante nada sozinha:

1. O briefing e' GERADO no nivel de abstracao certo: numeros do seu
   trabalho saem por faixa ("duas a tres centenas"), nao por valor. Isto e'
   diferente de gerar rico e censurar depois, que foi como comecou.
2. **Classificacao por decisao** em verde / amarelo / vermelho. Em vermelho o
   juri externo e' recusado pelo codigo, nao por disciplina.
3. **Lista vermelha declarada** (`~/.config/rice/torneio-vermelhos.toml`) que
   SOBE o nivel quando a classificacao erra para baixo, e nunca desce. Casa por
   identificador de decisao **e** por padrao no texto, o que pega a decisao
   tecnica que puxa material sensivel por dependencia.
4. Substituicao de literais + detector de sobreviventes (`sanitizar.py`). O
   detector nao remove nada: aponta nome proprio que passou, porque o
   substituidor so' conhece o que foi listado e o perigo mora no que ninguem
   listou.
5. **Auditoria adversarial** (`auditor.py`): um segundo processo, sem acesso
   ao repositorio, recebe so' o texto final e tenta reconstruir instituicao,
   pessoa, achado inedito e participantes. Pega o que regra nao pega, que e'
   inferencia, area + tipo de instituicao + regiao + ano + tamanho de amostra
   identifica melhor que um nome.

A garantia e' a sexta: voce le' antes de colar
(`torneio briefing <ID> --so-preview`). As cinco existem para que ler seja
viavel e para que o que chega ate' voce ja' esteja quase certo.

Literal real nunca entra em arquivo versionado. `~/.rice` e' repositorio, e
um dia pode ganhar um remoto: um arquivo cujo proposito e' proteger o nome do
orientador nao pode ser o arquivo que publica o nome do orientador. Os nomes
moram em `~/.config/rice/torneio-identidades.toml`, permissao 600, junto do
`secrets.env`. O `sanitizar.toml` versionado tem so' regras.

Os prazos da tese seguem a mesma regra, em `~/.config/rice/thesis-prazos.toml`,
com o formato em `thesis/prazos.example.toml`. A diferenca esta' no que a
ausencia significa. Sem a lista de identidades o sanitizador vazaria, entao ali
faltar e' falha e o envio trava. O relator de prazos nao publica nada, entao
faltar e' aviso: ele diz onde criar o arquivo e continua funcionando.

### Dois riscos que so' existem no navegador

**Acumulacao.** 117 decisoes na mesma conta, ao longo de meses: cada briefing
pode ser anonimo e o conjunto nao ser. Contra isso valem chat novo a cada
decisao, rotulos de entidade salgados por decisao, `[COORTE·a3f1]` num torneio,
`[COORTE·9d02]` no seguinte, e historico/treino desligados na conta. O sal
ajuda na margem, nao e' a defesa principal.

**Atribuicao.** Numa conta pessoal, o conteudo fica amarrado a voce mesmo
perfeitamente anonimizado. Por isso o perfil de navegador do torneio e'
separado.

E o clipboard: briefing e respostas passam por ele, e um gerenciador de
historico guarda ambos. E' local, mas nao e' invisivel.

### O jurado Claude roda travado

Ele e' o unico com acesso ao repositorio, e por isso o unico que precisa de
trava. Foram necessarias tres camadas, cada uma descoberta por teste:

1. `--allowed-tools` sozinho **nao basta**: o `Write` continua carregado e a
   escrita chega a ser tentada, quem barra e' o sistema de permissoes, por a
   sessao ser nao-interativa. Depender disso e' depender do harness.
2. `--disallowed-tools` tira Write/Edit/Bash de fato. Mas com so' essas duas,
   uma consulta de teste listou 26 ferramentas MCP do GitHub carregadas,
   entre elas `create_or_update_file` e `create_repository`.
3. `--strict-mcp-config` com config vazia fecha isso. So' entao a sessao
   respondeu "Glob, Grep, Read, sao so' essas tres".

Verificar a qualquer momento: pedir ao jurado que liste as ferramentas dele.

### Automacao de web UI: continua recusada

Ha' uma diferenca que o nome "jurado por navegador" pode confundir. O que existe
e' assistencia a um humano que cola. O que nao existe, e nao vai existir
aqui, e' dirigir a interface web, clicar, digitar e enviar por script.

A especificacao original previa dirigir a interface do Gemini. Nao foi
construida, por dois motivos independentes:

- **Tecnico:** o Claude Code desliga a integracao com o Chrome quando autentica
  por chave de API ou token de servico, que e' o que um job de madrugada usa.
  O mecanismo se auto-desabilita no unico cenario em que seria necessario.
- **Contratual:** `gemini.google.com/robots.txt` faz `Disallow: /app/` e
  `/chat/`. Qwen e Kimi vao alem e proibem no proprio contrato: Qwen II.2(b)
  ("interact with ... in an automated manner"), Kimi §4.6(e) (scripts para
  "simular operacao manual").

O desenho original pedia ainda cadencia humana, jitter e nunca-headless, que
e', por definicao, fazer automacao parecer humana para nao ser detectada. Essa
camada nao foi construida e o caminho atual nao precisa dela, porque nao ha' o
que disfarcar.

Se algum dia alguem acrescentar envio automatico, a condicao cai e a excecao
do ADR-021 cai junto.

### Vigia de tela: como o alerta sabe que terminou

Nao le' a pagina. Compara **pixels** da regiao que a janela ocupa: `grim`
recorta pela geometria que o `hyprctl` informa, reduz a 48x48 em cinza, e
compara com o quadro anterior.

"Terminou" tem duas partes, e a primeira evita o erro obvio: a regiao precisa ter
**mudado** desde que o jurado entrou em espera, prova de que a resposta comecou
 e so' entao ficar parada por alguns segundos seguidos. Se voltar a mudar
depois do aviso, o alerta se retrata em silencio e volta a valer no fim de
verdade.

Limiar de 0,05 na diferenca media por pixel. Medido: cursor piscando da' 0,001,
uma linha nova de texto da' 0,84. Ajustavel por `RICE_TORNEIO_LIMIAR`.

**Limitacao honesta:** workspace escondido nao e' renderizado, e sem
renderizacao nao ha' pixel para comparar. O vigia so' funciona com o workspace
do torneio visivel. Com dois monitores isso nao atrapalha, com um, voce pode
olhar para o lado, mas nao trocar de workspace.

### Agendamento

Nao ha' timer instalado, e o `torneio noturno` recusa jurado de navegador:
as tres da manha o transporte manual esperaria as quatro horas do tempo limite e
abortaria a decisao. Na pratica, um torneio sem voce hoje roda com o Claude
sozinho, o que vale alguma coisa, mas nao e' deliberacao: nao ha' com quem
discordar.
