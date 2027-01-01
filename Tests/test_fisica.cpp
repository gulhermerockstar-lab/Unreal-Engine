// Cambio, drift, progresso, piloto e carro contra gabaritos tirados do jogo original (Tests/dados/fisica, f32 little-endian),
// e uma volta inteira da IA com um modelo simples de veiculo.
#include "Rally/AiDriver.h"
#include "Rally/CarControl.h"
#include "Rally/Draft.h"
#include "Rally/DriftScore.h"
#include "Rally/RaceProgress.h"
#include "check.h"
#include <algorithm>
#include <cstring>
#include <fstream>
#include <iterator>
using namespace rally;

namespace
{
std::string Folder() { return std::string(RALLY_ROOT) + "/Tests/dados/fisica/"; }
std::vector<char> Bytes(const std::string& name) { std::ifstream f(Folder() + name, std::ios::binary); return {std::istreambuf_iterator<char>(f), {}}; }

struct Sheet
{
    std::vector<float> v;
    size_t at = 0;
    explicit Sheet(const std::string& name) { const std::vector<char> b = Bytes(name); v.resize(b.size() / 4); if (!v.empty()) std::memcpy(v.data(), b.data(), v.size() * 4); CHECK(!v.empty()); }
    bool More() const { return at < v.size(); }
    float F() { return at < v.size() ? v[at++] : 0.f; }
    int I() { return int(F()); }
    bool B() { return F() != 0.f; }
    Vec3 V() { const float x = F(), y = F(), z = F(); return {x, y, z}; }
};

CarSpec ReadSpec(Sheet& s)
{
    CarSpec c;
    for (float* f : {&c.Mass, &c.Torque, &c.Redline, &c.FinalDrive, &c.Front, &c.Grip, &c.Brakes, &c.SteerSlow, &c.SteerFast, &c.Spring, &c.Damper, &c.Travel, &c.AntiRoll, &c.MassHeight, &c.OffRoad}) *f = s.F();
    c.Diesel = s.B(); c.RearEngine = s.B();
    c.Drag = s.F(); c.Downforce = s.F(); c.Cylinders = s.I(); c.Turbo = s.F(); c.ShiftTime = s.F(); c.Spool = s.F(); c.AntiLag = s.B();
    for (float* f : {&c.WheelRadius, &c.HalfTrack, &c.FrontAxle, &c.RearAxle}) *f = s.F();
    c.Wing = s.I();
    for (float* f : {&c.Way.Balance, &c.Way.Inertia, &c.Way.Bite, &c.Way.Slide, &c.Way.BrakeFront, &c.Way.Nose}) *f = s.F();
    for (float& r : c.Ratios) r = s.F();
    return c;
}

const Track& Road()
{
    static Track t;
    static bool ready = false;
    if (!ready)
    {
        const std::vector<char> b = Bytes("pista.rtrk");
        std::string erro;
        ready = Track::Read(reinterpret_cast<const uint8_t*>(b.data()), b.size(), t, erro);
        if (!ready) std::printf("  pista: %s\n", erro.c_str());
        CHECK(ready);
    }
    return t;
}

/// Maior diferenca entre duas series, para o relatorio.
struct Worst { float Most = 0.f; void See(float a, float b) { Most = std::fmax(Most, std::fabs(a - b)); } };

/// Modelo simples: corpo rigido no plano, quatro rodas com giro proprio, curva de pneu com pico e escorregamento combinado,
/// transferencia de peso quase estatica. Serve para provar que os comandos da IA e o CarControl dao uma volta, nao para imitar o Chaos.
struct ToyCar
{
    CarControl Brain;
    Vec3 P, V;
    float Yaw = 0.f, Rate = 0.f, Omega[4] = {}, Ax = 0.f, Ay = 0.f, Distance = 0.f, Lateral = 0.f, Draft = 0.f;

