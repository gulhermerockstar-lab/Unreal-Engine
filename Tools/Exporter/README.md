# Exportador

Compila o núcleo em C# do jogo original (só leitura) e grava tudo o que a versão Unreal usa. Precisa do SDK do .NET 8 ou mais novo, `git` e `ffmpeg` (só para a música).

```
bash Tools/Exporter/run.sh                     # tudo, com os 8 mapas de corrida
ABERTO=1 bash Tools/Exporter/run.sh            # mais o mundo livre ("mundo")
JOGO=/pasta/rally-car MAPAS=neve bash Tools/Exporter/run.sh fichas mapas
```

Sem `JOGO`, baixa o commit fixo do original em `.cache/`. Cada mapa roda em um processo, porque o núcleo original usa listas estáticas.
`MAPAS` também decide quais mapas ficam com `Exported` verdadeiro em `maps.json`: ao trocar a lista, exporte `fichas` de novo.

## O que sai

| Saída | Conteúdo |
|---|---|
| `SourceArt/Meshes/**.rmsh` | Malhas em centímetros e eixos da Unreal. `_Lod` e `_Lod2` (ou `BodyLod`, `WheelLLod`) viram níveis de detalhe da malha de mesmo nome |
| `SourceArt/Audio/*.wav` | Sons sintetizados. Os que começam em `L_` tocam em laço; `L_Musica_*` são as músicas |
| `SourceArt/Textures/*` | Fotos do original (`Ceu_<hora>` são os céus) e as texturas geradas por código |
| `SourceArt/Gabaritos/*.json` | Respostas do código original, para `Tests/test_migracao.cpp` |
| `Content/Data/cars.json`, `maps.json` | Fichas; campos de `CarSpec.h` e `MapInfo.h` |
| `Content/Data/tracks/*.rtrk` | Estrada, pisos e traçado ideal; lido por `Track.h` |
| `Content/Data/worlds/*.json` | Cenário; lido por `LoadWorld` em `Json.h` |

## `worlds/<mapa>.json`

Metros, eixos do original (Y para cima), ângulos em graus.

- `pieces`: `mesh` (relativo a `/Game/Gerado`), `kind`, `center`, `radius`, `range` (até onde o original desenhava; 0 = sempre) e, nas estradas, `floor` (piso). Os vértices já estão no lugar: o componente fica na origem.
- `plants`: por modelo, `tree` e `items` com sete números por planta: posição, escala, guinada.
- `solids`: caixas firmes, sete números cada: centro, tamanho, guinada. Terreno, estrada, prédios e pedras colidem pela própria malha; árvores, pela cápsula do asset.
- `breakables`: na malha `pieces[piece]`, os vértices deste objeto têm `uv1.x = id`. `how`: 0 voa, 1 estilhaça, 2 tomba, 3 empurra. `model` é a forma solta, para os destroços.
- `lamps`: oito números por luz: posição, cor, raio, força.
