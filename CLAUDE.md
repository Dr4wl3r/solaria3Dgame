# ProjetoCoop3D

Action-RPG de Fases 3D, **Solo-first com Co-op local opcional** (2 jogadores), inspirado em Super Mario 3D World / Minecraft Dungeons e com menu/UI de alto contraste estilo Absolum.
Godot 4 (4.8, Forward Plus, Jolt Physics). O editor está em português.

## História e colecionáveis

Cânone completo em [`docs/HISTORIA.md`](docs/HISTORIA.md) (Reino de Solária, elenco e as 6 ilhas). Resumo:

- **Reino de Solária** dividido após a explosão do **Coração de Solária** (6 facetas).
- **Solo-first com Co-op local opcional; os 3 heróis (Bram, Lyra, Linki) são selecionáveis em ambos os modos** (Tela de Título → seleção → fase). O herói **não** é preso à vaga de controle (P1/P2):
  - **Bram** — `Barbarian.glb` + `axe_2handed.gltf`: Golpe Pesado e Pisada Pesada (quebra caixas e atordoa em área).
  - **Lyra** — `Mage.glb` + `staff.gltf`: Orbe Mágico (com lock-on) e Coroa de Cristais (protege quem estiver no raio).
  - **Linki** — `Knight.glb` + `sword_1handed.gltf`, o Guardião das Fronteiras: Corte Ágil de Espada, Chuva de Raios de Cristais e os **Totens de Solária** (marcos de pedra e cristal azul-ciano usados pelos antigos patrulheiros do reino).
- **Cristal da Ilha** (ex.: Cristal de Esmeralda na Ilha 1): selo/ícone de chefe vencido — não é mais coleta de fim de fase; a fase termina ao atravessar o Portal.
- **Fragmentos Menores / Prismas Secretos**: no pivot, **1 Prisma Secreto por fase** (no baú secreto).

## Gênero e escopo (pivot 2026-12-28)

Solária é um **Action-RPG de Fases Co-op local** (estilo Minecraft Dungeons / Castle Crashers), não um mundo aberto. Referência: [`docs/GAME_PIVOT_RPG_FASES.md`](docs/GAME_PIVOT_RPG_FASES.md).

- **Não criar** mapas abertos, ilhas contínuas nem exploração livre: cada Reino é uma fase curta (3 áreas + chefe), ligada por **portões que trancam ao entrar e abrem ao zerar a onda/puzzle**.
- Loop oficial: **Hub (Acampamento: Checkpoint + Mercador/Forja + Portal) → Fase (5–8 min) → Chefe do Reino → próximo Reino**. A meta é um jogo curto, polido e terminável em dupla.
- **Moeda única oficial: `Coins`** (substitui "Lascas de Sol"), usada só no Mercador/Forja.
- **Modos:** Solo-first com Co-op local opcional; **Bram, Lyra e Linki são selecionáveis em ambos os modos**. No Co-op os heróis da dupla são únicos (duplicata bloqueada; escolher o herói do parceiro troca as vagas dos dois).
- **Herói × vaga de controle:** `character_id` (`"bram"`, `"lyra"`, `"linki"`) define papel, modelo, arma e cooldowns; `control_slot` (`1` → `p1_*`, `2` → `p2_*`) define a entrada. O mouse pertence à vaga 1: um Linki na vaga 2 ataca com `p2_attack` e mira pela direção do personagem, sem roubar o mouse do P1. Definições centralizadas em `scripts/core/hero_catalog.gd` (`HeroCatalog`); seleção salva em `GameState.p1_hero` / `GameState.p2_hero`.
- **Linki, Totens de Solária e Chuva de Raios de Cristais deixam de ser congelados:** são as habilidades de um herói jogável em qualquer modo (e continuam úteis para testar em solo no F5).
- **Direção visual de menu/UI (estilo Absolum):** minimalista e de alto contraste — fundo azul-noite/obsidiana com brilho âmbar/dourado, tipografia marcante, menu só em texto com marcador `◆` (sem caixas/botões pesados) e palco 3D em tempo real com os heróis em destaque à direita, iluminados por *rim light* na cor de cada um.
- **Pilares de combate (estilo Absolum — direção registrada, a implementar após M1–M3):** (1) **Combo de 3 golpes** encadeados; (2) **Esquiva Perfeita** — janela curta no início da esquiva que anula o dano e devolve um contra-ataque; (3) **Especial por agressão** — a carga do especial sobe ao acertar/aparar, além da recarga; (4) **Bênçãos pós-onda** — ao zerar cada onda, escolher 1 bênção curta (dano, vida, recarga).
- **Fora de escopo até depois do M4** (não implementar): 3 Prismas por fase, Cristal da Ilha como coleta de fim de fase, Pulso de Solária, Núcleo do Guardião, árvore de talentos, Fantasma co-op.
- Colecionáveis por fase: **Estilhaços (X/4)** e **1 Prisma Secreto** no baú secreto; **2 baús** (normal e secreto); **`nivel_arma` Nv 1–3** com **+25% de dano por nível (`1.0 / 1.25 / 1.5`)**, comprado na Forja.
- Os 6 Reinos = 6 capítulos, cada um com um estandarte de cor do pack (`banner_pattern*_{green,red,blue,brown,white,yellow}.gltf`); Selva da Bruma usa marrom.
- Produção em 4 marcos (M1 Hub + Loja → M2 Fase 1 → M3 Chefe do Reino 1 → M4 Polimento + Reino 2); não abrir frente fora do marco atual.

