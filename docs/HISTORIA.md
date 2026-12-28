# ProjetoCoop3D — Cânone da História

## O Reino de Solária

O Reino de Solária era mantido unido pelo **Coração de Solária**, uma relíquia com **6 facetas**, cada uma ligada a uma das seis ilhas do reino. Após a **explosão do Coração de Solária**, as facetas se separaram, o reino se dividiu e cada ilha ficou à deriva com seu próprio cristal.

## Dois modos de campanha (as mesmas fases)

- **Modo Co-op (2 jogadores):** **Bram** (`Barbarian.glb` + `axe_2handed.gltf`, P1) e **Lyra** (`Mage.glb` + `staff.gltf`, P2) — dois desconhecidos que precisam cooperar para atravessar as ilhas e reunir os cristais.
- **Modo Solo (1 jogador — personagem exclusivo):** **Linki** (`Knight.glb` + `sword_1handed.gltf`), o **Guardião das Fronteiras**. Espadachim ágil, luta com um **corte rápido de espada** e chama a **Chuva de Raios de Cristais** — marca no chão um selo rúnico dourado e discreto com a **Tríade** (três pequenos triângulos em pirâmide: dois na base, um no topo) e faz cair três raios de cristal ciano-dourados sobre os vértices. Percorre a **"Rota do Guardião"** invocando os **Totens de Solária** — marcos de pedra e cristal azul-ciano que os antigos patrulheiros do reino fincavam pelo caminho para marcar passagens, sustentar mecanismos pesados e guardar a luz do Coração. São eles que permitem ao Linki resolver sozinho os puzzles coop (peso sobre botões de pressão, eco de golpes e a proteção da Coroa de Cristais). Enxerga a história pelo próprio ponto de vista e cruza pistas deixadas por Bram, Lyra e Vaelen.

## Elenco (modelos KayKit)

| Personagem | Modelo | Papel |
|---|---|---|
| Bram | `Barbarian.glb` | Herói do Co-op (P1), golpe pesado e Pisada Pesada |
| Lyra | `Mage.glb` | Heroína do Co-op (P2), orbe mágico e Coroa de Cristais |
| Linki | `Knight.glb` | Exclusivo do Modo Solo, o Guardião das Fronteiras (Corte Ágil de Espada, Chuva de Raios de Cristais e Totens de Solária) |
| Vaelen | `Rogue_Hooded.glb` | Antagonista trágico: partiu o Coração para impedir que ele drenasse as outras ilhas |
| Alden | `Knight.glb` | Personagem desbloqueável na Ilha 5 |
| Mira | `Rogue.glb` | NPC guia dos Prismas e do pós-jogo |

### Identidade de combate

- **Bram (força e terra):** machadada pesada e **Pisada Pesada** (`G`), que crava o pé e **racha o chão** sob o impacto; no ar, o **Mergulho com Machado** (`F`) desce de cima para baixo e também racha o piso ao pousar. As rachaduras (pedra/terra escura) são a assinatura visual dele.
- **Lyra (magia, cristal e proteção):** orbe mágico e **Coroa de Cristais** (`L`). Ela finca o cajado no chão e ergue um círculo rúnico discreto cercado por cristais azul-ciano e violeta que orbitam, com poeira mágica subindo — um santuário temporário que protege os aliados dentro do raio, desfaz projéteis inimigos e afasta invasores, **sem rachar o chão**.
- **Linki (guardião das fronteiras):** **Corte Ágil de Espada** (`Clique Esq.`/`J` — combo de até 3 cortes rápidos com arco luminoso), **Chuva de Raios de Cristais** (`Clique Dir.`/`K` — selo rúnico dourado e discreto da Tríade, 3 raios finos ciano-dourados com fragmentos de cristal e impacto convergente no centro) e os **Totens de Solária** (`E`).

## Estrutura de cada ilha

Cada ilha tem **4 fases principais + 1 fase Desafio (opcional) + 1 fase de Boss**.

Colecionáveis e eventos:

- **Cristal da Ilha** — no fim de cada fase (estilo Semente Fenomenal do Mario Wonder): obtê-lo conclui a fase.
- **3 Prismas Secretos** (Fragmentos Menores) por fase — colecionáveis opcionais de exploração.
- **Núcleo do Guardião** — obtido ao derrotar o Boss da ilha.
- **Pulso de Solária** — evento surpresa que ocorre durante as fases.

### Prismas Secretos (6 cortes, um por faceta)

Cada Prisma é um fragmento do Coração de Solária com **corte, paleta, metal e ornamento próprios** da sua ilha (dados em `CrystalVisual.FACETAS`, `scripts/puzzles/crystal_visual.gd`):

| Faceta | Ilha | Corte | Cristal / brilho | Metal | Ornamento |
|---|---|---|---|---|---|
| 0 | Campos do Alvor | corte esmeralda chanfrado com coroa | verde-esmeralda / menta | ouro | aro inclinado giratório |
| 1 | Forjas de Cinza | adaga / lâmina solar | brasa laranja / âmbar | cobre | brasas orbitando |
| 2 | Arquipélago dos Ventos | espira hexagonal retorcida | azul-safira / ciano | prata | dois anéis de vento |
| 3 | Selva da Bruma | aglomerado de 3 pontas | violeta profundo / lilás | bronze | fragmentos orbitando |
| 4 | Picos de Geada | losango multifacetado com halo geométrico | azul-gelo / gelo claro | platina | halo hexagonal duplo |
| 5 | Coroa de Solária | cristal duplo / estrela solar | dourado profundo / ouro | ouro solar | mini-estrelas + anel |

## As 6 ilhas

| # | Ilha | Cristal | Cor | Boss |
|---|---|---|---|---|
| 1 | Campos do Alvor | Cristal de Esmeralda | verde | Colosso de Musgo |
| 2 | Forjas de Cinza | Cristal de Brasa | laranja | Autômato do Cadinho |
| 3 | Arquipélago dos Ventos | Cristal de Brisa | azul-ciano | Tempestária |
| 4 | Selva da Bruma | Cristal de Eco | roxo | Tecelão da Neblina |
| 5 | Picos de Geada | Cristal de Geada | branco / azul-gelo | Monarca Glacial |
| 6 | Coroa de Solária | Cristal Solar | dourado | Vaelen + Soláris Instável |
