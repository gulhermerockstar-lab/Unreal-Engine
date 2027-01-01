#pragma once
// Volumes do motor e do resto, portados de EngineMix.cs e SoundMix.cs.
#include "Rally/Types.h"

namespace rally
{
namespace enginemix
{
/// Peso da gravacao i, feita em rpms[i], com o motor em rpm. As gravacoes tocam em fase, dai o expoente 0,80.
inline float Weight(const std::vector<float>& rpms, size_t i, float rpm)
{
    float w = 1.f;
    if (i > 0 && rpm < rpms[i]) w = Clamp01((rpm - rpms[i - 1]) / (rpms[i] - rpms[i - 1]));
    else if (i + 1 < rpms.size() && rpm > rpms[i]) w = 1.f - Clamp01((rpm - rpms[i]) / (rpms[i + 1] - rpms[i]));
    return w >= 1.f ? 1.f : std::pow(w, 0.80f);
}
inline float Open(float load) { return std::pow(load, 0.75f); }
inline float Shut(float load) { return std::pow(1.f - load, 0.75f) * 0.52f; }
inline float Strength(float revs, float loud, bool player) { return (player ? 0.66f : 0.78f) * (0.50f + 0.50f * Clamp01(revs)) * (1.f + 0.18f * loud); }
inline float Intake(float load, float revs, float inside) { return load * load * (0.10f + 0.34f * Clamp01(revs)) * (1.f + 0.35f * inside); }
inline float Mechanical(float load, float revs, float inside) { return (0.085f + 0.10f * Clamp01(revs)) * (1.f - 0.25f * load) * (1.f + 1.6f * inside); }
}

namespace soundmix
{
inline float Wind(float air, float draft, float inside) { return (0.010f + air * air * 0.33f) * (1.f - 0.35f * inside) + draft * 0.12f; }
inline float Turbo(float boost) { return boost * boost * 0.13f; }
inline float Asphalt(float roll, float wet, float inside) { return roll * (0.32f - 0.10f * wet) * (1.f + 0.30f * inside); }
inline float Loose(float roll, float inside) { return roll * 0.50f * (1.f + 0.25f * inside); }
inline float Squeal(float amount, float wet, float inside) { return amount * 0.50f * (1.f - 0.72f * wet) * (1.f - 0.15f * inside); }
inline float Crash(float speed) { return Clamp01(0.10f + speed / 14.f) * 0.88f; }
inline float Duck(float speed) { return Clamp01((speed - 3.f) / 12.f); }              // quanto a batida abafa o resto
inline float Under(float duck, float most) { return 1.f - most * duck; }
inline float Outside(float inside) { return 1.f - 0.40f * inside; }

/// Familia de som do piso solto: nomes dos arquivos Rolar_<nome> e Derrapar_<nome>.
enum class Loosely : uint8_t { Gravel, Snow, Soft, Ice };
inline Loosely KindOf(Surface s)
{
    switch (s)
    {
    case Surface::Ice: return Loosely::Ice;
    case Surface::PackedSnow: case Surface::DeepSnow: return Loosely::Snow;
    case Surface::Mud: case Surface::Sand: case Surface::Grass: return Loosely::Soft;
    default: return Loosely::Gravel;
    }
}
}
}
