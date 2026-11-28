# Aether Crypt — Action-Roguelike PC com Multiplayer Cooperativo LAN

Jogo original *action-roguelike top-down* em pixel art desenvolvido em **Godot 4.7.2 (GDScript)** para Windows, com geração procedural de dungeons, combate tático de precisão e **Multiplayer Cooperativo LAN (2 a 4 jogadores)** em arquitetura **Host-Authoritative** (`ENetMultiplayerPeer` + descoberta automática via UDP Broadcast).

## Conteúdo Implementado

- **6 Personagens Jogáveis Originais** (*Kael / Vanguard*, *Lyra / Deadeye*, *Orin / Arcanist*, *Vex / Phantom*, *Bram / Artificer*, *Sera / Aegis*), em pixel art *chibi* 3/4 com **10 animações cada** (`idle`, `walk`, `run`, `attack`, `shoot`, `reload`, `skill`, `hurt`, `death`, `victory`), atributos próprios, arma inicial, passiva única, progressão de nível (1–5) e **2 habilidades ativas selecionáveis** (total de **12 habilidades** + pet aliado *Aether Pup*).
- **6 NPCs Originais Animados do Universo** (*Mercador Zafir*, *Ferreiro Vulkar*, *Sacerdotisa Celina*, *Oráculo Umbra*, *Comandante Thorne* e *Arquivista Lyss*), integrados ao Santuário e às salas especiais da dungeon com animações de `idle` e `interact` + aprimoramento de armas (`+1` a `+3`).
- **56 Armas Únicas em 7 Grandes Famílias / 10 Categorias Técnicas, 6 Raridades e 8 Elementos:**
  - Famílias: *Pistolas & Revólveres*, *Rifles & Precisão*, *Espingardas*, *Armas Pesadas & Energia*, *Armas Mágicas*, *Corpo a Corpo* e *Especiais & Experimentais*.
  - Raridades: *Comum*, *Incomum*, *Rara*, *Épica*, *Lendária* e *Mítica* — com filtro anti-duplicata nas ofertas de baús/lojas e Códice Completo no Santuário.
  - 8 Elementos & Reações Cruzadas: *Físico*, *Fogo*, *Gelo*, *Elétrico*, *Veneno*, *Arcano*, *Sombrio* e *Sagrado* (*Estilhaçar*, *Sobrecarga*, *Corrosão*, *Ruptura Arcana*, *Maldição Sombria* e *Expurgo Solar*).
  - 15 Mecânicas Exclusivas: ricochete em paredes e entre inimigos, perfuração, tiro carregado e modo duplo *slug*, feixe contínuo e arco elétrico, bombas adesivas com detonação retardada, divisão *cluster*, perseguição *homing*, vórtice gravitacional, campos arcanos estacionários, invocação de crânios espectrais, minas rúnicas de proximidade, anel 360°, rastros elementais, combos de 3 golpes e estilos distintos de armas brancas (sabre, adagas duplas, lança, chicote, machado pesado, foice ceifadora, lâmina giratória 360° e martelo sísmico).
- **Sistema de Hitboxes Anatômicas & Projéteis Varridos (Zero Tunneling):**
  - Separação entre colisor de pés (navegação) e *hurtbox* anatômica de combate (`CIRCLE`, `RECT`, `CAPSULE`) alinhada ao corpo visual real de cada criatura e chefe.
  - Colisão contínua por segmento varrido (`[prev_pos, next_pos]`) para projéteis ultrarrápidos sem atravessar alvos ou duplicar dano, mais **Modo Debug Visual de Hitboxes (`[F3]`)**.
