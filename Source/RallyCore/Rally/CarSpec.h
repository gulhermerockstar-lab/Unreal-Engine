#pragma once
// Ficha de um carro, com os mesmos nomes do jogo original (CarSpec.cs e Kits.cs). Os valores vem de Content/Data/cars.json.
#include "Rally/Types.h"
#include <algorithm>
#include <array>

namespace rally
{
enum class EngineKind : uint8_t { Aspirated, Turbo, V8, Diesel };

/// O jeito de andar de cada carro e quanto as pecas da oficina rendem nele (Kits.cs).
struct Kit
{
    float Balance = 0.06f;     // centro de massa para a frente, em metros
    float Inertia = 1.f;       // resistencia a girar
    float Bite = 0.24f;        // escorregamento em que o pneu mais agarra
    float Slide = 0.80f;       // quanto ainda agarra arrastando
    float BrakeFront = 0.605f; // parte do freio na frente
    float Nose = 1.f;          // dureza da mola da frente
    float Engine = 1.f, Turbo = 1.f, Tyres = 1.f, Weight = 1.f;
    std::string Swap1 = "TROCA: 6 CIL.", Swap2 = "TROCA: V8";
    int Cyl1 = 6, Cyl2 = 8;
    float Force1 = 1.36f, Force2 = 1.50f;
};

/// Gravacoes do motor exportadas: Audio/Motor_<chave>_<i>_On|Off, _Admissao e _Mecanica, e o giro em que cada uma foi feita.
struct EngineVoice
{
    std::vector<float> Rpm;
    float IntakeRpm = 1.f, MechanicalRpm = 1.f;
};

struct CarSpec
{
    std::string Key, Brand, Name, Kind, Summary;
    int Price = 0;

    // Fisica.
    float Mass = 1250.f, Torque = 1.f, Redline = 7200.f, FinalDrive = 4.7f;
    std::array<float, 7> Ratios{{0.f, 3.2f, 2.25f, 1.7f, 1.33f, 1.08f, 0.9f}}; // [0] e a re/neutro; 1 a 6
    float Front = 0.46f; // torque nas rodas da frente: 0 traseira, 1 dianteira
    float Grip = 1.f, Brakes = 1.f, SteerSlow = 34.f, SteerFast = 13.f;
    float Spring = 38000.f, Damper = 4200.f, Travel = 0.24f, AntiRoll = 9000.f, MassHeight = 0.36f;
    float OffRoad = 0.f;
    bool Diesel = false, RearEngine = false;
    float Drag = 0.42f, Downforce = 1.6f;

    // Som e motor.
    int Cylinders = 4;
    float Depth = 1.f, Rough = 0.5f, Turbo = 1.f, Loud = 0.f;
    EngineVoice Voice;

    // Preenchidos pelas pecas (CarParts).
    float Flames = 0.25f, ShiftTime = 0.16f, Spool = 1.6f, PipeSize = 1.f;
    bool AntiLag = false;
    int Armor = 0, Spikes = 0;
    float Tough = 0.f;

    // Medidas em metros. Origem no chao, +Z e a frente.
    float WheelRadius = 0.33f, TyreWidth = 0.23f, HalfTrack = 0.79f, FrontAxle = 1.28f, RearAxle = -1.27f, Arch = 0.415f, Lift = 0.f;
    std::vector<std::array<float, 4>> Keys; // z, assoalho, topo, meia largura
    std::array<float, 8> Cabin{{0.f, 0.f, 0.f, 0.f, 0.f, 0.f, 0.f, 0.f}}; // base (frente, tras, meia largura), teto (idem), cintura, teto
    bool Open = false, Low = false, Street = false, Fixed = false;
    std::array<int, 6> Look{{0, 2, 0, 4, 0, 0}}; // pintura, adesivo, acabamento, cor do adesivo, roda, cor da roda
    int Wing = 1;
    std::vector<Vec3> Exhausts;   // saidas do escapamento
    Vec3 ExhaustWay{0.f, 0.f, -1.f};
    Vec3 Eye, SteeringPivotPoint; // da malha do interior

    Kit Way;

    EngineKind Engine() const
    {
        return Diesel ? EngineKind::Diesel : Turbo >= 0.6f ? EngineKind::Turbo : Cylinders >= 8 ? EngineKind::V8 : EngineKind::Aspirated;
    }
    float Lock() const { return OffRoad >= 0.5f ? 0.70f : Front <= 0.f || Grip >= 1.08f ? 0.32f : 0.28f; }
    float Center() const { return Front <= 0.f || Front >= 1.f ? 0.f : OffRoad >= 0.5f ? 0.30f : 0.18f; }
    int Horsepower() const { return static_cast<int>(std::nearbyint(380.f * Torque * Redline * 0.8333f / 7127.f)); }
    float TopSpeedKmh() const { return Redline / (FinalDrive * Ratios[6]) * 2.f * Pi / 60.f * WheelRadius * 3.6f; }

    /// Comprimento, largura e altura da caixa de baixo, e a ponta de tras e da frente (z).
    float TailZ() const { return Keys.empty() ? -2.1f : Keys.front()[0]; }
    float NoseZ() const { return Keys.empty() ? 2.1f : Keys.back()[0]; }

    Vec3 DriverEye() const { return Eye; }
    Vec3 SteeringPivot() const { return SteeringPivotPoint; }
    Vec3 BonnetEye() const { return {0.f, Cabin[6] + 0.175f + Lift, Cabin[0] - 0.30f}; }

    // Notas de 0 a 1 para a loja.
    float SpeedScore() const { return Clamp01((TopSpeedKmh() - 150.f) / 220.f); }
    float PowerScore() const { return Clamp01((Torque * 1250.f / Mass * (Front > 0.2f && Front < 0.8f ? 1.06f : 0.96f) - 0.45f) / 2.9f); }
    float GripScore() const { return Clamp01((Grip - 0.82f) / 0.56f); }
    float OffRoadScore() const { return Clamp01(0.2f + OffRoad * 1.2f); }
};
}
