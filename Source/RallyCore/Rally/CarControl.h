#pragma once
// O "cerebro" do carro: pedais, direcao, diferenciais, ABS, tracao, estabilidade, drift e forcas de ajuda.
// Porte da parte pura de Jogo/CarController.cs. Nao integra movimento: recebe o estado medido pela fisica (Chaos no jogo,
// um modelo simples nos testes) e devolve torques e forcas. Metros, newtons, eixos do nucleo.
#include "Rally/CarSpec.h"
#include "Rally/Damage.h"
#include "Rally/Drivetrain.h"
#include "Rally/Types.h"
#include "Rally/Tyre.h"

namespace rally
{
struct WheelInput
{
    bool Grounded = false;
    Vec3 Point, Normal = Vec3(0.f, 1.f, 0.f), Velocity; // contato no mundo e velocidade do corpo nesse ponto
    float Omega = 0.f;        // giro da roda, rad/s, + para a frente
    float SpringForce = 0.f;  // N
    float Extension = 0.5f;   // 0 no batente, 1 solta
    Surface Ground = Surface::PackedSnow;
};

struct CarInput
{
    Vec3 Position, Velocity, Spin;                          // Spin: velocidade angular, rad/s
    Vec3 Forward = Vec3(0.f, 0.f, 1.f), Right = Vec3(1.f, 0.f, 0.f), Up = Vec3(0.f, 1.f, 0.f);
    WheelInput Wheels[4];
    Vec3 Hubs[4];                                           // ponto de apoio de cada suspensao, no mundo
    Vec3 RoadRight = Vec3(1.f, 0.f, 0.f);
    float RoadLateral = 0.f, Rain = 0.f, Draft = 0.f;
    bool Engaged = true, Belly = false;                     // Belly: assoalho apoiado com as rodas no ar
    DriveInput Driver;
};

struct WheelReading { float Slide = 0.f, Skid = 0.f, Load = 1.f; };

struct CarOutput
{
    float Drive[4] = {}, Brake[4] = {}, Steer[2] = {};      // Nm, Nm e graus
    TyreGrip Grip[4];
    WheelReading Wheels[4];
    Vec3 Force, Torque;                                     // no centro de massa
    struct Push { Vec3 Force, Point; };
    std::vector<Push> Pushes;
};

class CarControl
{
public:
    Drivetrain Motor;
    TyreSet Tyres;
    Damage Hurt;

    float Power = 1.f, TractionControl = 0.65f, CounterSteer = 0.5f;
    float Stability = 1.f; // 1 no toque, 0,65 com volante ou controle

    float ForwardSpeed = 0.f, SlipAngle = 0.f, Throttle = 0.f, Brake = 0.f, IdleRevs = 0.f, Drifting = 0.f, Dug = 0.f;
    int Grounded = 0;
    bool AbsActive = false, TractionActive = false;

    void Configure(const CarSpec& s)
    {
        spec = s;
        Motor.Configure(s);
        const float heavy = s.Mass / 1250.f * s.Brakes;
        frontBrake = 3800.f * spec.Way.BrakeFront * heavy;
        rearBrake = 3800.f * (1.f - spec.Way.BrakeFront) * heavy;
        handbrake = 4200.f * s.Mass / 1250.f;
        Mend();
    }

    const CarSpec& Spec() const { return spec; }
    float SpringRate(int i) const { return spec.Spring * 0.76f * (i < 2 ? spec.Way.Nose : 2.f - spec.Way.Nose); }              // N/m
    float DamperRate(int i) const { return spec.Damper * 0.86f * std::sqrt(i < 2 ? spec.Way.Nose : 2.f - spec.Way.Nose) * (1.f - 0.045f * Hurt.BendDegrees(i)); }
    float WheelRadius(int i) const { const TyreState t = Hurt.Tyre(i); return spec.WheelRadius * (t == TyreState::Fine ? 1.f : t == TyreState::Burst ? 0.90f : 0.56f); }
    float DisplayRpm(bool engaged) const { return Hurt.Wrecked ? 0.f : engaged ? Motor.Rpm() : Drivetrain::IdleRpm + IdleRevs * (Motor.Redline() - Drivetrain::IdleRpm) * 0.84f; }