## Convenções de código

- **GDScript com tipagem estática** em tudo: `var velocidade: float = 0.0`, `func _physics_process(delta: float) -> void:`, `@onready var alvo: Node3D = $Alvo`. Evite `Variant` implícito.
- **Comentários em português**, curtos e só onde o porquê não é óbvio.
- **Scripts modulares e curtos**: uma responsabilidade por script, prefira composição (nós filhos) a scripts gigantes. Nada de comentar o que o código já diz.
- **Nunca usar sintaxe do Godot 3.** Em Godot 4:
  - `CharacterBody3D` + `velocity` + `move_and_slide()` **sem argumentos** (não existe `move_and_slide(velocity, up_direction)`).
  - `@export var x: float = 1.0` e `@onready var y: Node = $Y` (nunca `export var` / `onready var`).
  - `is_on_floor()`, `Input.get_axis()`, `Area3D.body_entered` (em vez de `KinematicBody`, `move_and_slide(velocity, Vector3.UP)`, `connect("body_entered", ...)`).
  - Sinais com `sinal.emit()` e `sinal.connect(_on_sinal)`.
  - `await get_tree().create_timer(1.0).timeout`, nunca `yield`.
  - `Tween` via `create_tween()`, nunca `interpolate_property`.

## Orientação dos modelos (importante)

- A **frente visual de todo modelo é -Z** (o mesmo -Z do `Node3D.forward`).
- **Rotacione sempre apenas o nó `ModelPivot` em Y**: para apontar o modelo na direção horizontal `dir` (`Vector3`), use `model_pivot.rotation.y = atan2(-dir.x, -dir.z)` (equivale a `look_at(global_position + dir, Vector3.UP)` no pivô). Nunca rotacione a raiz `CharacterBody3D` em Y nem gire o modelo importado em X/Z.
- Estrutura padrão de personagem: `Raiz (CharacterBody3D)` → `ModelPivot (Node3D)` → modelo `.glb` + `CollisionShape3D`. A raiz só se move (translação); o giro visual fica no `ModelPivot`.

## Estrutura de pastas

