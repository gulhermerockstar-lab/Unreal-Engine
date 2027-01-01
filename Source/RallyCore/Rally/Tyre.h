#pragma once
// Pneus: aderencia por piso, chuva, carga, temperatura e desgaste. Porte de TrackLayout.Grip e de CarController.SetGrip/Rub.
#include "Rally/CarSpec.h"
#include "Rally/Damage.h"
#include "Rally/Types.h"

namespace rally
{
/// Aderencia de cada piso (multiplica a carga na roda); rain de 0 a 1.
inline float Grip(Surface s, float rain)
{
    float dry = 0.95f, wash = 0.07f;
    switch (s)
    {
        case Surface::Ice: dry = 0.42f; break;
        case Surface::DeepSnow: dry = 0.62f; break;
        case Surface::Mud: dry = 0.60f; break;
        case Surface::Sand: dry = 0.70f; wash = -0.04f; break;
        case Surface::Grass: dry = 0.74f; wash = 0.13f; break;
        case Surface::Dirt: dry = 0.96f; wash = 0.13f; break;
        case Surface::Gravel: dry = 0.98f; break;
        case Surface::Asphalt: dry = 1.22f; wash = 0.17f; break;
        default: break;
    }
    return dry * (1.f - rain * wash);
}

inline bool IsSoft(Surface s) { return s == Surface::DeepSnow || s == Surface::Mud || s == Surface::Sand; }

/// Quanto o piso esquenta e gasta a borracha.
inline float Hardness(Surface s, float rain)
{
    switch (s)
    {
        case Surface::Asphalt: return 1.f - 0.6f * rain;
        case Surface::Gravel: return 0.45f;
        case Surface::Dirt: return 0.30f;
        case Surface::Sand: return 0.15f;
        default: return 0.f;
    }
}

/// Piso solto, em que a roda cava: 0 duro, 1 fofo.
inline float Looseness(Surface s)
{
    switch (s)
    {
        case Surface::Asphalt: return 0.f;
        case Surface::Ice: return -0.3f;
        case Surface::PackedSnow: return 0.45f;
        case Surface::Gravel: return 0.5f;
        case Surface::Dirt: return 0.6f;
        case Surface::Grass: return 0.7f;
        default: return 1.f;
    }
}

/// Quanto o piso fofo segura o carro, por roda.
inline float Bog(Surface s)
{
    return s == Surface::DeepSnow ? 0.085f : s == Surface::Mud ? 0.060f : s == Surface::Sand ? 0.045f : s == Surface::Grass ? 0.018f : 0.f;
}

/// Curvas de uma roda agora. Coeficiente = forca maxima / carga na mola.
struct TyreGrip
{
    float Along = 1.f, Across = 1.f;         // no pico
    float PeakAlong = 0.35f, PeakSide = 0.24f; // escorregamento no pico
    float SlideAlong = 0.78f, SlideSide = 0.80f; // parte que sobra arrastando de vez (a 2,9x o pico)
};

/// Temperatura e desgaste dos quatro pneus, e a aderencia que resulta deles.
class TyreSet
{
public:
    static constexpr float Warm = 0.42f;

    float Heat(int i) const { return heat[i]; } // 0 gelado, 0,4 a 0,8 no ponto, >1 passado
    float Wear(int i) const { return bald[i]; } // 0 novo, 1 careca

    void Renew() { *this = TyreSet(); }

    struct Use
    {
        Surface Ground = Surface::PackedSnow;
        float Load = 1.f;      // em relacao ao peso parado
        float Pressed = 1.f;   // carga de verdade / carga na mola
        float Handbrake = 0.f, Drifting = 0.f, Dug = 0.f, BendDegrees = 0.f, Rain = 0.f;
        TyreState State = TyreState::Fine;
    };

    TyreGrip GripOf(int i, const CarSpec& spec, const Use& u) const
    {
        const bool rear = i >= 2;
        // Passos do original: freio de mao em quartos e ajuste fino em 1/40, para dar os mesmos numeros.
        const int hand = rear ? Even(u.Handbrake * 4.f) : 0;
        const float hard = Hardness(u.Ground, u.Rain), sense = Clamp(1.f - 0.06f * (u.Load - 1.f), 0.86f, 1.06f) * u.Pressed;
        const float rubber = 1.f - hard * (0.035f * Clamp01((Warm - heat[i]) * 3.f) + 0.09f * Clamp01((heat[i] - 0.85f) * 2.f) + 0.05f * bald[i]);
        const int fine = Even(sense * rubber * (1.f - 0.014f * u.BendDegrees) * (1.f + 0.35f * u.Dug) * (rear ? 1.f - 0.14f * u.Drifting : 1.f) * 40.f);
        float g = Grip(u.Ground, u.Rain);
        if (IsSoft(u.Ground) || u.Ground == Surface::Grass) g = Lerp(g, 0.95f, spec.OffRoad * 0.6f);
        const float now = g * 1.04f * spec.Grip * (u.State == TyreState::Fine ? 1.f : u.State == TyreState::Burst ? 0.62f : 0.42f) * float(fine) / 40.f;
        const float loose = Looseness(u.Ground);
        TyreGrip out;
        out.Along = now * 1.05f;
        out.Across = now * (rear ? 1.03f - 0.10f * float(hand) : 0.98f);
        out.PeakSide = spec.Way.Bite * (1.f + 0.22f * loose);
        out.PeakAlong = 0.30f + 0.10f * loose;
        out.SlideSide = std::fmin(0.96f, spec.Way.Slide + 0.05f * loose);
        out.SlideAlong = 0.77f + 0.08f * loose;
        return out;
    }

    /// Borracha escorregando esquenta e gasta. slide: m/s contra o chao.
    void Rub(int i, bool grounded, Surface s, float rain, float load, float slide, float speed, float dt)
    {
        const float work = grounded ? Hardness(s, rain) * load * std::fmax(0.f, slide - 0.6f) : 0.f;
        heat[i] = Clamp(heat[i] + (work * 0.007f - (heat[i] - Warm + 0.10f) * (0.035f + std::fabs(speed) * 0.0022f)) * dt, 0.f, 1.4f);
        bald[i] = std::fmin(1.f, bald[i] + work * 0.00045f * dt);
    }

private:
    static int Even(float v) { return int(std::nearbyint(v)); }
    float heat[4] = {Warm, Warm, Warm, Warm}, bald[4] = {0.f, 0.f, 0.f, 0.f};
};
}