    /// Conserta tudo e para o carro: largada e volta a pista.
    void Mend()
    {
        Hurt.Mend();
        Tyres.Renew();
        Drifting = Dug = opened = wasAngle = loose = 0.f;
        belly = 0.f;
        flicked = false;
        for (float& a : abs) a = 1.f;
        for (int i = 0; i < 4; i++) { load[i] = 0.f; pressed[i] = 1.f; extra[i] = pace[i] = 0.f; travel[i] = 0.5f; peakAlong[i] = 0.35f; peakSide[i] = 0.24f; }
        Stop();
    }
    void Stop() { Motor.Reset(); steer = 0.f; }

    CarOutput Step(float dt, const CarInput& in)
    {
        CarOutput out;
        if (in.Engaged) Hurt.Grace -= dt;
        if (in.Belly) belly = 0.1f;
        ForwardSpeed = Dot(in.Velocity, in.Forward);
        const float side = Dot(in.Velocity, in.Right), speed = in.Velocity.Len();
        SlipAngle = speed > 2.5f ? std::atan2(side, std::fabs(ForwardSpeed)) * Rad2Deg : 0.f;
        ReadWheels(dt, in, out);
        Pedals(in);
        Slides(dt, in);
        Steer(dt, in, out);
        Drive(dt, in, out);
        Stabilize(dt, in, out, speed);
        return out;
    }

private:
    void ReadWheels(float dt, const CarInput& in, CarOutput& out)
    {
        Grounded = 0;
        const float rest = 4.f / (spec.Mass * 9.81f);
        for (int i = 0; i < 4; i++)
        {
            const WheelInput& w = in.Wheels[i];
            WheelReading& r = out.Wheels[i];
            if (w.Grounded)
            {
                Grounded++;
                const float a0 = i < 2 ? angles[i] * Deg2Rad : 0.f;
                const Vec3 ahead = in.Forward * std::cos(a0) + in.Right * std::sin(a0), across = in.Right * std::cos(a0) - in.Forward * std::sin(a0);
                const float along = Dot(w.Velocity, ahead), slipLong = w.Omega * WheelRadius(i) - along, slipSide = Dot(w.Velocity, across);
                r.Slide = std::sqrt(slipLong * slipLong + slipSide * slipSide);
                const float run = std::fmax(3.f, std::fabs(along)), a = slipLong / (run * peakAlong[i]), b = slipSide / (run * peakSide[i]);
                r.Skid = Clamp01((std::sqrt(a * a + b * b) - 1.f) * 0.6f) * Clamp01(r.Slide * 0.6f);
                // O peso de verdade: o da mola mais o que a barra estabilizadora e o batente poem ou tiram.
                const float spring = sprung[i] = std::fmax(1.f, w.SpringForce), whole = std::fmax(0.f, spring + extra[i]), soft = 1.f - std::exp(-dt * 25.f);
                load[i] = Lerp(load[i], std::fmin(3.f, whole * rest), soft);
                pressed[i] = Lerp(pressed[i], Clamp(whole / spring, 0.4f, 1.6f), soft);
                const float before = travel[i];
                travel[i] = Clamp01(w.Extension);
                pace[i] = (before - travel[i]) * spec.Travel / dt;
                TyreSet::Use u;
                u.Ground = w.Ground; u.Load = load[i]; u.Pressed = pressed[i]; u.Handbrake = in.Driver.Handbrake; u.Drifting = Drifting; u.Dug = Dug;
                u.BendDegrees = Hurt.BendDegrees(i); u.Rain = in.Rain; u.State = Hurt.Tyre(i);
                grips[i] = Tyres.GripOf(i, spec, u);
                peakAlong[i] = grips[i].PeakAlong;
                peakSide[i] = grips[i].PeakSide;
            }
            else
            {
                load[i] = 0.f;
                travel[i] = 1.f;
                sprung[i] = pace[i] = 0.f;
            }
            r.Load = load[i];
            out.Grip[i] = grips[i];
            Tyres.Rub(i, w.Grounded, w.Ground, in.Rain, load[i], r.Slide, ForwardSpeed, dt);
        }
    }

