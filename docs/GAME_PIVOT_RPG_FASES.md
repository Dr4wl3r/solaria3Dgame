# Solária — Pivot: Action-RPG de Fases (Solo-first com Co-op opcional)

**Status:** aprovado e em implementação · **Atualizado em:** 2026-12-28
**Referências:** `docs/HISTORIA.md` (cânone), `CLAUDE.md` (convenções). Sem GDD em `docs/` — este documento passa a ser a referência do pivot.
**Resumo:** Solária deixa de mirar mundo aberto e passa a ser um Action-RPG de fases, **Solo-first com Co-op local opcional** (Minecraft Dungeons / Castle Crashers), com toques leves de puzzle (caixas, Prismas, Levitação) e menu/UI de alto contraste estilo **Absolum**. **Bram, Lyra e Linki são selecionáveis nos dois modos.** Meta: jogo curto, polido e terminável em dupla.

---

## 1. Pitch e história (5 linhas)

1. O Coração de Solária se partiu em 6 facetas; o reino virou 6 Reinos, cada um sob o estandarte de uma cor.
2. Bram, Lyra e Linki — heróis ligados aos antigos patrulheiros do reino — decidem devolver a luz, Reino por Reino.
3. Cada Reino é um capítulo fechado: uma fase curta (3 áreas, 1 puzzle, 1 chefe no fim).
4. Vaelen é a sombra que ecoa em cada capítulo, mas só é enfrentado no sexto.
5. Vencer o chefe devolve a cor do estandarte ao Hub e abre o portal para o próximo Reino.

| # | Reino (capítulo) | Estandarte (modelo em `assets/props/gltf/`) | Cristal | Chefe |
|---|---|---|---|---|
| 1 | Campos do Alvor | verde — `banner_patternA_green.gltf` | Esmeralda | Colosso de Musgo |
| 2 | Forjas de Cinza | vermelho — `banner_patternA_red.gltf` | Brasa | Autômato do Cadinho |
| 3 | Arquipélago dos Ventos | azul — `banner_patternA_blue.gltf` | Brisa | Tempestária |
| 4 | Selva da Bruma | marrom — `banner_patternA_brown.gltf` (o pack não tem roxo; bronze combina com o Prisma da Selva) | Eco | Tecelão da Neblina |
| 5 | Picos de Geada | branco — `banner_patternA_white.gltf` | Geada | Monarca Glacial |
| 6 | Coroa de Solária | amarelo — `banner_patternA_yellow.gltf` | Solar | Vaelen |

## 2. Loop principal

**Título → (Solo | Co-op, escolhendo herói(s)) → Hub (Acampamento) → Fase (5–8 min) → Chefe do Reino → próximo Reino.**

- **Título (estilo Absolum):** palco 3D em tempo real com os 3 heróis à direita; menu só em texto à esquerda (`Continuar`, `Jogar Solo`, `Jogar Co-op`, `Opções`, `Sair`). **Continuar** só aparece se existir `user://solaria_save.json`.
- **Seleção de herói:** Solo escolhe 1 entre Bram, Lyra e Linki; Co-op escolhe para P1 e P2 (heróis únicos na dupla — escolher o do parceiro troca as vagas). `[Esc]` volta ao menu.
- **Hub:** Checkpoint central, Mercador/Forja e Portal. Volta-se a ele ao vencer um chefe ou ao falhar numa fase.
- **Fase:** 3 áreas ligadas por portões que trancam ao entrar e abrem ao zerar a onda (ou resolver o puzzle). Checkpoint por área. Duração-alvo: 5–8 min.
- **Chefe:** arena única, 2 padrões e fase 2. Vitória = Cristal do Reino + moedas + Portal de volta ao Hub e libera o Reino seguinte.
- **Falha:** se o herói do Solo cair (ou os dois no Co-op), volta ao Checkpoint da área atual mantendo moedas/Estilhaços já pegos. Sem vidas, sem punição pesada.

## 3. Heróis × vaga de controle

**Modo:** Solo-first com Co-op local opcional; **os 3 heróis (Bram, Lyra, Linki) são selecionáveis em ambos os modos**. O herói (`character_id`) é independente da vaga de controle (`control_slot`: 1 → `p1_*`, 2 → `p2_*`). Definições em `scripts/core/hero_catalog.gd`; seleção persistida em `GameState.p1_hero` / `p2_hero` (save `user://solaria_save.json`).

| Herói | Papel no RPG de Fases | Habilidades (vaga P1; vaga P2 troca F→K, G→L, E→J) | No Solo |
|---|---|---|---|
| **Bram** | Tanque/melee: machado e Pisada Pesada (quebra caixas e atordoa em área) | Golpe Pesado (`F`/`K`), Pisada Pesada (`G`/`L`), Dash (`Shift/C` · `O /`) | Jogável (P1) |
| **Lyra** | Dano à distância com orbe + lock-on; Coroa de Cristais protege quem estiver no raio | Orbe Mágico (`F`/`K`, segurar = mirar), Coroa de Cristais (`G`/`L`), Levitação (`E`/`J` + `R/T` · `I/U`) | Jogável (P1) |
| **Linki** | Espadachim ágil: Corte Ágil, Chuva de Raios de Cristais e Totens de Solária | Corte (`Clique/F` · `K`), Chuva (`Dir./G` · `L`), Totem (`E`/`J`), Dash | Jogável (P1, usa o mouse) |

