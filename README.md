# Honden no Desetsu

RPG top-down em pixel art desenvolvido na **Godot Engine 4** (GDScript).

Após o falecimento do seu avô, **Seiji Mikage** herdou o templo xintoísta de sua família, passado por gerações. No entanto, o santuário foi tomado por onis e yokais — e agora cabe a Seiji explorá-lo, fortalecer seus equipamentos e exorcizar os espíritos invasores para proteger o legado de seus ancestrais.

## Funcionalidades

- **Exploração Top-Down & Fases:** Progressão por múltiplas áreas do templo (Floresta, Escadas, Sandou, Tamagaki e Honden) com corrida, profundidade dinâmica (`Y-Sort`), colisões por camadas, baús de recompensa e câmera limitada às bordas do mapa.
- **Inimigos com Comportamentos Únicos:** Encontros no mapa com yokais variados do folclore japonês — incluindo inimigos que atravessam obstáculos (`Yuurei`), inimigos que param e esticam o pescoço com hitbox dinâmica (`Rokurokubi`) e batalhas contra chefes (`Tengu`).
- **Sistema de Batalha por Turnos:** Combate baseado em velocidade com fila de turnos, magias de dano, cura, buffs/debuffs, efeitos de status, fuga, recuperação pós-vitória e opções de checkpoint ao ser derrotado.
- **Lojas, Santuário & Progressão:**
  - **Loja de Moedas (Hifumi):** Compra e venda de consumíveis, aquisição de armas e armaduras e diálogos contextuais por fase.
  - **Santuário de Almas:** Desbloqueio de novas magias e aprimoramento de nível de equipamentos utilizando almas coletadas em batalha.
- **Inventário & Equipamentos:** Gerenciamento completo de consumíveis, slots de arma e armadura com escala de atributos por nível e seleção de até 4 magias equipadas.
- **Sistema de Save/Load & Checkpoints:** 3 slots de salvamento em JSON com captura de miniatura (*thumbnail*) da tela sem UI, registro de data/hora e checkpoints automáticos por fase.
- **Cutscenes & Áudio:** Introdução e encerramento com diálogos sequenciais, efeito de digitação (*typewriter*), ilustrações e BGM com introdução e loop contínuos.
- **Interface Retrô & Suporte Multiplataforma:** Menu principal com overlay de créditos, menu de pausa, configurações de áudio, navegação completa por teclado, mouse e controle (PlayStation, Xbox e Nintendo) e adaptação para build Web (`HTML5`).

## Controles

| Ação | Teclado | Controle (PS / Xbox / Nintendo) |
| :--- | :--- | :--- |
| **Mover** | `W A S D` / `Setas Direcionais` | `D-Pad` / `Analógico Esquerdo` |
| **Correr** | `Shift` / `Z` | `Cross (X)` / `A` / `B` |
| **Interagir / Avançar Diálogo** | `X` | `Circle (O)` / `B` / `A` |
| **Inventário** | `I` | `Triangle (△)` / `Y` / `X` |
| **Menu / Voltar / Pular Cutscene** | `ESC` | `Start` / `Menu` / `+` |

## Onde Jogar

Você consegue baixar e jogar o jogo na nossa página do [itch.io](https://anniell.itch.io/honden-no-desetsu).

## Tecnologias Utilizadas

- **Engine:** Godot 4.x
- **Linguagem:** GDScript
- **Arte:** Pixel Art (`Nearest` texture filtering)

## Como Executar

1. Clone este repositório:
   ```bash
   git clone https://github.com/MatheusOliveiraT/Honden-no-Densetsu.git
   ```
2. Abra a Godot Engine 4.
3. Clique em Importar e selecione o arquivo project.godot na pasta raiz do projeto.
4. Pressione F5 para iniciar o jogo.

## Créditos

* Programador Principal: Anniel
* Artista Principal: haru_wa
* Trilha Sonora (BGM):
   * [Megumi Ryu](https://megumi-ryu.itch.io/)
   * [HydroGene – High Quality 16-Bit Music](https://hydrogene.itch.io/high-quality-16-bit-music)
   * [PeriTune – Konohana](https://peritune.itch.io/konohana)
* Efeitos Sonoros (SFX):
   * [Helton Yan – Pixel Combat](https://heltonyan.itch.io/pixelcombat)
   * [SFBGames – ChipTone](https://sfbgames.itch.io/chiptone)
   * [Clutch Assets – 200 Free RPG Sounds](https://clutch-assets.itch.io/200-free-rpg-sounds)
   * [Kedamahaku – Retro RPG Sound Effects](https://kedamahaku.itch.io/retro-rpg-sound-effects)
* Fonte: [m5x7 por Daniel Linssen (Managore)](https://managore.itch.io/m5x7)
