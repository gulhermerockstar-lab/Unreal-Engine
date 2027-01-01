#pragma once
// Ficha de um mapa para menus, corrida, ceu e materiais. Os valores vem de Content/Data/maps.json.
#include "Rally/Types.h"

namespace rally
{
struct Rgb { float r = 0.f, g = 0.f, b = 0.f, a = 1.f; };

/// Onde aparece o segundo chao (cor do vertice A < 1).
enum class GroundBlendKind : uint8_t { None, Shore, Slope, Patches, Town };
/// Especie das arvores. Em /Game/Gerado/Textures: Dry, Round e Maple usam Folhas; as outras, Galho.
enum class TreeKind : uint8_t { SnowPine, GreenPine, Dry, Round, Palm, Cactus, Maple };

struct MapInfo
{
    std::string Key, Name, Summary;
    int Price = 0, Laps = 2, Checkpoints = 6;
    float Reward = 1.f;
    float Length = 0.f;     // metros de uma volta
    bool Explore = false;   // mundo aberto: so passeio
    bool Exported = true;   // falso quando as malhas dele nao foram geradas nesta exportacao

    // Clima e ceu.
    bool Snows = false;     // no automatico, neva
    int Hour = 3;           // no automatico: 1 manha, 2 dia, 3 entardecer, 4 noite
    bool Cycle = false;
    bool Neon = false;
    float Wet = 0.f;        // pista molhada mesmo sem chuva
    float FogDensity = 0.00125f; // 1/m
    Rgb Fog, FogSun, Dust;       // valores crus do original; FogSun passa de 1

    // Chao. Cores em sRGB (0 a 1), como no original.
    Surface Road = Surface::PackedSnow, Ground = Surface::DeepSnow, Patch = Surface::Ice;
    GroundBlendKind Blend = GroundBlendKind::None;
    Rgb LooseA, LooseB, RoadA, RoadB, PatchA, PatchB, BlendA, BlendB, AltA, AltB;
    Rgb RockTop, Mountain, Stone, Leaf, ShrubLeaf, GrassLeaf;
    float Strata = 0.f, Snow = 0.f, RockCover = 1.f, MountainCover = 1.f, Grass = 0.f;
    TreeKind Trees = TreeKind::SnowPine;

    // Agua.
    bool Lake = false, Water = false, Sea = false; // Lake sem Water = gelo

    /// Area do mapa (x minimo, z minimo, x maximo, z maximo), em metros.
    float Area[4] = {0.f, 0.f, 0.f, 0.f};
};
}