- **Mouse é da vaga 1:** `P1 Linki` ataca com Clique Esq./`F` e mira a Chuva com Clique Dir./`G`. `P2 Linki` no Co-op não usa mouse: ataca com `K` e mira com `L` pela direção do personagem (sem roubar o mouse do P1).
- **Duplicata no Co-op:** bloqueada — cada herói é único na dupla; escolher o herói do parceiro troca as vagas automaticamente.

## 4. Papel real das mecânicas atuais

| Mecânica | Papel no RPG de Fases | Decisão |
|---|---|---|
| Bram | Tanque/melee: machado (`F`/`K`) e Pisada Pesada (`G`/`L`, quebra caixas e atordoa em área) | **Fica** (Mergulho aéreo adiado) |
| Lyra | Dano à distância com orbe + lock-on; Coroa de Cristais protege a dupla nas ondas | **Fica** |
| Linki / Totens / Chuva de Raios | Herói jogável nos dois modos: Corte Ágil de Espada, Chuva de Raios de Cristais e Totens de Solária | **Fica** (deixou de ser congelado) |
| Coins (substitui "Lascas de Sol") | Moeda única oficial, usada só no Mercador/Forja | **Fica só `Coins`**; cortar a outra moeda |
| Poções `[Q]/[P]` | Cura individual comprada no Mercador (máx. 2 por jogador) | **Fica** |
| Estilhaços `X/4` | Colecionável da fase: 4 por fase (3 no caminho + 1 no baú secreto); 4/4 dá moedas extras | **Fica** |
| Prismas | **1 Prisma Secreto por fase**, no baú secreto, com o visual de `CrystalVisual` | **Fica reduzido**; cortar "3 por fase" e os 6 cortes como meta |
| nivel_arma | Nv 1–3, **+25% de dano por nível** (`1.0 / 1.25 / 1.5`), pago na Forja | **Fica simplificado** (sem talentos) |
| Baús `[F]` | 2 por fase: normal (moedas + poção) e secreto (Prisma + Estilhaço) | **Fica** |
| Checkpoint | 1 por área + Hub; salva no `GameState` | **Fica** |
| Levitação | Só no puzzle que pedir (ex.: alcançar o baú secreto) | **Fica como tempero** |
| Cristal da Ilha | Fim de fase agora é o Portal; o Cristal vira ícone de chefe vencido | **Cortado como coleta** |
| Pulso de Solária, Núcleo do Guardião, Fantasma co-op | — | **Cortados/adiados** |

## 5. Direção visual de menu/UI (estilo Absolum)

- **Alto contraste e composição limpa:** fundo azul-noite/obsidiana quase preto com um gradiente quente âmbar/dourado (ou carmesim sutil) nascendo atrás da silhueta dos heróis; ZERO caixas, molduras ou botões poluídos.
- **Tela de Título:** palco 3D em tempo real (não usa mais a arena de teste ao fundo) com **Bram, Lyra e Linki** em planos/alturas diferentes à direita, poses idle vivas e *rim light* dourada/azul fria destacando as silhuetas. À esquerda, o logotipo tipográfico **SOLÁRIA** com uma estrela/brilho solar dourado desenhado em código atravessando o `O`, e o menu **só em texto**, alinhado à esquerda, com marcador de losango dourado `◆` na opção ativa (mouse, setas/W/S e Enter):
  - `Continuar` (só com save; mostra modo/heróis salvos ao lado)
  - `Jogar Solo`
  - `Jogar Co-op`
  - `Opções` (apenas Som/Mudo `[M]` e Tela Cheia)
  - `Sair`
- **Dica de navegação discreta** no canto inferior direito (`↑↓ Navegar · Enter Confirmar`).
- **Seleção de personagens** na mesma estética: os 3 nomes/ícones limpos à esquerda; o herói em foco **avança para o spotlight 3D à direita** com a *rim light* da cor dele. Mostra só o essencial: uma frase de papel, 3 ícones de habilidade e `Iniciar`. No Co-op, P1 e P2 escolhem em fileiras separadas com badge de cor e controles resumidos. `[Esc]` volta ao menu.
- **HUD de jogo:** no Solo, apenas 1 fileira de corações e 3 slots de habilidade com os nomes/teclas exatos do herói escolhido; no Co-op, os dois conjuntos compactos e com margem inferior folgada.

## 6. Pilares de combate (estilo Absolum — direção registrada, a implementar após M1–M3)