    Vec3 Fwd() const { return {std::sin(Yaw), 0.f, std::cos(Yaw)}; }
    void Place(const Track& t, float d, float lateral)
    {
        const Sample s = t.At(d);
        P = s.Position + s.Right * lateral;
        V = Vec3();
        Yaw = std::atan2(s.Forward.x, s.Forward.z);
        Rate = Ax = Ay = 0.f;
        for (float& o : Omega) o = 0.f;
        Brain.Mend();
        float h;
        t.Project(P.x, P.z, Distance, Lateral, h);
    }
    void Step(float dt, const Track& t, const DriveInput& d, bool engaged, float rain)
    {
        const CarSpec& c = Brain.Spec();
        const Vec3 f = Fwd(), r(f.z, 0.f, -f.x), up(0.f, 1.f, 0.f);
        float h;
        t.Project(P.x, P.z, Distance, Lateral, h);
        P.y = h;
        CarInput in;
        in.Position = P; in.Velocity = V; in.Spin = up * Rate; in.Forward = f; in.Right = r; in.Up = up; in.Engaged = engaged; in.Driver = d; in.Rain = rain; in.Draft = Draft;
        in.RoadLateral = Lateral; in.RoadRight = t.At(Distance).Right;
        const float base = c.FrontAxle - c.RearAxle, mg = c.Mass * 9.81f, high = c.MassHeight + 0.1f;
        for (int i = 0; i < 4; i++)
        {
            WheelInput& w = in.Wheels[i];
            const float side = i % 2 ? 1.f : -1.f;
            w.Grounded = true;
            w.Point = P + r * (side * c.HalfTrack) + f * (i < 2 ? c.FrontAxle : c.RearAxle);
            w.Velocity = V + Cross(in.Spin, w.Point - P);
            w.Omega = Omega[i];
            w.SpringForce = std::fmax(50.f, mg / 4.f + c.Mass * (Ax * high / base * (i < 2 ? -0.5f : 0.5f) - Ay * high / (2.f * c.HalfTrack) * 0.5f * side));
            w.Extension = Clamp(0.5f - (w.SpringForce - mg / 4.f) / (Brain.SpringRate(i) * c.Travel), 0.f, 1.f);
            float wd, wl, wh;
            t.Project(w.Point.x, w.Point.z, wd, wl, wh);
            w.Ground = t.SurfaceAt(wd, wl, w.Point.x, w.Point.z);
            in.Hubs[i] = w.Point + up * c.WheelRadius;
        }
        const CarOutput o = Brain.Step(dt, in);
        constexpr int Sub = 8;
        const float s = dt / Sub;
        const float inertia = c.Mass * (base * base * 2.6f + 4.f * c.HalfTrack * c.HalfTrack) / 12.f * c.Way.Inertia;
        for (int k = 0; k < Sub; k++)
        {
            const Vec3 ff = Fwd(), rr(ff.z, 0.f, -ff.x);
            Vec3 force = o.Force;
            float torque = o.Torque.y;
            for (const CarOutput::Push& q : o.Pushes) { force = force + q.Force; torque += Cross(q.Point - in.Position, q.Force).y; }
            for (int i = 0; i < 4; i++)
            {
                const float a = i < 2 ? o.Steer[i] * Deg2Rad : 0.f;
                const Vec3 ahead = ff * std::cos(a) + rr * std::sin(a), across(ahead.z, 0.f, -ahead.x);
                const Vec3 arm = ff * (i < 2 ? c.FrontAxle : c.RearAxle) + rr * ((i % 2 ? 1.f : -1.f) * c.HalfTrack), v = V + Cross(up * Rate, arm);
                const float vx = Dot(v, ahead), vy = Dot(v, across), run = std::fmax(3.f, std::fabs(vx));
                const TyreGrip& g = o.Grip[i];
                const float sx = (Omega[i] * c.WheelRadius - vx) / (run * g.PeakAlong), sy = -vy / (run * g.PeakSide), n = std::sqrt(sx * sx + sy * sy);
                auto curve = [](float x, float slide) { return x < 1.f ? x * (2.f - x) : 1.f - (1.f - slide) * Clamp01((x - 1.f) / 1.9f); };
                const float load = in.Wheels[i].SpringForce, nx = n > 1e-4f ? sx / n : 0.f, ny = n > 1e-4f ? sy / n : 0.f;
                const float fx = load * g.Along * curve(n, g.SlideAlong) * nx, fy = load * g.Across * curve(n, g.SlideSide) * ny;
                const float iw = 0.5f * 20.f * c.WheelRadius * c.WheelRadius + 0.6f;
                float om = Omega[i] + (o.Drive[i] - fx * c.WheelRadius) / iw * s;
                const float stop = o.Brake[i] / iw * s;
                om = std::fabs(om) <= stop ? 0.f : om - Sign(om) * stop;
                // Implicito o bastante para nao oscilar em baixa velocidade.
                const float stiff = load * g.Along * 2.f / (run * g.PeakAlong) * c.WheelRadius * c.WheelRadius / iw * s;
                Omega[i] += (om - Omega[i]) / (1.f + stiff);
                const Vec3 push = ahead * fx + across * fy;
                force = force + push;
                torque += Cross(arm, push).y;
            }
            force.y = 0.f;
            const Vec3 acc = force * (1.f / c.Mass);
            Ax += (Dot(acc, ff) - Ax) * 0.05f; Ay += (Dot(acc, rr) - Ay) * 0.05f;
            V = V + acc * s;
            Rate += torque / inertia * s;
            Yaw += Rate * s;
            P = P + V * s;
        }
    }
};
CarSpec Car(const char* name) { Sheet s(name); return ReadSpec(s); }
}