    /// No automatico, frear parado engata a re e os pedais trocam de funcao.
    void Pedals(const CarInput& in)
    {
        float t = in.Driver.Throttle, b = in.Driver.Brake;
        if (Motor.Mode == GearboxMode::Automatic && in.Engaged)
        {
            if (Motor.Gear() > 0 && b > 0.1f && t < 0.05f && ForwardSpeed < 0.6f) Motor.SetGear(-1);
            else if (Motor.Gear() <= 0 && t > 0.05f && ForwardSpeed > -0.6f) Motor.SetGear(1);
            if (Motor.Gear() < 0) { const float s = t; t = b; b = s; }
        }
        Throttle = t;
        Brake = b;
    }

    /// Percebe o drift de proposito e o atolamento.
    void Slides(float dt, const CarInput& in)
    {
        const DriveInput& d = in.Driver;
        const float angle = std::fabs(SlipAngle), into = -d.Steer * Sign(SlipAngle);
        opened = Lerp(opened, Clamp((angle - wasAngle) * Deg2Rad / dt, -3.f, 3.f), 0.5f);
        wasAngle = angle;
        loose = into > 0.15f || d.Handbrake > 0.3f ? 0.f : loose + dt;
        if (d.Handbrake > 0.5f && ForwardSpeed > 7.f && std::fabs(d.Steer) > 0.25f) flicked = true;
        const bool sound = Hurt.Limp() > 100.f;
        const bool keep = flicked && ForwardSpeed > 5.f && Grounded > 1 && sound && (d.Handbrake > 0.3f || (Throttle > 0.25f && angle > 7.f && (into > -0.8f || angle > 22.f)));
        if (!keep && Drifting < 0.3f && d.Handbrake < 0.3f) flicked = false;
        Drifting = MoveTowards(Drifting, keep && angle > 9.f ? 1.f : 0.f, dt * (keep ? 5.f : 2.2f));
        const bool pushing = in.Engaged && d.Handbrake < 0.3f && Throttle > 0.5f && Brake < 0.1f && Grounded > 1 && sound && Hurt.Stalled <= 0.f;
        Dug = MoveTowards(Dug, pushing && std::fabs(ForwardSpeed) < 1.8f ? 1.f : 0.f, dt * (pushing && std::fabs(ForwardSpeed) < 4.f ? 0.9f : 1.5f));
    }

    void Steer(float dt, const CarInput& in, CarOutput& out)
    {
        const float s = in.Driver.Steer, t = Clamp01(std::fabs(ForwardSpeed) / 42.f), limit = Lerp(spec.SteerSlow, spec.SteerFast, std::sqrt(t));
        float target = s * limit;
        // Em drift de proposito, virar contra fecha o angulo aos poucos.
        if (s * SlipAngle > 0.f) target *= 1.f - 0.6f * Drifting;
        // Contraesterco automatico: as rodas da frente seguem parte do deslizamento.
        if (ForwardSpeed > 4.f) target += Clamp(SlipAngle, -38.f, 38.f) * CounterSteer * (1.f - 0.55f * std::fabs(s) * (s * SlipAngle < 0.f ? 1.f : 0.f));
        steer = MoveTowards(steer, Clamp(target, -40.f, 40.f), dt * 210.f);
        // Ackermann pela metade: a roda de dentro vira mais.
        float inner = steer, outer = steer;
        const float sharp = std::fabs(steer);
        if (sharp > 2.f)
        {
            const float turn = 1.f / std::tan(sharp * Deg2Rad), part = 0.5f * spec.HalfTrack / (spec.FrontAxle - spec.RearAxle);
            inner = Sign(steer) * std::atan(1.f / (turn - part)) * Rad2Deg;
            outer = Sign(steer) * std::atan(1.f / (turn + part)) * Rad2Deg;
        }
        out.Steer[0] = angles[0] = (steer < 0.f ? inner : outer) + Hurt.Crooked;
        out.Steer[1] = angles[1] = (steer < 0.f ? outer : inner) + Hurt.Crooked;
    }

