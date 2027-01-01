#pragma once
// Motor, embreagem e cambio sequencial de 6 marchas. Porte de Nucleo/Drivetrain.cs. Marcha -1 = re, 0 = ponto morto.
#include "Rally/CarSpec.h"
#include "Rally/Types.h"

namespace rally
{
enum class GearboxMode : uint8_t { Automatic, Manual };
/// Aspirado vive la em cima, turbo espera a turbina, diesel empurra embaixo, V8 empurra sempre.
enum class MotorKind : uint8_t { Aspirated, Turbo, Diesel, V8 };

inline MotorKind MotorOf(const CarSpec& s)
{
    return s.Diesel ? MotorKind::Diesel : s.Turbo >= 0.6f ? MotorKind::Turbo : s.Cylinders >= 8 ? MotorKind::V8 : MotorKind::Aspirated;
}

class Drivetrain
{
public:
    static constexpr float IdleRpm = 1000.f;
    static constexpr int TopGear = 6;

    GearboxMode Mode = GearboxMode::Automatic;
    /// Segura a marcha: o automatico nao sobe.
    bool Hold = false;

    int Gear() const { return gear; }
    float Rpm() const { return rpm; }
    float Redline() const { return redline; }
    float Boost() const { return boost; }
    bool IsShifting() const { return shiftTimer > 0.f; }
    bool OnLimiter() const { return onLimiter; }
    int ShiftCount() const { return shiftCount; }
    MotorKind Kind() const { return kind; }

    Drivetrain() { Reset(); }

    void Configure(const CarSpec& spec)
    {
        for (int i = 0; i <= TopGear && i < int(spec.Ratios.size()); i++) ratios[i] = spec.Ratios[i];
        finalDrive = spec.FinalDrive;
        strength = spec.Torque;
        shiftTime = spec.ShiftTime;
        spool = spec.Spool;
        redline = spec.Redline;
        kind = MotorOf(spec);
        lag = kind == MotorKind::Turbo || kind == MotorKind::Diesel ? Clamp(0.26f * spec.Turbo, 0.10f, 0.36f) : 0.f;
        held = spec.AntiLag ? 0.65f : 0.f;
        Reset();
    }

    void Reset()
    {
        gear = 1;
        rpm = IdleRpm;
        shiftTimer = shiftCooldown = 0.f;
        onLimiter = Hold = false;
        boost = 0.f;
        clutch = 1.f;
    }

    float Ratio() const { return (gear < 0 ? -3.4f : ratios[gear]) * finalDrive; }
    void ShiftUp() { SetGear(gear + 1); }
    void ShiftDown() { SetGear(gear - 1); }
    void SetGear(int g)
    {
        g = ClampInt(g, -1, TopGear);
        if (g == gear) return;
        gear = g;
        shiftTimer = shiftTime;
        clutch = 0.3f;
        shiftCooldown = 0.55f;
        shiftCount++;
    }

    /// Avanca o motor e devolve o torque total nas rodas (Nm). wheelOmega em rad/s, speed em m/s.
    float Step(float dt, float throttle, float wheelOmega, float speed, float wheelRadius, float brake = 0.f)
    {
        shiftTimer = std::fmax(0.f, shiftTimer - dt);
        shiftCooldown = std::fmax(0.f, shiftCooldown - dt);
        if (Mode == GearboxMode::Automatic && gear >= 1 && shiftCooldown <= 0.f) AutoShift(speed, wheelRadius, throttle, brake);

        const float press = std::fmax(held, IsShifting() ? boost * 0.5f : throttle) * Clamp01((rpm - 1500.f) / (redline * 0.36f));
        boost = MoveTowards(boost, press, dt * (press > boost ? spool : IsShifting() ? 1.5f : 4.f));
        const float ratio = Ratio(), driven = wheelOmega * ratio * RadToRpm;
        const bool open = IsShifting() || gear == 0;
        float target;
        if (open) target = gear == 0 ? IdleRpm + throttle * (redline - IdleRpm) : std::fabs(driven);
        else target = std::fmax(driven, IdleRpm + throttle * 2400.f); // embreagem patina na saida: o motor nunca morre
        rpm += (Clamp(target, IdleRpm, redline + 250.f) - rpm) * (1.f - std::exp(-dt * 18.f));

        onLimiter = !open && driven > redline;
        cutTime = open ? 0.f : onLimiter ? cutTime + dt : std::fmax(0.f, cutTime - dt * 0.3f);
        if (open) return 0.f;
        clutch = std::fmin(1.f, clutch + dt / std::fmax(0.04f, shiftTime * 1.1f));
        if (onLimiter) return driven > redline * 1.05f ? -EngineBrake(driven) * ratio : 0.f;
        float torque = TorqueAt(rpm) * (1.f - lag * (1.f - boost)) * strength * throttle;
        if (driven > IdleRpm) torque -= EngineBrake(driven) * (1.f - throttle);
        return torque * ratio * clutch;
    }