TEST(CambioIgualAoOriginal)
{
    Sheet s("cambio.f32");
    Worst torque, rpm;
    while (s.More())
    {
        const CarSpec c = ReadSpec(s);
        Drivetrain d;
        d.Configure(c);
        for (int i = 0; i < 900; i++)
        {
            const float thr = s.F(), br = s.F(), om = s.F(), v = s.F(), t = s.F();
            const float mine = d.Step(0.02f, thr, om, v, c.WheelRadius, br);
            torque.See(mine, t);
            NEAR(mine, t, 2.0);
            CHECK(d.Gear() == s.I());
            const float r = s.F(); rpm.See(d.Rpm(), r); NEAR(d.Rpm(), r, 0.5);
            NEAR(d.Boost(), s.F(), 1e-4);
            CHECK(d.OnLimiter() == s.B());
        }
    }
    std::printf("  maior diferenca: torque %.3g Nm, giro %.3g rpm\n", double(torque.Most), double(rpm.Most));
}

TEST(DriftIgualAoOriginal)
{
    Sheet s("drift.f32");
    DriftScore d;
    int i = 0, paid = 0;
    while (s.More())
    {
        if (i++ == 2500) d.Drop();
        const float sp = s.F(), sl = s.F();
        const int g = s.I(), c = s.I(), mine = d.Step(0.02f, sp, sl, g, true);
        paid += mine;
        CHECK(mine == c);
        NEAR(d.Points, s.F(), 0.05);
        CHECK(d.Multiplier == s.I()); CHECK(d.Total == s.I()); CHECK(d.Coins == s.I()); CHECK(d.Best == s.I());
    }
    CHECK(paid > 0);
}

TEST(ProgressoIgualAoOriginal)
{
    Sheet s("progresso.f32");
    const float length = s.F();
    std::vector<float> gates(size_t(s.I()));
    for (float& g : gates) g = s.F();
    CHECK(gates == Road().Checkpoints());
    RaceProgress p(gates, length, 2);
    bool done = false;
    while (s.More())
    {
        const float d = s.F(), lat = s.F(), sp = s.F();
        CHECK(p.Step(0.05f, d, lat, sp) == s.B());
        CHECK(p.Lap == s.I()); CHECK(p.NextCheckpoint == s.I());
        NEAR(p.Total(), s.F(), 0.01); NEAR(p.LapTime, s.F(), 0.01); NEAR(p.LastLap, s.F(), 0.01);
        NEAR(p.RespawnDistance(), s.F(), 0.01); NEAR(p.LastGate(), s.F(), 0.01); NEAR(p.WrongWaySeconds, s.F(), 0.001);
        done = s.B();
        CHECK(p.Finished == done);
    }
    CHECK(done);
    RaceProgress q(gates, length, 3);
    q.Step(0.1f, 1.f + gates[0], 0.f, 10.f);
    CHECK(q.NextCheckpoint == 1);
    NEAR(q.Rewind(), RaceProgress::GridOffset, 1e-4);
}