    void Drive(float dt, const CarInput& in, CarOutput& out)
    {
        const float front = Axle(in, 0), rear = Axle(in, 2); // rad/s
        const float throttle = in.Engaged ? Throttle : 0.f, omega = Lerp(rear, front, spec.Front);
        float total = Motor.Step(dt, throttle, omega, ForwardSpeed, spec.WheelRadius, Brake) * Power;
        // Motor batido: primeiro fraco, depois engasgando.
        total *= Hurt.Health > 0.5f ? 0.85f + 0.15f * Hurt.Health : Lerp(0.6f, 0.925f, Hurt.Health * 2.f);
        Hurt.Cool(spec, throttle, dt);
        if (total > 0.f) total *= (1.f - 0.25f * Clamp01((Hurt.Overheat - 0.55f) * 2.5f)) * (1.f - 0.05f * Hurt.RearHurt);
        clock += dt;
        if (Hurt.Wrecked || (Hurt.Health < 0.15f && Cough())) total = 0.f;
        const float limp = Hurt.Limp(), going = std::fabs(ForwardSpeed);
        Hurt.Stalled -= dt;
        if (Hurt.Stalled > 0.f || limp <= 0.f) total = 0.f;
        else if (limp < 100.f) total *= Clamp01((limp - going) / (limp * 0.35f));
        if (!in.Engaged) { total = 0.f; IdleRevs = MoveTowards(IdleRevs, in.Driver.Throttle, dt * 2.5f); }
        // Estabilidade: quem solta o volante no meio da derrapagem quer sair dela, e o motor alivia.
        if (total > 0.f && ForwardSpeed > 6.f) total *= 1.f - 0.9f * InverseLerp(10.f, 24.f, std::fabs(SlipAngle)) * Leaving(in);
        if (total > 0.f) total *= 1.f - 0.35f * Unstable(in);

        const float hand = Clamp01(in.Driver.Handbrake);
        float toFront = spec.Front;
        const bool all = spec.Front > 0.f && spec.Front < 1.f;
        const float center = !all ? 0.f : spec.OffRoad >= 0.5f ? 0.30f : 0.18f, lock = spec.OffRoad >= 0.5f ? 0.70f : spec.Front <= 0.f || spec.Grip >= 1.08f ? 0.32f : 0.28f;
        constexpr float ToRpm = 60.f / (2.f * Pi);
        if (center > 0.f) toFront = Clamp01(toFront + Clamp((rear - front) * ToRpm * 0.0025f, -1.f, 1.f) * center);
        AbsActive = TractionActive = false;
        for (int i = 0; i < 4; i++)
        {
            const WheelInput& w = in.Wheels[i];
            if (Hurt.Tyre(i) == TyreState::Lost) { out.Brake[i] = limp <= 0.f ? spec.Mass * 0.9f : 0.f; Scrape(in, out, i, 1.f); continue; }
            const bool back = i >= 2;
            const float slip = (w.Omega * WheelRadius(i) - ForwardSpeed) / std::fmax(std::fabs(ForwardSpeed), 4.f);
            // Autoblocante: manda mais para a roda que gira menos. O freio de mao desacopla o eixo traseiro.
            float share = (back ? 1.f - toFront : toFront) * 0.5f;
            share *= 1.f + Clamp(((back ? rear : front) - w.Omega) * ToRpm * 0.006f, -1.f, 1.f) * lock;
            if (back) share *= 1.f - Clamp01(hand * 3.f);
            float torque = total * share;
            const float excess = std::fabs(slip) - 0.28f;
            if (excess > 0.f && slip * torque > 0.f) { torque *= 1.f - TractionControl * (1.f - 0.6f * Drifting) * Clamp01(excess * 2.2f); if (excess > 0.1f) TractionActive = true; }
            out.Drive[i] = torque;

            // A forca de tras acompanha o peso que sobrou la, e o ABS alivia cada roda no ponto em que ela ia travar.
            float brake = Brake * (back ? rearBrake * Clamp(0.5f + 0.6f * load[i], 0.6f, 1.1f) : frontBrake);
            const float locking = -slip * Sign(ForwardSpeed), most = peakAlong[i] * 0.95f;
            const bool saving = brake > 0.f && locking > most && std::fabs(ForwardSpeed) > 3.f;
            abs[i] = saving ? std::fmax(0.2f, abs[i] - dt * 16.f * std::fmin(2.f, locking / most)) : std::fmin(1.f, abs[i] + dt * 12.f);
            if (abs[i] < 0.9f) { brake *= abs[i]; if (Brake > 0.2f) AbsActive = true; }
            if (back) brake += hand * handbrake;
            if (!in.Engaged) brake = 4500.f;
            else if (throttle < 0.02f && Brake < 0.02f && std::fabs(ForwardSpeed) < 0.5f) brake += 400.f; // segura em ladeira
            if (Hurt.Tyre(i) == TyreState::Burst) Scrape(in, out, i, 0.7f);
            if (limp <= 0.f) brake += spec.Mass * 1.2f;
            out.Brake[i] = brake;
        }
    }