```
assets/
  audio/music/        música
  audio/sfx/          efeitos sonoros
  models/characters/  personagens (.glb)
  models/kaykit_adventurers/  pacote KayKit Adventurers 2.0 FREE (somente glTF)
  models/enemies/     inimigos
  models/environment/ cenário
  models/props/       objetos cenográficos
  models/weapons/     armas e itens de ataque
  ui/                 ícones, fontes, temas
data/                 dados do jogo (configs, tabelas, saves)
scenes/
  enemies/            cenas de inimigos
  levels/             fases
  player/             cenas de jogadores
  puzzles/            puzzles e mecanismos
  ui/                 HUD, menus
scripts/
  autoload/           singletons (registrar em Projeto > Configurações > Globais)
  camera/             câmera
  combat/             efeitos de combate (CombatFx)
  core/               autoloads e dados (GameState, SfxManager, HeroCatalog)
  enemies/            lógica de inimigos
  levels/             coordenação de fase/arena
  pickups/            coletáveis
  player/             lógica de jogadores (PlayerController = herói × vaga de controle)
  puzzles/            lógica de puzzles
  ui/                 Tela de Título, seleção de heróis, HUD
  vfx/                shaders e efeitos visuais
```

A cena principal é `scenes/TitleScreen.tscn` (menu → seleção de herói → `scenes/levels/TestArena.tscn`). A `TestArena` lê `GameState.modo_de_jogo`, `p1_hero` e `p2_hero` e instancia os `Player.tscn` conforme a escolha — não há mais `Player1/Player2/Player3` fixos na cena.

Pastas vazias são mantidas no Git com arquivos `.gitkeep` (o Godot ignora arquivos que começam com `.`).

## Input Map

Todas as ações têm prefixo do jogador: **`p1_`** (Jogador 1, Joypad Device 0) e **`p2_`** (Jogador 2, Joypad Device 1). Nunca crie ações sem esses prefixos para controles de jogador. O teclado está configurado como *physical keycode* (funciona igual em teclado ABNT2).

| Ação         | P1 teclado | P1 joypad (dev 0)        | P2 teclado          | P2 joypad (dev 1)        |
|--------------|------------|--------------------------|---------------------|--------------------------|
| `*_left`     | A          | stick esq. X- / D-pad ←  | Seta Esquerda       | stick esq. X- / D-pad ←  |
| `*_right`    | D          | stick esq. X+ / D-pad →  | Seta Direita        | stick esq. X+ / D-pad →  |
| `*_up`       | W          | stick esq. Y- / D-pad ↑  | Seta Cima           | stick esq. Y- / D-pad ↑  |
| `*_down`     | S          | stick esq. Y+ / D-pad ↓  | Seta Baixo          | stick esq. Y+ / D-pad ↓  |
| `*_jump`     | Espaço     | Botão A (0)              | Enter ou Numpad 0   | Botão A (0)              |
| `*_attack`   | F          | Botão X (2)              | K                   | Botão X (2)              |
| `*_special`  | G          | Botão Y (3)              | L                   | Botão Y (3)              |
| `*_interact` | E          | Botão B (1)              | J                   | Botão B (1)              |
| `*_potion`   | Q          | —                        | P                   | —                        |
| `*_dash`     | Shift ou C | Botão 10 (ombro)         | O ou /              | Botão 10 (ombro)         |
| `*_sobe`     | R          | —                        | I                   | —                        |
| `*_desce`    | T          | —                        | U                   | —                        |

**Linki (Corte Ágil / Chuva de Raios):** o mouse é da vaga 1 — `P1 Linki` ataca com **Clique Esq.** ou `F` (`p1_attack`) e mira a Chuva com **Segurar Clique Dir.** ou `G` (`p1_special`); o toque em `F` perto de uma caixa agarra em vez de atacar. `P2 Linki` não usa mouse: ataca com `K` (`p2_attack`) e mira com `L` (`p2_special`) pela direção do personagem. As ações legadas `solo_attack`/`solo_special` (`J`/`K`) continuam valendo **só** como atalho extra do P1 Linki quando o modo é Solo. `*_sobe`/`*_desce` movem o objeto levitado pela Lyra (`I`/`U` no P2, `R`/`T` no P1).

Leitura no código (exemplo para o jogador 1):

```gdscript
var direcao: Vector2 = Input.get_vector("p1_left", "p1_right", "p1_up", "p1_down")
var pulou: bool = Input.is_action_just_pressed("p1_jump")
```

