#pragma once
// Volta, checkpoint e distancia de um carro. Porte de Nucleo/RaceProgress.cs.
#include "Rally/Track.h"
#include "Rally/Types.h"
#include <limits>

namespace rally
{
class RaceProgress
{
public:
    static constexpr float GridOffset = -9.f;
    /// Passeio livre: use FreeRoam como numero de voltas.
    static constexpr int FreeRoam = std::numeric_limits<int>::max();

    int Lap = 0;            // 0 = primeira volta
    int NextCheckpoint = 0; // indice em Checkpoints
    float LapTime = 0.f, LastLap = 0.f, BestLap = 0.f, FinishTime = 0.f;
    bool Finished = false;
    float Distance = 0.f, Lateral = 0.f, WrongWaySeconds = 0.f;

    RaceProgress(std::vector<float> checkpoints, float length, int lapCount) : gates(std::move(checkpoints)), length(length), laps(lapCount) {}
    RaceProgress(const Track& track, int lapCount) : RaceProgress(track.Checkpoints(), track.Length(), lapCount) {}

    int LapCount() const { return laps; }

    /// Metros percorridos desde a largada.
    float Total() const
    {
        const float from = From(), ahead = Repeat(Distance - from + length * 0.5f, length) - length * 0.5f;
        return float(Lap) * length + from + std::fmin(ahead, gates[NextCheckpoint] - from);
    }

    void Wait(float seconds) { if (!Finished) { FinishTime += seconds; LapTime += seconds; } }

    /// Devolve true ao cruzar um checkpoint.
    bool Step(float dt, float distance, float lateral, float forwardSpeed)
    {
        Distance = distance;
        Lateral = lateral;
        if (Finished) return false;
        FinishTime += dt;
        LapTime += dt;
        WrongWaySeconds = forwardSpeed < -3.f ? WrongWaySeconds + dt : 0.f;
        const float offset = Repeat(distance - gates[NextCheckpoint] + length * 0.5f, length) - length * 0.5f;
        if (offset < 0.f || offset > 10.f || std::fabs(lateral) > 9.f) return false;
        NextCheckpoint++;
        if (NextCheckpoint < int(gates.size())) return true;
        NextCheckpoint = 0;
        LastLap = LapTime;
        if (BestLap <= 0.f || LapTime < BestLap) BestLap = LapTime;
        LapTime = 0.f;
        Lap++;
        if (Lap >= laps) { Finished = true; Lap = laps - 1; NextCheckpoint = int(gates.size()) - 1; }
        return true;
    }

    float LastGate() const { return NextCheckpoint > 0 ? gates[NextCheckpoint - 1] : Lap > 0 ? 0.f : GridOffset; }

    /// Perde o ultimo checkpoint; devolve a distancia do penultimo.
    float Rewind()
    {
        if (Finished) return LastGate();
        if (NextCheckpoint > 0) NextCheckpoint--;
        else if (Lap > 0) { Lap--; NextCheckpoint = int(gates.size()) - 1; }
        return LastGate();
    }

    /// Ponto da estrada mais perto, sem pular o proximo checkpoint.
    float RespawnDistance() const
    {
        const float from = From();
        if (NextCheckpoint == 0 && Lap == 0 && Distance > length * 0.5f) return GridOffset;
        const float sector = gates[NextCheckpoint] - from, ahead = Repeat(Distance - from, length);
        return ahead < sector ? from + std::fmin(ahead, sector - 15.f) : from;
    }

private:
    float From() const { return NextCheckpoint == 0 ? 0.f : gates[NextCheckpoint - 1]; }
    std::vector<float> gates;
    float length;
    int laps;
};
}
