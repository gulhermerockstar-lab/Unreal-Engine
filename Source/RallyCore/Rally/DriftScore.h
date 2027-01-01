#pragma once
// Pontos e moedas de drift. Porte de Nucleo/DriftScore.cs.
#include "Rally/Types.h"

namespace rally
{
class DriftScore
{
public:
    static constexpr float MinSpeed = 38.f, MinAngle = 15.f, MaxAngle = 110.f, Least = 200.f;

    float Points = 0.f;   // do drift em andamento, ja multiplicados
    int Multiplier = 1;
    bool Sliding = false;
    int Total = 0, Coins = 0, Best = 0;

    void Clear() { Total = Coins = Best = 0; Drop(); }

    /// Perde o drift em andamento. true se ele ja valia moedas.
    bool Drop()
    {
        const bool lost = Points >= Least;
        Points = held = idle = 0.f;
        Multiplier = 1;
        Sliding = false;
        return lost;
    }

    /// Devolve as moedas quando um drift termina; 0 no resto do tempo.
    int Step(float dt, float speedKmh, float slip, int grounded, bool forward)
    {
        const float angle = std::fabs(slip);
        Sliding = forward && grounded >= 2 && speedKmh > MinSpeed && angle > MinAngle && angle < MaxAngle;
        if (Sliding)
        {
            idle = 0.f;
            held += dt;
            Multiplier = int(std::fmin(5.f, float(1 + int(held / 2.5f))));
            Points += speedKmh * std::fmin(angle, 60.f) * 0.085f * float(Multiplier) * dt;
            return 0;
        }
        if (Points <= 0.f) return 0;
        idle += dt;
        return idle < 1.1f ? 0 : Finish();
    }

    /// Guarda agora o drift em andamento e devolve as moedas.
    int Finish()
    {
        const int points = int(std::nearbyint(Points));
        int coins = 0;
        if (Points >= Least)
        {
            coins = int(std::floor(float(points) / 25.f));
            if (coins > 300) coins = 300;
            Total += points;
            Coins += coins;
            if (points > Best) Best = points;
        }
        Drop();
        return coins;
    }

private:
    float held = 0.f, idle = 0.f;
};
}