As ações de UI padrão do Godot (`ui_accept`, `ui_cancel`, etc.) continuam existindo para menus.

## Collision Layers (3D Physics)

Definidas em Projeto > Configurações do Projeto > Nomes de Camadas > Física 3D:

| Bit | Índice | Nome          | Uso típico                                             |
|-----|--------|---------------|--------------------------------------------------------|
| 1   | 1      | `World`       | chão, paredes, plataformas                             |
| 2   | 2      | `Players`     | corpo dos jogadores                                    |
| 3   | 3      | `Enemies`     | corpo dos inimigos                                     |
| 4   | 4      | `PlayerAttacks` | hitboxes de ataques dos jogadores                    |
| 5   | 5      | `EnemyAttacks`  | hitboxes de ataques dos inimigos                     |
| 6   | 6      | `Interactables` | botões, alavancas, portas, puzzles                   |
| 7   | 7      | `Collectibles`  | moedas, itens coletáveis                             |

No código, use constantes nomeadas em vez de números soltos (ex.: `const CAMADA_WORLD: int = 1 << 0`, `const CAMADA_PLAYER: int = 1 << 1`) e defina `collision_layer` / `collision_mask` no `Inspetor` de cada `CollisionObject3D`/`Area3D` conforme a tabela.

## Modelos e animações — KayKit Adventurers 2.0 FREE (somente glTF)

O pacote fica em `assets/models/kaykit_adventurers/` (mantido só em glTF; as pastas `fbx/`, `fbx(unity)/` e `obj/` foram removidas). **Não invente nomes de animação** — use os nomes exatos abaixo.

### Personagens (`.glb`, 6)

Todos usam o mesmo esqueleto `Rig_Medium`, então qualquer animação da tabela funciona em qualquer personagem. Os `.glb` **não têm `AnimationPlayer`** (sem animações embutidas); as texturas são embutidas e o Godot as extrai para o PNG ao lado (`<Personagem>_<textura>.png`) — não apague esses PNGs com maiúscula.

- `res://assets/models/kaykit_adventurers/Characters/gltf/Barbarian.glb`
- `res://assets/models/kaykit_adventurers/Characters/gltf/Knight.glb`
- `res://assets/models/kaykit_adventurers/Characters/gltf/Mage.glb`
- `res://assets/models/kaykit_adventurers/Characters/gltf/Ranger.glb`
- `res://assets/models/kaykit_adventurers/Characters/gltf/Rogue.glb`
- `res://assets/models/kaykit_adventurers/Characters/gltf/Rogue_Hooded.glb`

### Armas e props (`.gltf` + `.bin`, 31 arquivos em `res://assets/models/kaykit_adventurers/Assets/gltf/`)

Em uso inicial:

- `res://assets/models/kaykit_adventurers/Assets/gltf/axe_2handed.gltf` (com o Barbarian)
- `res://assets/models/kaykit_adventurers/Assets/gltf/staff.gltf` (com o Mage)
- `res://assets/models/kaykit_adventurers/Assets/gltf/sword_1handed.gltf` (com o Knight, Modo Solo)

Outras armas no mesmo formato: `sword_1handed`, `sword_2handed`, `axe_1handed`, `dagger`, `bow`, `bow_withString`, `crossbow_1handed`, `crossbow_2handed`, `wand`, `quiver`, `arrow_bow`, `arrow_crossbow`, escudos (`shield_*`), `spellbook_closed`, `spellbook_open`, `smokebomb`, `mug_empty`, `mug_full`. Sempre use o `.gltf` junto com o `.bin` de mesmo nome.

### Arquivos de animação (separados, `.glb`)

- `res://assets/models/kaykit_adventurers/Animations/gltf/Rig_Medium/Rig_Medium_General.glb` — 15 animações (idle, dano, morte, interação…)
- `res://assets/models/kaykit_adventurers/Animations/gltf/Rig_Medium/Rig_Medium_MovementBasic.glb` — 11 animações (andar, correr, pular)