    /// Torque do motor no giro pedido com a turbina cheia (Nm, para um motor de forca 1).
    float TorqueAt(float r) const { return Look(Curve(int(kind)), r * 7200.f / redline) * Level(int(kind)); }

private:
    static constexpr float RadToRpm = 60.f / (2.f * Pi);

    void AutoShift(float speed, float wheelRadius, float throttle, float brake)
    {
        const float road = std::fabs(speed) / wheelRadius * RadToRpm * finalDrive, up = redline * 0.903f;
        const float down = throttle > 0.9f || brake > 0.3f ? redline * 0.55f : redline * 0.458f;
        if (gear < TopGear && (road * ratios[gear] > up || (cutTime > 0.05f && road * ratios[gear] > redline * 0.72f))) { if (!Hold) ShiftUp(); }
        else if (gear > 1 && road * ratios[gear] < down && road * ratios[gear - 1] < up - 700.f) ShiftDown();
    }

    float EngineBrake(float r) const
    {
        return (25.f + 45.f * Clamp01(r / redline)) * std::fmin(1.f, strength * 1.2f) * (kind == MotorKind::Diesel ? 1.3f : kind == MotorKind::V8 ? 1.15f : 1.f);
    }

    static const float* Curve(int i)
    {
        static const float c[5][9] = {
            {110.f, 185.f, 255.f, 318.f, 372.f, 412.f, 430.f, 402.f, 300.f},
            {105.f, 180.f, 310.f, 420.f, 445.f, 430.f, 388.f, 322.f, 225.f},
            {130.f, 320.f, 455.f, 475.f, 450.f, 402.f, 342.f, 268.f, 150.f},
            {190.f, 290.f, 372.f, 418.f, 430.f, 415.f, 374.f, 318.f, 225.f},
            {120.f, 210.f, 310.f, 400.f, 430.f, 420.f, 380.f, 320.f, 230.f}}; // a ultima e a de referencia
        return c[i];
    }
    static float Look(const float* curve, float r)
    {
        static const float at[9] = {0.f, 1000.f, 2000.f, 3000.f, 4000.f, 5000.f, 6000.f, 7000.f, 7600.f};
        for (int i = 1; i < 9; i++)
            if (r <= at[i]) return Lerp(curve[i - 1], curve[i], (r - at[i - 1]) / (at[i] - at[i - 1]));
        return curve[8];
    }
    /// Todo motor entrega a mesma forca media da curva de referencia: muda o jeito, nao a potencia.
    static float Level(int kind)
    {
        static const std::vector<float> k = [] {
            std::vector<float> v(4);
            for (int c = 0; c < 4; c++)
            {
                float mine = 0.f, all = 0.f;
                for (int r = 3600; r < 7000; r += 100) { mine += Look(Curve(c), float(r)); all += Look(Curve(4), float(r)); }
                v[c] = all / mine;
            }
            return v;
        }();
        return k[kind];
    }

    int gear = 1, shiftCount = 0;
    float rpm = IdleRpm, redline = 7200.f, boost = 0.f, cutTime = 0.f, shiftTimer = 0.f, shiftCooldown = 0.f;
    float ratios[7] = {0.f, 3.2f, 2.25f, 1.7f, 1.33f, 1.08f, 0.9f};
    float finalDrive = 4.7f, strength = 1.f, shiftTime = 0.16f, spool = 1.6f, lag = 0.f, held = 0.f, clutch = 1.f;
    bool onLimiter = false;
    MotorKind kind = MotorKind::Aspirated;
};
}