TEST(PilotoIgualAoOriginal)
{
    Sheet s("piloto.f32");
    Nature n;
    n.Skill = 0.95f; n.Lane = 1.1f; n.Mood = 0.06f; n.Wander = 1.5f; n.Mistakes = 9.f; n.Reaction = 0.4f; n.Seed = 4242;
    AiDriver ai(Road(), n);
    ai.Rain = 0.5f;
    Worst steer, pedal;
    int asked = 0;
    while (s.More())
    {
        const Vec3 p = s.V(), f = s.V(), v = s.V();
        const float d = s.F(), lat = s.F(), gap = s.F(), gl = s.F();
        const DriveInput o = ai.Step(0.02f, p, f, v, d, lat, gap, gl, 1.02f, 1.1f);
        const float a = s.F(), b = s.F(), c = s.F();
        steer.See(o.Steer, a); pedal.See(o.Throttle, b); pedal.See(o.Brake, c);
        NEAR(o.Steer, a, 0.004); NEAR(o.Throttle, b, 0.004); NEAR(o.Brake, c, 0.004);
        const bool r = s.B();
        CHECK(ai.WantsRespawn() == r);
        asked += r;
    }
    CHECK(asked > 0);
    std::printf("  maior diferenca: volante %.2g, pedais %.2g\n", double(steer.Most), double(pedal.Most));
}