As animações vêm **separadas** dos personagens: para animar, crie um `AnimationPlayer` no rig do personagem e adicione uma biblioteca de animação a partir desses arquivos (ou copie as animações desejadas). As malhas `Mannequin_*` desses arquivos não têm textura e servem só de referência — não as exiba no jogo.

**Loop:** todas as animações vêm com `loop=false`. Ativar `LOOP_LINEAR` (no `Inspetor` da animação no `AnimationPlayer`) em **`Idle_*`, `Walking_*` e `Running_*`**. As de salto, ataque, dano, morte e interação devem rodar uma vez.

| Categoria | Nomes exatos | Arquivo |
|-----------|--------------|---------|
| Parado | `Idle_A`, `Idle_B` | `Rig_Medium_General.glb` |
| Andar | `Walking_A`, `Walking_B`, `Walking_C` | `Rig_Medium_MovementBasic.glb` |
| Correr | `Running_A`, `Running_B` | `Rig_Medium_MovementBasic.glb` |
| Pular | `Jump_Start`, `Jump_Idle`, `Jump_Land`, `Jump_Full_Short`, `Jump_Full_Long` | `Rig_Medium_MovementBasic.glb` |
| Dano | `Hit_A`, `Hit_B` | `Rig_Medium_General.glb` |
| Morte | `Death_A`, `Death_B` (poses estáticas: `Death_A_Pose`, `Death_B_Pose`) | `Rig_Medium_General.glb` |
| Interagir / pegar | `Interact`, `PickUp`, `Use_Item`, `Throw` | `Rig_Medium_General.glb` |
| Spawn | `Spawn_Air`, `Spawn_Ground` | `Rig_Medium_General.glb` |
| Referência | `T-Pose` | ambos |

**Não existe animação de ataque** no pacote grátis. Para o ataque, use `Use_Item` ou `Throw` como base (ou uma animação própria depois).

### Outros modelos (preencher quando forem adicionados)

| Modelo (.glb) | Pasta | Animações disponíveis (nomes exatos) | Observações |
|---------------|-------|--------------------------------------|-------------|
| _(a preencher)_ | `assets/models/enemies/` |  |  |
| _(a preencher)_ | `assets/models/environment/` |  |  |
| _(a preencher)_ | `assets/models/props/` |  |  |

## Como trabalhar neste projeto (fluxo obrigatório)

Sempre que alterar cenas ou scripts, na resposta:

1. **Diga quais nós conferir no Godot**, usando os nomes do editor em português: **Cena** (árvore de nós), **Inspetor** (propriedades, `Collision Shape`, `Collision Layer`/`Mask`, script anexado), **Sinais** (conexões de sinal) e **Arquivos** (o script/cena aparece no lugar certo da pasta).
2. **Explique como testar**: tecla(s) ou botão(is) do Input Map, o que deve acontecer e o que observar (ex.: rodar a cena com F6 ou o projeto com F5).
3. Se um script novo for autoload, lembre de registrá-lo em **Projeto > Configurações do Projeto > Globais**.

## Comandos úteis

- Rodar o projeto pelo terminal: `godot --path C:/ProjetoCoop3D` (ou F5 no editor).
- Validar o `project.godot` sem abrir a interface: `godot --headless --path C:/ProjetoCoop3D --editor --quit`.
- Neste repositório, o Git ignora `.godot/`, `*.translation`, `export/`, `builds/`, `Thumbs.db` e `.DS_Store`.

## Fluxos opcionais do estúdio (template em `.claude/`)

- `/balance-check` — balanceamento/economia (chefes, dano, custos); apoia-se nos agentes `economy-designer` e `systems-designer`.
- `/quick-design` — spec leve para ajustes de mecânica/tuning; `/playtest-report` — relatório de playtest.
- `/code-review` — revisão de arquitetura/GDScript (chama os agentes `godot-specialist` e `godot-gdscript-specialist`).
- `/bug-report` e `/bug-triage` — registro e triagem de bugs em `production/qa/`.
- Nada aqui altera as regras acima; em conflito, vale este CLAUDE.md.