    void Stabilize(float dt, const CarInput& in, CarOutput& out, float speed)
    {
        const float m = spec.Mass;
        const Vec3& up = in.Up;
        // Batente de borracha no fim do curso: engole o pouso e devolve so uma parte.
        for (int i = 0; i < 4; i++)
        {
            const float deep = 0.28f - travel[i];
            extra[i] = 0.f;
            if (deep > 0.f && in.Wheels[i].Grounded) { extra[i] = spec.Spring * 2.2f * deep * spec.Travel * (1.f + Clamp(pace[i] * 0.6f, -0.8f, 0.8f)); out.Pushes.push_back({up * extra[i], in.Hubs[i]}); }
        }
        // Barras estabilizadoras.
        for (int axle = 0; axle < 4; axle += 2)
        {
            const float force = (travel[axle] - travel[axle + 1]) * spec.AntiRoll * (axle == 0 ? 0.90f : 0.56f), most = 0.6f * std::fmin(sprung[axle], sprung[axle + 1]);
            const float moved = Clamp(force, -most, most);
            extra[axle] -= moved;
            extra[axle + 1] += moved;
            if (in.Wheels[axle].Grounded) out.Pushes.push_back({up * -force, in.Hubs[axle]});
            if (in.Wheels[axle + 1].Grounded) out.Pushes.push_back({up * force, in.Hubs[axle + 1]});
        }

        float soft = 0.f;
        for (const WheelInput& w : in.Wheels) if (w.Grounded) soft += Bog(w.Ground);
        // Quem esta voltando para a estrada atola menos.
        if (soft > 0.f && std::fabs(in.RoadLateral) > 6.5f && Dot(in.Velocity, in.RoadRight) * -Sign(in.RoadLateral) > speed * 0.2f) soft *= 0.35f;
        const float limp = Hurt.Limp(), draft = Clamp01(in.Draft);
        const bool sound = limp > 100.f;
        if (draft > 0.02f && Throttle > 0.3f && Grounded > 1 && sound) out.Force = out.Force + in.Forward * (m * 1.7f * draft * Clamp01(speed / 30.f));
        Cripple(in, out, limp);
        out.Force = out.Force + in.Velocity * (-spec.Drag * (1.f - 0.55f * draft) * speed) + in.Velocity * (-m * soft * (1.f - 0.6f * spec.OffRoad));
        if (Grounded > 0)
        {
            const float press = spec.Downforce * speed * speed, rearPart = spec.Wing > 0 ? 0.58f : 0.52f;
            out.Pushes.push_back({up * (-press * (1.f - rearPart) * (1.f - 0.3f * draft)), in.Position + in.Up * spec.MassHeight + in.Forward * spec.FrontAxle});
            out.Pushes.push_back({up * (-press * rearPart * (Hurt.WingLost ? 0.55f : 1.f)), in.Position + in.Up * spec.MassHeight + in.Forward * spec.RearAxle});
        }
        belly -= dt;
        if (belly > 0.f && Throttle > 0.5f && sound && speed < 3.f) out.Force = out.Force + (up * 3.5f + in.Forward * (Motor.Gear() < 0 ? -2.5f : 2.5f)) * m;

        if (Grounded == 0)
        {
            // No ar: amortece o giro, para o salto cair sobre as rodas.
            out.Torque = out.Torque + in.Spin * (-m * 0.9f) + Cross(up, Vec3(0.f, 1.f, 0.f)) * (m * 1.6f);
            return;
        }
        const float yaw = Dot(in.Spin, up), angle = std::fabs(SlipAngle);
        const float open = InverseLerp(16.f, 46.f, angle) * (1.f - 0.25f * Clamp01(in.Driver.Handbrake));
        out.Torque = out.Torque + up * (-yaw * m * (0.12f + (yaw * SlipAngle < 0.f ? 5.5f * open : 0.2f * open)));
        const float unstable = Unstable(in);
        if (unstable > 0.f)
        {
            const float most = m * 9.81f * 0.55f * spec.HalfTrack;
            out.Torque = out.Torque + up * Clamp((-yaw * 7.f + SlipAngle * Deg2Rad * 4.f) * m * unstable, -most, most);
            if (unstable > 0.25f) TractionActive = true;
        }
        // Drift de proposito: o volante escolhe o angulo e o carro o segura.
        if (Drifting > 0.f && in.Driver.Handbrake < 0.5f)
        {
            const float into = -in.Driver.Steer * Sign(SlipAngle), goal = into > 0.f ? Lerp(26.f, 38.f, into) : Lerp(26.f, 5.f, std::fmax(-into, InverseLerp(0.5f, 1.1f, loose)));
            const float off = Clamp((goal - angle) * Deg2Rad * 26.f - opened * 5.f, -9.f, 9.f);
            out.Torque = out.Torque + up * (-Sign(SlipAngle) * off * m * Drifting * Clamp01(Throttle * 2.f));
        }
        if (ForwardSpeed > 6.f) out.Torque = out.Torque + up * (SlipAngle * Deg2Rad * m * 3.f * Leaving(in) * InverseLerp(8.f, 20.f, angle));
        // Barranco alto pega as rodas de lado: acima de 14 graus alem do terreno, um torque segura a capotagem.
        Vec3 normal;
        for (const WheelInput& w : in.Wheels) if (w.Grounded) normal = normal + w.Normal;
        normal = (normal.Unit() * 0.5f + Vec3(0.f, 0.5f, 0.f)).Unit();
        const Vec3 f = in.Forward, u1 = (up - f * Dot(up, f)).Unit(), n1 = (normal - f * Dot(normal, f)).Unit();
        const float roll = std::acos(Clamp(Dot(u1, n1), -1.f, 1.f)) * (Dot(f, Cross(u1, n1)) < 0.f ? -1.f : 1.f);
        const float over = std::fmax(0.f, std::fabs(roll) - 0.24f);
        if (over > 0.f) out.Torque = out.Torque + f * (m * (Sign(roll) * over * 26.f - Dot(in.Spin, f) * 2.2f));
    }