static void CompareCar(const char* file)
{
    Sheet s(file);
    const CarSpec c = ReadSpec(s);
    CarControl k;
    k.Configure(c);
    Worst force, torque, drive, brake, grip;
    int step = 0, hits = 0, lost = 0;
    while (s.More())
    {
        CarInput in;
        in.Position = s.V(); in.Velocity = s.V(); in.Spin = s.V(); in.Forward = s.V(); in.Right = s.V(); in.Up = s.V(); in.RoadRight = s.V();
        in.RoadLateral = s.F(); in.Rain = s.F(); in.Draft = s.F();
        in.Driver.Steer = s.F(); in.Driver.Throttle = s.F(); in.Driver.Brake = s.F(); in.Driver.Handbrake = s.F();
        const Vec3 nose = Vec3(0.1f, 0.f, -1.f).Unit();
        if (step == 200) hits += k.Hurt.Hit(c, {0.6f, 0.5f, 2.f}, nose, 15.f);
        if (step == 330 || step == 450) hits += k.Hurt.Hit(c, {-0.8f, 0.5f, -1.f}, {1.f, 0.f, 0.f}, 24.f);
        for (int i = 0; i < 4; i++)
        {
            WheelInput& w = in.Wheels[i];
            w.Grounded = s.B(); w.Point = s.V(); w.Omega = s.F(); w.SpringForce = s.F(); w.Extension = s.F(); w.Ground = Surface(s.I());
            in.Hubs[i] = s.V(); w.Velocity = s.V();
        }
        const CarOutput o = k.Step(0.02f, in);
        Vec3 f = o.Force, t = o.Torque;
        for (const CarOutput::Push& q : o.Pushes) { f = f + q.Force; t = t + Cross(q.Point - in.Position, q.Force); }
        const Vec3 df = f - s.V(), dt = t - s.V();
        force.See(df.Len(), 0.f); torque.See(dt.Len(), 0.f);
        NEAR(df.Len(), 0.f, 25.0); NEAR(dt.Len(), 0.f, 40.0);
        for (int i = 0; i < 4; i++)
        {
            const float d = s.F(), b = s.F(), along = s.F(), across = s.F(), slide = s.F(), skid = s.F(), load = s.F(), heat = s.F();
            const int tyre = s.I();
            drive.See(o.Drive[i], d); brake.See(o.Brake[i], b);
            NEAR(o.Drive[i], d, 3.0); NEAR(o.Brake[i], b, 3.0);
            // O ajuste fino anda em passos de 1/40: no limite entre dois, um passo de diferenca e aceitavel. Roda no ar guarda a anterior.
            if (in.Wheels[i].Grounded) { grip.See(o.Grip[i].Along, along); NEAR(o.Grip[i].Along, along, 0.04); NEAR(o.Grip[i].Across, across, 0.04); }
            NEAR(o.Wheels[i].Slide, slide, 0.03); NEAR(o.Wheels[i].Skid, skid, 0.01); NEAR(o.Wheels[i].Load, load, 0.01); NEAR(k.Tyres.Heat(i), heat, 0.005);
            CHECK(int(k.Hurt.Tyre(i)) == tyre);
            lost += tyre != 0;
        }
        NEAR(o.Steer[0], s.F(), 0.05); NEAR(o.Steer[1], s.F(), 0.05);
        NEAR(k.Drifting, s.F(), 0.002); NEAR(k.Dug, s.F(), 0.002); NEAR(k.Hurt.Health, s.F(), 1e-4); NEAR(k.Hurt.Overheat, s.F(), 1e-3);
        CHECK(k.Motor.Gear() == s.I());
        NEAR(k.Hurt.Limp(), s.F(), 1.0);
        CHECK(k.AbsActive == s.B()); CHECK(k.TractionActive == s.B());
        step++;
    }
    CHECK(step == 560); CHECK(hits == 3); CHECK(lost > 0);
    std::printf("  maior diferenca: forca %.3g N, giro %.3g Nm, roda %.3g Nm, freio %.3g Nm, aderencia %.2g\n", double(force.Most), double(torque.Most), double(drive.Most), double(brake.Most), double(grip.Most));
}
TEST(CarroCompactoIgualAoOriginal) { CompareCar("carro_compacto.f32"); }
TEST(CarroTracaoTraseiraIgualAoOriginal) { CompareCar("carro_dentuco.f32"); }
TEST(CarroJipeIgualAoOriginal) { CompareCar("carro_cabrito.f32"); }

TEST(DanosPorLado)
{
    const CarSpec c = Car("carro_compacto.f32");
    Damage d;
    CHECK(!d.Hit(c, {0, 0.5f, 2}, {0, 0, -1}, 0.5f));
    d.Grace = 3.f; CHECK(!d.Pierce(1)); d.Grace = 0.f; CHECK(d.Pierce(1));
    CHECK(d.Tyre(1) == TyreState::Burst); NEAR(d.Limp(), 18.f, 1e-4);
    CHECK(d.Broken());
    d.Mend(); CHECK(!d.Broken()); CHECK(d.Limp() > 100.f);
    bool boom = false;
    for (int i = 0; i < 12 && !boom; i++) d.Hit(c, {0, 0.5f, 2}, {0, 0, -1}, 20.f, &boom);
    CHECK(boom); CHECK(d.Wrecked); NEAR(d.Limp(), 0.f, 0);
}

TEST(AderenciaPorPisoEChuva)
{
    CHECK(Grip(Surface::Asphalt, 0) > Grip(Surface::Gravel, 0)); CHECK(Grip(Surface::Gravel, 0) > Grip(Surface::Mud, 0)); CHECK(Grip(Surface::Mud, 0) > Grip(Surface::Ice, 0));
    NEAR(Grip(Surface::Asphalt, 1), 1.22f * 0.83f, 1e-5); CHECK(Grip(Surface::Sand, 1) > Grip(Surface::Sand, 0));
}