1. **Combo de 3 golpes:** o ataque básico encadeia até 3 golpes com ritmo próprio (o Corte do Linki já alterna lados; os 3 heróis ganham o combo completo, com cancelamento na esquiva).
2. **Esquiva Perfeita:** a esquiva tem uma janela curta no início que anula o dano e dispara um contra-ataque/abertura para o especial.
3. **Especial por agressão:** a carga do especial sobe ao acertar e ao esquivar com perfeição, além da recarga por tempo — recompensa quem joga agressivo.
4. **Bênçãos pós-onda:** ao zerar cada onda, o jogador escolhe 1 bênção curta e imediata (ex.: +dano, +coração, −recarga) para a sequência da fase.

> Status: apenas direção de design registrada; nenhum destes pilares está implementado ainda (entram depois de M1–M3, junto do polimento do M4). A **Forja (Nv 1–3, +25% de dano por nível: `1.0 / 1.25 / 1.5`)** já tem efeito real no dano via `GameState.get_multiplicador_dano()` (usado pelo golpe corpo a corpo, pelo Orbe e pela Coroa de Cristais).

## 7. Planta da Fase 1 — "Portões das Ruínas" (Reino 1 — Campos do Alvor)

```
        ┌──────────────── ACAMPAMENTO (entrada/saída) ────────────────┐
        │  banner_triple_green   [MERCADOR: table_long_decorated_A,   │
        │  barrel_large, crate]   [CHECKPOINT]   [PORTAL → Hub]       │
        └────────────────────────── porta aberta ─────────────────────┘
                                        ▼
┌──── ÁREA 1 · PÁTIO DOS PORTÕES (12×8) ─────────────────────────────┐
│  wall + pillar nas laterais · banner_green                          │
│  ONDA 1 (3 inimigos melee) → zerou, libera o baú NORMAL [F]         │
│  estilhaço 1 atrás de pillar_decorated · barrel_small_stack decoram │
└──────────── [PORTÃO A — wall_gated, tranca até ONDA 1 = 0] ────────┘
                                        ▼
┌──── ÁREA 2 · PÁTIO DOS BARRIS (12×10) ─────────────────────────────┐
│  ONDA 2 (2 melee + 1 à distância) · estandarte verde na parede      │
│  PUZZLE: empurrar box_large sobre o botão (pressionado eleva/abre)  │
│  → abre wall_gated lateral → corredor curto → BAÚ SECRETO [F]       │
│    (chest_gold: Prisma Secreto + estilhaço 4)                       │
│  estilhaços 2 e 3: nos cantos, 1 exige Levitação/Lyra              │
└──────────── [PORTÃO B — wall_gated, tranca até ONDA 2 = 0] ────────┘
                                        ▼
┌──── ÁREA 3 · SALÃO DO PORTAL (14×10) ──────────────────────────────┐
│  ONDA 3 (4 inimigos, mini-onda final) · 2 pillar_decorated          │
│  torch_lit + torch_mounted · banner_patternA_green                  │
│  SAÍDA: wall_arched com portal → Arena do Chefe (Reino 1)          │
│  (portal só ativa com ONDA 3 = 0)                                  │
└───────────────────────────────────────────────────────────────────┘
```

Bruto reaproveitado do pack (`assets/props/gltf/`): `floor_tile_large`, `wall`, `wall_doorway`, `wall_arched`, `wall_gated`, `pillar`, `pillar_decorated`, `column`, `barrel_large`, `barrel_small_stack`, `chest`, `chest_gold`, `box_large`, `crates_stacked`, `table_long_decorated_A`, `banner_*_green`, `torch_lit`, `torch_mounted`.

## 8. Roteiro de produção (4 marcos)

| Marco | Entrega | Pronto quando |
|---|---|---|
| **M1 — Hub + Loja** | Acampamento jogável em dupla; Checkpoint persiste moedas, poções e `nivel_arma` no `GameState`; Mercador vende poção e nível de arma; Portal lista os Reinos (só o 1 liberado) | Dá para comprar, salvar e voltar ao jogo pelo Portal |
| **M2 — Fase 1 completa** | "Portões das Ruínas" do início ao portal: 3 áreas, 3 ondas, 2 portões trancados, puzzle da caixa, 2 baús, Estilhaços X/4, Checkpoint por área | Dupla joga ~6 min sem travar, morre e volta ao Checkpoint certo |
| **M3 — Chefe do Reino 1** | Arena do Colosso de Musgo: 2 padrões + fase 2; vitória dá o Cristal de Esmeralda, paga moedas e libera o estandarte verde no Hub | Reino 1 tem começo, meio e fim |
| **M4 — Polimento + Reino 2** | Juice (hit-stop, flash, câmera), balanceamento, áudio e os 4 pilares de combate no Reino 1; Forjas de Cinza (1 fase + 1 chefe) montada reutilizando o esqueleto da Fase 1 | Prova que os 6 Reinos escalam só trocando tema e chefe |

**Fora de escopo até depois do M4:** mundo aberto/ilhas contínuas, 3 Prismas por fase, Cristal da Ilha como coleta, Pulso de Solária, Núcleo do Guardião, árvore de talentos, Fantasma co-op, mais de 2 Reinos.