- **5 Mundos Procedurais (15 Fases: `1-1` a `5-3` + Ciclo Abissal Pós-Campanha):**
  - Mundos: *Floresta Antiga* (`1-1` a `1-3`), *Cavernas Sombrias* (`2-1` a `2-3`), *Fortaleza Mecânica* (`3-1` a `3-3`), *Templo Arcano* (`4-1` a `4-3`) e *O Abismo* (`5-1` a `5-3`), mais *Loop Infinito* (`C1·1-1+`) e 4 dificuldades (*Normal*, *Veterano*, *Caos* e *Extremo*).
  - **Portões N/S/L/O matematicamente centralizados** nos corredores de 3 tiles (`48×16` horizontais e `16×48` verticais) e **12 tipos de sala** (`START`, `COMBAT`, `TREASURE`, `SHOP`, `REST`, `NPC`, `CHALLENGE`, `TRAP`, `SECRET`, `EVENT`, `PORTAL`, `BOSS`).
  - **20 Inimigos Táticos com IA de desvio/linha de visão + Campeões de Elite** e **5 Chefes Multi-Fase** (*Ente Primordial*, *Espectro Coroado*, *Capitão Encouraçado*, *Núcleo Arconte* e *Soberano do Abismo*).
- **Economia Estratégica Rebalanceada:** orçamento controlado de ouro por andar, escalonamento progressivo de preços por mundo, zero moedas em lacaios invocados (anti-farm) e comparação lado a lado de armas no chão.
- **Multiplayer Cooperativo LAN (2–4 jogadores)** sem internet e sem servidor externo:
  - Descoberta automática na rede local (UDP `47777`/`47779`) + conexão manual por IP:Porta (UDP `47778`).
  - Simulação Host-Authoritative sincronizando todas as 56 armas, invocações, minas, portões, elites, chefes dos 5 mundos, ressurreição cooperativa (`Segurar E`) e desconexão segura.
- **Assets 100% Originais:** 449 spritesheets, tilesets, ícones e placas de UI em pixel art auditados (`assets/ASSET_INVENTORY.md` + pranchas em `assets/catalog/`) + 35 efeitos sonoros e 7 trilhas musicais originais.

## Controles Padrão (Remapeáveis em Configurações)

| Ação | Tecla / Mouse | Gamepad |
| :--- | :---: | :---: |
| Movimentação | `W / A / S / D` | Analógico Esquerdo |
| Mira 360° | Mouse | Analógico Direito |
| Atacar / Disparar | `Botão Esquerdo` | `RB / R1` |
| Habilidade Especial | `Botão Direito` | `LB / L1` |
| Esquiva / Dash | `Espaço` | `A / Cross` |
| Alternar Arma | `Q` ou `Scroll` | `Y / Triangle` |
| Largar Arma Atual | `G` | — |
| Recarregar | `R` | `X / Square` |
| Interagir / Reviver Aliado | `E` | `B / Circle` |
| Expandir Minimapa | `Tab` | `Back / Select` |
| Modo Debug de Hitboxes | `F3` | — |
| Pausar / Inspetor de Arsenal | `ESC` | `Start` |

## Como Jogar em Multiplayer LAN (2 a 4 PCs)

1. Conecte todos os computadores à mesma rede local (Wi-Fi ou cabo Ethernet — **não precisa de internet**).
2. No primeiro acesso, permita o aplicativo no **Firewall do Windows** para redes privadas (portas UDP `47777`, `47778` e `47779`).
3. No PC anfitrião, abra **Multiplayer LAN → Criar Sala LAN** e compartilhe o nome da sala ou o IP LAN exibido na tela.
4. Nos demais PCs, abra **Multiplayer LAN**: a sala aparecerá automaticamente na lista **Salas Encontradas na Rede Local** (ou digite o IP manualmente e clique em **Entrar**).
5. Cada jogador escolhe seu Herói e Habilidade e o Host clica em **Iniciar Partida LAN**.

## Executando Testes Automatizados

```powershell
python "c:\Users\Luis\Desktop\jogo rogue\tools\audit_assets.py"
& "C:\Users\Luis\Desktop\Godot_v4.7.2-stable_win64.exe" --headless --path "c:\Users\Luis\Desktop\jogo rogue" "res://tests/run_tests.tscn"
```
