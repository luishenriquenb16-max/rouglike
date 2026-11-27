# Aether Crypt — Action-Roguelike PC com Multiplayer Cooperativo LAN

Jogo original *action-roguelike top-down* em pixel art desenvolvido em **Godot 4.7.2 (GDScript)** para Windows, com geração procedural de dungeons, combate em tempo real e **Multiplayer Cooperativo LAN (2 a 4 jogadores)** em arquitetura **Host-Authoritative** (`ENetMultiplayerPeer` + descoberta automática via UDP Broadcast).

## Conteúdo Implementado

- **6 Personagens Jogáveis Originais** (*Kael / Vanguard*, *Lyra / Deadeye*, *Orin / Arcanist*, *Vex / Phantom*, *Bram / Artificer*, *Sera / Aegis*), cada um com atributos próprios, arma inicial, passiva única, progressão de nível (1–5) e **2 habilidades ativas selecionáveis** (total de **12 habilidades** + pet aliado *Aether Pup*).
- **24 Armas em 10 Categorias** (*Pistolas, Rifles, Metralhadoras, Escopetas, Snipers, Energia, Mágicas, Explosivas, Corpo a Corpo e Especiais*) com recarga/energia, lasers com ricochete, melee cortador/defletor de projéteis, projéteis teleguiados, bumerangue, explosões e efeitos elementais.
- **3 Biomas Procedurais (9 Andares: 1-1 a 3-3)** com `TileMapLayer` 2.5D, **11 Inimigos com IA modular**, **3 Chefes Multi-Fase** (*Espectro Coroado*, *Capitão Encouraçado*, *Núcleo Arconte*), portas retráteis em combate, ondas com alerta visual, barris explosivos, espinhos, baús, lojas e salas especiais.
- **16 Buffs + 4 Sinergias Automáticas** (*Corte Fantasma*, *Prisma Elemental*, *Baluarte*, *Fonte Perpétua*), inspeção de buffs no Menu de Pausa e meta-progressão salva localmente (`user://save_profile.json`).
- **Multiplayer Cooperativo LAN (2–4 jogadores)** sem internet e sem servidor externo:
  - Descoberta automática na rede local (UDP `47777`/`47779`) + conexão manual por IP:Porta (UDP `47778`).
  - Simulação Host-Authoritative, HUD de aliados, ressurreição cooperativa (`Segurar E`), escalonamento de inimigos, tratamento seguro de desconexão de clientes e queda do Host.
- **Assets 100% Originais:** 277 spritesheets/ícones pixel art auditados (`assets/ASSET_INVENTORY.md`) + 35 efeitos sonoros e 5 trilhas musicais originais.

## Controles Padrão (Remapeáveis em Configurações)

| Ação | Tecla / Mouse | Gamepad |
| :--- | :---: | :---: |
| Movimentação | `W / A / S / D` | Analógico Esquerdo |
| Mira 360° | Mouse | Analógico Direito |
| Atacar / Disparar | `Botão Esquerdo` | `RB / R1` |
| Habilidade Especial | `Botão Direito` | `LB / L1` |
| Esquiva / Dash | `Espaço` | `A / Cross` |
| Alternar Arma | `Q` ou `Scroll` | `Y / Triangle` |
| Recarregar | `R` | `X / Square` |
| Interagir / Reviver Aliado | `E` | `B / Circle` |
| Expandir Minimapa | `Tab` | `Back / Select` |
| Pausar | `ESC` | `Start` |

## Como Jogar em Multiplayer LAN (2 a 4 PCs)

1. Conecte todos os computadores à mesma rede local (Wi-Fi ou cabo Ethernet — **não precisa de internet**).
2. No primeiro acesso, permita o aplicativo no **Firewall do Windows** para redes privadas (portas UDP `47777`, `47778` e `47779`).
3. No PC anfitrião, abra **Multiplayer LAN → Criar Sala LAN** e compartilhe o nome da sala ou o IP LAN exibido na tela.
4. Nos demais PCs, abra **Multiplayer LAN**: a sala aparecerá automaticamente na lista **Salas Encontradas na Rede Local** (ou digite o IP manualmente e clique em **Entrar**).
5. Cada jogador escolhe seu Herói e Habilidade e o Host clica em **Iniciar Partida LAN**.

## Executando Testes Automatizados

```powershell
& "C:\Users\Luis\Desktop\Godot_v4.7.2-stable_win64.exe" --headless --path "c:\Users\Luis\Desktop\jogo rogue" --script "res://tests/run_tests.gd"
```
