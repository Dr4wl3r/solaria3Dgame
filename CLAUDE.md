# ProjetoCoop3D

Jogo 3D co-op local para 2 jogadores, inspirado em Super Mario 3D World.
Godot 4 (4.8, Forward Plus, Jolt Physics). O editor está em português.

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
  enemies/            lógica de inimigos
  player/             lógica de jogadores
  puzzles/            lógica de puzzles
```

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

## Animações dos modelos `.glb` (preencher depois)

Os nomes reais das animações ainda não foram confirmados — **não invente nomes**. Ao importar cada `.glb`, abra-o em Arquivos > duplo clique e anote no `AnimationPlayer` os nomes exatos das animações, preenchendo a tabela abaixo.

| Modelo (.glb) | Pasta | Animações disponíveis (nomes exatos) | Observações |
|---------------|-------|--------------------------------------|-------------|
| _(a preencher)_ | `assets/models/characters/` |  |  |
| _(a preencher)_ | `assets/models/enemies/` |  |  |
| _(a preencher)_ | `assets/models/weapons/` |  |  |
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