    /// Estragado, o carro se arrasta ate parar.
    void Cripple(const CarInput& in, CarOutput& out, float limp)
    {
        if (limp > 100.f) return;
        const Vec3 flat(in.Velocity.x, 0.f, in.Velocity.z);
        const float speed = flat.Len();
        if (speed <= limp + 0.05f) return;
        float stop = Hurt.Wrecked ? 11.f : limp > 0.f ? 3.5f : 6.5f;
        if (Grounded == 0) stop *= 0.45f;
        out.Force = out.Force + flat * (-spec.Mass * stop * Clamp01((speed - limp) / 1.5f) / speed);
        if (Hurt.Wrecked) out.Torque = out.Torque + in.Spin * (-spec.Mass * 0.8f);
    }

    /// Cubo no chao ou pneu murcho seguram o carro daquele lado.
    void Scrape(const CarInput& in, CarOutput& out, int i, float drag)
    {
        Vec3 v = in.Wheels[i].Velocity;
        v.y = 0.f;
        const float speed = v.Len();
        if (speed > 0.05f && Grounded > 0) out.Pushes.push_back({v * (-spec.Mass * drag * Clamp01(speed / 2.f) / speed), in.Hubs[i] - in.Up * (spec.WheelRadius * 0.8f)});
    }

    /// Giro medio das rodas inteiras de um eixo; se ele perdeu as duas, vale o do outro.
    float Axle(const CarInput& in, int i) const
    {
        const bool a = Hurt.Tyre(i) != TyreState::Lost, b = Hurt.Tyre(i + 1) != TyreState::Lost;
        if (a && b) return (in.Wheels[i].Omega + in.Wheels[i + 1].Omega) * 0.5f;
        if (a || b) return in.Wheels[a ? i : i + 1].Omega;
        return Hurt.Tyre(i ^ 2) != TyreState::Lost ? in.Wheels[i ^ 2].Omega : in.Wheels[(i ^ 2) + 1].Omega;
    }

