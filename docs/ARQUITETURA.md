# Arquitetura do Rally Unreal

Alvo: **Unreal Engine 5.7**, Android ARM64, Vulkan (renderizador Mobile), C++ sem Blueprints.

## Camadas

| Pasta | O que é | Depende da Unreal? |
|---|---|---|
| `Source/RallyCore/Rally/*.h` | Regras do jogo em C++ puro (namespace `rally`, só cabeçalhos) | Não: compila e é testado com clang/gcc |
| `Source/RallyUnreal` | Jogo: carro Chaos, corrida, cenário, interface, som | Sim |
| `Source/RallyEditor` | Comandinho `-run=RallyContent`: transforma `SourceArt/` em `/Game/Gerado/*` | Sim (só no editor) |
| `Tools/Exporter` | Programa .NET que roda o código do jogo original e escreve `SourceArt/` e `Content/Data/` | Não |
| `Tests` | Testes do núcleo e dos arquivos exportados | Não |

O jogo original (`gulhermerockstar-lab/rally-car`) é só lido, sempre no commit
`c079545517821d303dd2934f044578aa9ccbf1ed`. Nada é escrito nele.

## Fluxo de conteúdo

1. `Tools/Exporter/run.sh` -> `SourceArt/` (malhas `.rmsh`, `.wav`, imagens) e `Content/Data/` (`cars.json`, `maps.json`, `tracks/*.rtrk`). Nenhuma das duas vai para o git: são geradas.
2. `UnrealEditor-Cmd RallyUnreal.uproject -run=RallyContent` -> `/Game/Gerado/**` (também fora do git).
3. `RunUAT BuildCookRun` -> APK. `Content/Data` entra pelo `DirectoriesToAlwaysStageAsUFS`; `/Game/Gerado` pelo `DirectoriesToAlwaysCook`.

Mapa inicial: `/Engine/Maps/Entry` com `ARallyGameMode`; todo o cenário nasce em tempo de execução (`ARallyWorld`).

## Coordenadas

- Núcleo e `Content/Data`: as do jogo original. Metros, Y para cima, Z para a frente, X para a direita (mão esquerda).
- Unreal e `.rmsh`: centímetros, X frente, Y direita, Z para cima. `UE = (z, x, y) * 100`. A ordem dos triângulos é invertida
  (Unity horário, Unreal anti-horário). Guinada: mesma (Unity yaw em torno de Y = Unreal yaw em torno de Z, em graus).
- Conversões só por `RallyUnits.h` (`ToUE`, `FromUE`).

## Formato `.rmsh` (little-endian)

```
char[4] "RMSH"; u32 versao=1; u32 nVert; u32 nIdx; u32 nSecoes
vertice[nVert]: f32 pos[3] (cm, eixos UE); f32 normal[3]; f32 uv0[2]; f32 uv1[2]; u8 rgba[4]   (linear)
u32 idx[nIdx]
secao[nSecoes]: u32 primeiroIndice; u32 nIndices; char[32] material
```

Nos carros: cor = a original; `uv0` = (quanto recebe a pintura, código do material: 0 pintura, 1 vidro, 2 borracha, 3 metal,
4 farol, 5 lanterna, 6 tecido, 7 grade, 8 capota).
Nomes de material: `Carro`, `Vidro`, `Chao`, `Estrada`, `Planta`, `Rocha`, `Objeto`, `Predio`, `Agua`, `Montanha`.

## Nomes dos arquivos e dos assets

| SourceArt | Asset |
|---|---|
| `Meshes/Cars/<chave>_Body.rmsh`, `<chave>_BodyLod.rmsh`, `<chave>_WheelL.rmsh`, `<chave>_WheelR.rmsh`, `<chave>_Interior.rmsh`, `<chave>_SteeringWheel.rmsh` | `/Game/Gerado/Cars/SM_<nome>` |
| `Meshes/Maps/<mapa>/T_<x>_<z>_Ground|Props|City|Rocks.rmsh`, `R_<estrada>_<pedaco>.rmsh`, `Water_<n>.rmsh`, `Mountains.rmsh` | `/Game/Gerado/Maps/<mapa>/SM_<nome>` |
| `Meshes/Plants/<mapa>_<variante>.rmsh` e `_Lod.rmsh` | `/Game/Gerado/Plants/SM_<nome>` |
| `Audio/*.wav` | `/Game/Gerado/Audio/<nome>` |
| `Textures/*` | `/Game/Gerado/Textures/<nome>` |
| materiais criados por código | `/Game/Gerado/Materials/M_<material>` |

`Content/Data/worlds/<mapa>.json`: lista das malhas do mapa, plantas instanciadas (posição, escala, guinada, variante), sólidos e quebráveis.

## Donos

1 migração e som · 2 física, IA, corrida · 3 gráficos, cenário, clima · 4 interface, perfil, Android · 5 build, testes, publicação.
As APIs públicas entre eles estão nos cabeçalhos de `Source/RallyUnreal/Public`; quem precisar mudar uma assinatura avisa.

## Cabeçalhos do núcleo e seus donos

| Arquivo | Dono | Conteúdo mínimo usado pelos outros |
|---|---|---|
| `CarSpec.h` | 1 | `struct CarSpec` com os campos de `CarSpec.cs` (mesmos nomes; cores e vetores em `Vec3`), `Key/Name/Kind/Summary/Price`, `TopSpeedKmh()`, `Horsepower()`, `DriverEye()`, `BonnetEye()` |
| `MapInfo.h` | 1 | `struct MapInfo`: `Key, Name, Summary, Price, Laps, Reward, Explore, Snows, Checkpoints` e cores/clima usados no ambiente |
| `Track.h` | 1 | `class Track`: `Length()`, `At(d)` -> `Sample{Position,Forward,Right,Curvature}`, `Project(x,z,d&,lat&,h&)`, `SurfaceAt(d,lat,x,z)`, `Checkpoints()`, `LineOffset(d)`, `LineSpeed(d)`, `HalfWidth()`, `static bool Read(const uint8_t*, size_t, Track&, std::string& erro)` |
| `Json.h` | 1 | leitor JSON mínimo, `LoadCars`, `LoadMaps` |
| `RmshFile.h` | 1 | leitor de `.rmsh` |
| `EngineMix.h` | 1 | pesos das camadas do motor |
| `Drivetrain.h`, `Tyre.h`, `Damage.h`, `AiDriver.h`, `RaceProgress.h`, `DriftScore.h`, `Draft.h` | 2 | portados de `Nucleo/` e de `CarController.cs`. `Damage`: `Health, Overheat, Bent(i), Tyre(i), Wrecked, Hit(...)`. `Tyre.h`: `Grip(Surface, chuva)`, `TyreSet` (calor, desgaste) |
| `Climate.h` | 3 | `class Climate`: tipo, chuva, molhado, poças, neblina, neve, hora, noite; `Step(dt)` |
| `Quality.h` | 3 | tabela dos 4 níveis e decisão automática |
| `CarLook.h`, `CarParts.h`, `ProfileData.h`, `SaveFile.h` | 4 | visual, peças, economia, prêmios, recordes, formato do save |
| `TouchLayout.h` | 4 | posição e leitura dos controles de toque |