TEST(Vacuo)
{
    DraftCar a, b;
    a.Forward = b.Forward = {0, 0, 1}; a.Speed = b.Speed = 30.f; b.Position = {0, 0, 10};
    NEAR(DraftBehind(a, b), 1.f, 1e-5); b.Position.x = 4.f; NEAR(DraftBehind(a, b), 0.f, 1e-5);
    b.Position = {0, 0, 10}; b.Speed = 5.f; NEAR(DraftBehind(a, b), 0.f, 1e-5);
    NEAR(DraftStep(0.5f, 1.f, 0.1f), 0.6f, 1e-5); NEAR(DraftStep(0.5f, 0.f, 0.1f), 0.43f, 1e-5);
}

TEST(FreiaCurvaETransferePeso)
{
    const Track& t = Road();
    ToyCar car;
    car.Brain.Configure(Car("carro_compacto.f32"));
    car.Place(t, 0.f, 0.f);
    DriveInput d; d.Throttle = 1.f;
    float seconds = 0.f;
    while (car.Brain.ForwardSpeed < 27.78f && seconds < 30.f) { const Sample s = t.At(car.Distance + 10.f); d.Steer = Clamp(YawBetween(car.Fwd(), s.Position - car.P) / 21.f, -1.f, 1.f); car.Step(0.02f, t, d, true, 0.f); seconds += 0.02f; }
    std::printf("  0 a 100 km/h: %.1f s\n", double(seconds));
    CHECK(seconds > 3.f && seconds < 15.f);
    d = DriveInput(); d.Brake = 1.f;
    float metres = 0.f, from = car.Brain.ForwardSpeed;
    while (car.Brain.ForwardSpeed > 1.f && metres < 200.f) { car.Step(0.02f, t, d, true, 0.f); metres += car.V.Len() * 0.02f; }
    std::printf("  frenagem de %.0f km/h: %.0f m\n", double(from * 3.6f), double(metres));
    CHECK(metres > 25.f && metres < 90.f);
    CHECK(car.Ax < -2.f);
}

/// Corrida curta: uma volta inteira com 4 pilotos sorteados, sem batidas entre eles.
TEST(VoltaCompletaDaIA)
{
    const Track& t = Road();
    const char* files[] = {"carro_compacto.f32", "carro_dentuco.f32", "carro_cabrito.f32"};
    for (Difficulty level : {Difficulty::Easy, Difficulty::Medium, Difficulty::Hard})
        for (const char* file : files)
        {
            NetRandom dice(77);
            const Nature n = Nature::Draw(dice, level, 1.f);
            AiDriver ai(t, n);
            ToyCar car;
            car.Brain.Configure(Car(file));
            car.Place(t, RaceProgress::GridOffset, n.Lane);
            RaceProgress p(t, 1);
            p.Step(0.f, car.Distance, car.Lateral, 0.f);
            int respawns = 0, off = 0, steps = 0;
            float top = 0.f;
            for (; steps < 50 * 400 && !p.Finished; steps++)
            {
                const DriveInput d = ai.Step(0.02f, car.P, car.Fwd(), car.V, car.Distance, car.Lateral, 99.f, 0.f, 1.f, car.Brain.Spec().Grip);
                car.Step(0.02f, t, d, true, 0.f);
                p.Step(0.02f, car.Distance, car.Lateral, Dot(car.V, t.At(car.Distance).Forward));
                off += std::fabs(car.Lateral) > 7.f;
                top = std::fmax(top, car.Brain.ForwardSpeed);
                if (ai.WantsRespawn()) { respawns++; car.Place(t, p.RespawnDistance(), 0.f); ai.Reset(); }
            }
            CHECK(p.Finished); CHECK(respawns <= 1); CHECK(off < steps / 10);
            CHECK(std::isfinite(car.P.x));
            std::printf("  nivel %d, %-20s volta %.1f s, media %.0f km/h, maxima %.0f km/h, fora da pista %.1f%%, voltou %d\n", int(level), file, double(p.LastLap), double(t.Length() / p.LastLap * 3.6f), double(top * 3.6f), 100.0 * off / steps, respawns);
        }
}