    /// 0 a 1: o piloto soltou o volante ou virou contra, querendo sair da derrapagem.
    float Leaving(const CarInput& in) const
    {
        const float against = in.Driver.Steer * Sign(SlipAngle);
        return Lerp(Clamp01(1.f + against * 4.f), Clamp01(against * 2.f - 1.f), Drifting);
    }
    /// 0 a 1: a traseira quer passar da frente sem ninguem ter pedido.
    float Unstable(const CarInput& in) const
    {
        if (ForwardSpeed < 6.f || Grounded < 2 || Dot(in.Spin, in.Up) * SlipAngle >= 0.f) return 0.f;
        return InverseLerp(6.f, 17.f, std::fabs(SlipAngle)) * (1.f - Drifting) * (1.f - Clamp01(in.Driver.Handbrake * 2.f)) * Stability;
    }
    /// Motor nas ultimas: falha em cerca de um quarto do tempo.
    bool Cough() const { uint32_t h = uint32_t(clock * 8.f) * 2654435761u; h ^= h >> 15; return (h & 1023u) > 737u; }

    CarSpec spec;
    float frontBrake = 2300.f, rearBrake = 1500.f, handbrake = 4200.f, steer = 0.f, clock = 0.f, belly = 0.f;
    float opened = 0.f, wasAngle = 0.f, loose = 0.f;
    bool flicked = false;
    float angles[2] = {}, abs[4] = {1.f, 1.f, 1.f, 1.f}, load[4] = {}, pressed[4] = {1.f, 1.f, 1.f, 1.f};
    float extra[4] = {}, sprung[4] = {}, pace[4] = {}, travel[4] = {0.5f, 0.5f, 0.5f, 0.5f}, peakAlong[4] = {0.35f, 0.35f, 0.35f, 0.35f}, peakSide[4] = {0.24f, 0.24f, 0.24f, 0.24f};
    TyreGrip grips[4];
};
}
