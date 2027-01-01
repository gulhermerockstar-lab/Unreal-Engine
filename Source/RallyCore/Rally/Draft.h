#pragma once
// Vacuo: atras de outro carro rapido, na mesma linha, o ar ja vem aberto. Porte de RaceManager.Drafts.
#include "Rally/Types.h"

namespace rally
{
struct DraftCar { Vec3 Position, Forward; float Speed = 0.f; bool Running = true; };

/// Quanto o carro da frente abre o ar para este, de 0 a 1.
inline float DraftBehind(const DraftCar& me, const DraftCar& other)
{
    if (!other.Running || me.Speed <= 14.f || other.Speed < 14.f) return 0.f;
    const Vec3 to = other.Position - me.Position;
    const float ahead = Dot(to, me.Forward);
    if (ahead < 3.f || ahead > 32.f || Dot(other.Forward, me.Forward) < 0.85f) return 0.f;
    const float aside = (to - me.Forward * ahead).Len(), width = 1.7f + ahead * 0.05f;
    return Clamp01((32.f - ahead) / 20.f) * Clamp01((width - aside) / (width * 0.5f));
}

/// Cresce em um segundo e dura um pouco depois de sair de tras.
inline float DraftStep(float now, float best, float dt) { return MoveTowards(now, best, dt * (best > now ? 1.f : 0.7f)); }
}
