# Solária — Pivot: Action-RPG de Fases Co-op

**Status:** proposta (aguarda aprovação) · **Data:** 2026-12-28
**Referências:** `docs/HISTORIA.md` (cânone), `CLAUDE.md` (convenções). Sem GDD em `docs/` — este documento passa a ser a referência do pivot.
**Resumo:** Solária deixa de mirar mundo aberto e passa a ser um Action-RPG de fases co-op local (Minecraft Dungeons / Castle Crashers), com toques leves de puzzle (caixas, Prismas, Levitação). Meta: jogo curto, polido e terminável em dupla.

---

## 1. Pitch e história (5 linhas)

1. O Coração de Solária se partiu em 6 facetas; o reino virou 6 Reinos, cada um sob o estandarte de uma cor.
2. Bram e Lyra — dois forasteiros que se cruzam na estrada — decidem devolver a luz, Reino por Reino.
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

**Hub (Acampamento) → Fase (5–8 min) → Chefe do Reino → próximo Reino.**

- **Hub:** Checkpoint central, Mercador/Forja e Portal. Volta-se a ele ao vencer um chefe ou ao falhar numa fase.
- **Fase:** 3 áreas ligadas por portões que trancam ao entrar e abrem ao zerar a onda (ou resolver o puzzle). Checkpoint por área. Duração-alvo: 5–8 min.
- **Chefe:** arena única, 2 padrões e fase 2. Vitória = Cristal do Reino + moedas + Portal de volta ao Hub e libera o Reino seguinte.
- **Falha:** se os dois caírem, volta ao Checkpoint da área atual mantendo moedas/Estilhaços já pegos. Sem vidas, sem punição pesada.

## 3. Papel real das mecânicas atuais

| Mecânica | Papel no RPG de Fases | Decisão |
|---|---|---|
| Bram (P1) | Tanque/melee: machado (`F`) e Pisada Pesada (`G`, quebra caixas e atordoa em área) | **Fica** (Mergulho aéreo adiado) |
| Lyra (P2) | Dano à distância com orbe + lock-on; Coroa de Cristais (`L`) protege a dupla nas ondas | **Fica** |
| Linki / Modo Solo / Totens / Chuva de Raios | Permite testar em solo no F5, mas não é frente nova | **Congelado** para novas features até depois do M4; **não remover** do código existente |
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

## 4. Planta da Fase 1 — "Portões das Ruínas" (Reino 1 — Campos do Alvor)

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

## 5. Roteiro de produção (4 marcos)

| Marco | Entrega | Pronto quando |
|---|---|---|
| **M1 — Hub + Loja** | Acampamento jogável em dupla; Checkpoint persiste moedas, poções e `nivel_arma` no `GameState`; Mercador vende poção e nível de arma; Portal lista os Reinos (só o 1 liberado) | Dá para comprar, salvar e voltar ao jogo pelo Portal |
| **M2 — Fase 1 completa** | "Portões das Ruínas" do início ao portal: 3 áreas, 3 ondas, 2 portões trancados, puzzle da caixa, 2 baús, Estilhaços X/4, Checkpoint por área | Dupla joga ~6 min sem travar, morre e volta ao Checkpoint certo |
| **M3 — Chefe do Reino 1** | Arena do Colosso de Musgo: 2 padrões + fase 2; vitória dá o Cristal de Esmeralda, paga moedas e libera o estandarte verde no Hub | Reino 1 tem começo, meio e fim |
| **M4 — Polimento + Reino 2** | Juice (hit-stop, flash, câmera), balanceamento e áudio no Reino 1; Forjas de Cinza (1 fase + 1 chefe) montada reutilizando o esqueleto da Fase 1 | Prova que os 6 Reinos escalam só trocando tema e chefe |

**Fora de escopo até depois do M4:** mundo aberto/ilhas contínuas, 3 Prismas por fase, Cristal da Ilha como coleta, Pulso de Solária, Núcleo do Guardião, árvore de talentos, Fantasma co-op, mais de 2 Reinos.

**Congelados até depois do M4 (não remover do código — permite testar em solo no F5):** Modo Solo/Linki, Totens de Solária e Chuva de Raios de Cristais.
