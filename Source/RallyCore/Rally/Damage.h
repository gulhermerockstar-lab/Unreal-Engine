#pragma once
// Estragos mecanicos por lado, pneus furados, suspensao torta e superaquecimento. Porte da parte pura de CarController.cs.
#include "Rally/CarSpec.h"
#include "Rally/Types.h"

namespace rally
{
enum class TyreState : uint8_t { Fine, Burst, Lost };

class Damage
{
public:
    float Health = 1.f;              // 1 inteiro, 0 explodido
    float FrontHurt = 0.f, RearHurt = 0.f, Overheat = 0.f;
    float CrushFront = 0.f, CrushRear = 0.f; // quanto a lataria encurtou, em metros
    float Crooked = 0.f;             // volante puxando, em graus
    float Stalled = 0.f;             // segundos de motor apagado pela pancada
    float Fragile = 1.f;             // adversarios aguentam mais
    float Grace = 3.f;               // segundos em que espinhos nao furam
    bool Wrecked = false, WingLost = false;
    int TyreHits = 0;                // sobe a cada pneu estourado ou roda perdida

    /// Menor pancada que marca a lataria, em m/s.
    static constexpr float Scratch = 0.7f;

    TyreState Tyre(int i) const { return tyres[i]; }
    /// Suspensao torta, 0 a 1.
    float Bent(int i) const { return bend[i] / 11.f; }
    float BendDegrees(int i) const { return bend[i]; }
    bool Broken() const
    {
        bool bad = Wrecked || Health < 0.3f;
        for (TyreState t : tyres) bad = bad || t != TyreState::Fine;
        return bad;
    }

    /// Ate que velocidade (m/s) o estrago deixa andar.
    float Limp() const
    {
        if (Wrecked) return 0.f;
        int flat = 0, lost = 0;
        for (TyreState t : tyres) { lost += t == TyreState::Lost; flat += t == TyreState::Burst; }
        if (lost > 1) return 0.f;
        if (lost == 1) return flat == 0 ? 9.f : 6.f;
        return flat == 0 ? 1e9f : flat == 1 ? 18.f : flat == 2 ? 12.f : 7.f;
    }

    void Mend()
    {
        const float keep = Fragile;
        const int hits = TyreHits;
        *this = Damage();
        Fragile = keep;
        TyreHits = hits;
    }

    /// Pancada. "at": ponto no espaco do carro (m); "into": para onde a lataria foi empurrada, no espaco do carro (unitario);
    /// "change": mudanca de velocidade em m/s. Devolve true se amassou; "exploded" avisa que o carro acabou.
    bool Hit(const CarSpec& spec, const Vec3& at, const Vec3& into, float change, bool* exploded = nullptr)
    {
        change *= 1.f - std::fmin(0.7f, spec.Tough);
        if (change < Scratch) return false;
        if (change > 13.f) Stalled = std::fmax(Stalled, std::fmin(0.8f, change * 0.03f));
        const bool nose = into.z < -0.6f, tail = into.z > 0.6f;
        const float motor = nose ? (spec.RearEngine ? 0.70f : 1.10f) : tail ? (spec.RearEngine ? 1.10f : 0.55f) : 0.80f;
        Health = std::fmax(0.04f, Health - std::fmax(0.f, change - 3.f) * 0.011f * motor * Fragile);
        if (nose) FrontHurt = std::fmin(1.f, FrontHurt + std::fmax(0.f, change - 2.f) * 0.035f);
        if (tail) RearHurt = std::fmin(1.f, RearHurt + std::fmax(0.f, change - 2.f) * 0.035f);
        const float depth = Clamp((change - 0.4f) * 0.034f, 0.f, 0.46f) * 0.6f;
        if (nose) CrushFront = std::fmin(0.38f, CrushFront + depth);
        if (tail) CrushRear = std::fmin(0.38f, CrushRear + depth);
        const int wheel = (at.z > (spec.FrontAxle + spec.RearAxle) * 0.5f ? 0 : 2) + (at.x > 0.f ? 1 : 0);
        const float hard = std::fmax(0.f, change - 9.f) * Fragile, knock = std::fmax(0.f, change - 3.f) * Fragile;
        const float share = std::fabs(into.y) > 0.6f ? 0.02f : nose ? 0.045f : tail ? 0.032f : 0.052f;
        Wear(wheel, hard * share);
        if (nose || tail) Wear(wheel ^ 1, hard * share * 0.5f);
        bend[wheel] = Clamp(bend[wheel] + knock * 0.7f, 0.f, 11.f);
        if (wheel < 2) Crooked = Clamp(Crooked + knock * 0.035f * (wheel == 0 ? -1.f : 1.f), -0.8f, 0.8f);
        if (Health <= 0.04f && change > 12.f && !Wrecked) { Explode(at.z > 0.f ? 0 : 2); if (exploded) *exploded = true; }
        return true;
    }

    /// Perde o motor e duas rodas, a partir da indicada.
    void Explode(int first)
    {
        if (Wrecked) return;
        Wrecked = true;
        Health = 0.f;
        SetTyre(first & 3, TyreState::Lost);
        SetTyre((first + 1) & 3, TyreState::Lost);
    }

    /// Espinho de outro carro na roda i.
    bool Pierce(int i)
    {
        if (Wrecked || Grace > 0.f || tyres[i] != TyreState::Fine) return false;
        worn[i] = std::fmax(worn[i], 0.5f);
        SetTyre(i, TyreState::Burst);
        return true;
    }

    /// Radiador furado ferve com o pe embaixo e esfria andando solto.
    void Cool(const CarSpec& spec, float throttle, float dt)
    {
        Overheat = Clamp01(Overheat + (FrontHurt > 0.25f && !spec.RearEngine ? throttle * FrontHurt * 0.09f : 0.f) * dt - (1.15f - throttle) * 0.03f * dt);
    }

private:
    void SetTyre(int i, TyreState s) { if (tyres[i] == s) return; tyres[i] = s; if (s != TyreState::Fine) TyreHits++; }
    void Wear(int i, float amount)
    {
        if (tyres[i] == TyreState::Lost || amount <= 0.f) return;
        worn[i] += amount;
        if (worn[i] >= 1.f) SetTyre(i, TyreState::Lost); else if (worn[i] >= 0.5f) SetTyre(i, TyreState::Burst);
    }

    TyreState tyres[4] = {TyreState::Fine, TyreState::Fine, TyreState::Fine, TyreState::Fine};
    float worn[4] = {0.f, 0.f, 0.f, 0.f}, bend[4] = {0.f, 0.f, 0.f, 0.f};
};
}
