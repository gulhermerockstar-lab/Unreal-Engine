// Economia, pecas, conta, save e toque. Tests/dados/perfil.txt foi gerado rodando o codigo C# do jogo original.
#include "check.h"
#include "Rally/ProfileData.h"
#include "Rally/SaveFile.h"
#include "Rally/TouchLayout.h"
#include <fstream>
using namespace rally;

namespace
{
using Row = std::vector<std::string>;
std::string Plain(const std::string& s)
{
    std::string o;
    for (size_t i = 0; i < s.size(); ++i) { if (s[i] != '\\') o += s[i]; else { const char c = s[++i]; o += c == 'n' ? '\n' : c == 't' ? '\t' : c; } }
    return o;
}
const std::vector<Row>& Golden()
{
    static std::vector<Row> rows;
    if (rows.empty())
    {
        std::ifstream f(std::string(RALLY_ROOT) + "/Tests/dados/perfil.txt");
        for (std::string line; std::getline(f, line);) { Row r = text::Split(line, '\t'); for (auto& x : r) x = Plain(x); rows.push_back(r); }
    }
    return rows;
}
float Real(const std::string& s) { return std::strtof(s.c_str(), nullptr); }
int Whole(const std::string& s) { return std::atoi(s.c_str()); }

struct World { std::vector<CarSpec> Cars; std::vector<MapInfo> Maps; };
const World& Game()
{
    static World g;
    if (!g.Cars.empty()) return g;
    for (const Row& r : Golden())
    {
        if (r[0] == "car")
        {
            CarSpec c;
            c.Key = r[1]; c.Price = Whole(r[2]); c.Wing = Whole(r[4]);
            const Row look = text::Split(r[3], ',');
            for (size_t i = 0; i < 6; ++i) c.Look[i] = Whole(look[i]);
            c.Way.Engine = Real(r[5]); c.Way.Turbo = Real(r[6]); c.Way.Tyres = Real(r[7]); c.Way.Weight = Real(r[8]);
            c.Way.Swap1 = r[9]; c.Way.Swap2 = r[10]; c.Way.Cyl1 = Whole(r[11]); c.Way.Cyl2 = Whole(r[12]); c.Way.Force1 = Real(r[13]); c.Way.Force2 = Real(r[14]);
            g.Cars.push_back(c);
        }
        else if (r[0] == "stock")
        {
            CarSpec& c = g.Cars.back();
            float* const f[] = {&c.Mass, &c.Torque, &c.Redline, &c.FinalDrive, &c.Grip, &c.Brakes, &c.Damper, &c.AntiRoll, &c.MassHeight, &c.OffRoad, nullptr, &c.Depth, &c.Rough, &c.Turbo, &c.Loud, &c.Flames, &c.ShiftTime, &c.Spool, &c.PipeSize};
            for (size_t i = 0; i < 19; ++i) if (f[i]) *f[i] = Real(r[i + 1]);
            c.Cylinders = Whole(r[11]); c.Diesel = r[20] == "1"; c.AntiLag = r[21] == "1";
        }
        else if (r[0] == "map") { MapInfo m; m.Key = r[1]; m.Price = Whole(r[2]); m.Laps = Whole(r[3]); m.Reward = Real(r[4]); g.Maps.push_back(m); }
    }
    return g;
}
}

TEST(PerfilPecasIguaisAoOriginal)
{
    const World& g = Game();
    CHECK(g.Cars.size() == 21 && g.Maps.size() == 9);
    for (const Row& r : Golden())
    {
        if (r[0] == "part")
        {
            const CarSpec& c = g.Cars[static_cast<size_t>(Whole(r[1]))];
            const int p = Whole(r[2]), l = Whole(r[3]);
            CHECK(CarParts::Price(c, p, l) == Whole(r[4]));
            CHECK(CarParts::LevelName(c, p, l) == r[5]);
            CHECK(CarParts::Effect(c, p, l) == r[6]);
        }
        else if (r[0] == "apply")
        {
            const CarSpec s = CarParts::Load(r[2]).Apply(g.Cars[static_cast<size_t>(Whole(r[1]))]);
            const float v[] = {s.Mass, s.Torque, s.Redline, s.FinalDrive, s.Grip, s.Brakes, s.Damper, s.AntiRoll, s.MassHeight, s.OffRoad, static_cast<float>(s.Cylinders), s.Depth, s.Rough, s.Turbo, s.Loud, s.Flames, s.ShiftTime, s.Spool, s.PipeSize};
            for (size_t i = 0; i < 19; ++i) NEAR(v[i], Real(r[i + 3]), 1e-5f * (1.f + std::fabs(v[i])));
            CHECK(s.Diesel == (r[22] == "1") && s.AntiLag == (r[23] == "1"));
        }
        else if (r[0] == "look") CHECK(CarLook::Load(r[2], g.Cars[static_cast<size_t>(Whole(r[1]))]).Save() == r[3]);
        else if (r[0] == "names") CHECK(text::Join(nicknames::Draw(static_cast<int>(g.Cars.size()), Whole(r[1])), ';') == r[2]);
        else if (r[0] == "reward") CHECK(ProfileData::Reward(Whole(r[2]), g.Maps[static_cast<size_t>(Whole(r[1]))], static_cast<Difficulty>(Whole(r[3])), r[4] == "1", Whole(r[5]), Whole(r[6])) == Whole(r[7]));
    }
}

/// O mesmo roteiro de 1500 acoes em dois aparelhos com a mesma conta: moedas e texto da conta iguais, letra por letra.
TEST(PerfilRoteiroIgualAoOriginal)
{
    const World& g = Game();
    ProfileData dev[3];
    ProfileData* p = dev;
    std::string bank, sent;
    int line = 0, wrong = 0;
    for (const Row& r : Golden())
    {
        ++line;
        const std::string& op = r[0];
        auto n = [&r](size_t i) { return Whole(r[i]); };
        bool ok = true;
        if (op == "dev") p = &dev[n(1)];
        else if (op == "set") { if (r[2] == "i") p->Store.SetInt(r[1], n(3)); else p->Store.SetText(r[1], r[3]); }
        else if (op == "load") p->Load(g.Cars, g.Maps);
        else if (op == "buycar") ok = p->BuyCar(n(1)) == (r[2] == "1");
        else if (op == "buymap") ok = p->BuyMap(n(1)) == (r[2] == "1");
        else if (op == "buypart") ok = p->BuyPart(n(1), n(2), n(3)) == (r[4] == "1");
        else if (op == "fit") p->FitPart(n(1), n(2), n(3));
        else if (op == "earn") p->Earn(n(1), r[2] == "1");
        else if (op == "look+") { p->Look(n(1)).Step(n(2), n(3)); p->SaveLook(n(1)); }
        else if (op == "savelook") p->SaveLook(n(1));
        else if (op == "reset") p->ResetLook(n(1));
        else if (op == "pick") p->PickCar(n(1));
        else if (op == "pickmap") p->PickMap(n(1));
        else if (op == "level") p->SetLevel(static_cast<Difficulty>(n(1)));
        else if (op == "steps") { p->StepRivals(1); p->StepLaps(-1); }
        else if (op == "volume") { p->SetVolume(Real(r[1]), true); p->SetEngineVolume(1.f - Real(r[1]), true); }
        else if (op == "record") { p->TryLap(n(1), Real(r[3])); p->TryRace(n(1), n(2), Real(r[3])); }
        else if (op == "flush") p->Flush();
        else if (op == "bank") bank = r[1] == "1" ? sent : "";
        else if (op == "enter") ok = p->EnterAccount(r[1], n(2), r[3] == "@" ? bank : r[3]) == (r[4] == "1");
        else if (op == "send") { sent = p->Send(); ok = static_cast<int>(sent.size()) == n(1) && Prefs::Crc(sent) == static_cast<uint32_t>(std::strtoul(r[2].c_str(), nullptr, 10)); }
        else if (op == "saved") p->MarkSaved(n(1), r[2] == "1");
        else if (op == "leave") p->LeaveAccount();
        else if (op == "state")
        {
            const std::string x = p->Export();
            ok = p->Coins() == n(1) && static_cast<int>(x.size()) == n(2) && Prefs::Crc(x) == static_cast<uint32_t>(std::strtoul(r[3].c_str(), nullptr, 10));
            // Gravar e ler o arquivo nao muda nada.
            ProfileData back;
            CHECK(back.Store.Decode(p->Store.Encode()));
            back.Load(g.Cars, g.Maps);
            CHECK(back.Export() == x && back.Coins() == p->Coins());
        }
        else continue;
        CHECK(ok);
        if (!ok && ++wrong == 5) { std::printf("  linha %d: %s\n", line, op.c_str()); return; }
    }
}

TEST(PerfilComecoEMoedas)
{
    const World& g = Game();
    ProfileData p;
    int commits = 0;
    p.OnCommit = [&commits] { ++commits; };
    p.Load(g.Cars, g.Maps);
    CHECK(p.Coins() == 500 && p.Car() == 0 && p.OwnsCar(0) && p.OwnsMap(0) && !p.OwnsCar(1));
    CHECK(!p.OwnsCar(-1) && !p.BuyCar(99) && !p.BuyMap(-1) && !p.BuyPart(0, 9, 1));
    CHECK(!p.BuyPart(0, CarParts::Engine, 4) && p.Coins() == 500);
    CHECK(p.BuyPart(0, CarParts::Engine, 1) && p.Coins() == 0 && commits > 0);
    CHECK(!p.BuyPart(0, CarParts::Engine, 1));
    p.Infinite = true;
    CHECK(p.BuyCar(1) && p.Coins() == 0 && p.OwnsCar(1));
    CHECK(p.TryLap(0, 70.f) && !p.TryLap(0, 71.f) && p.TryLap(0, 69.f) && !p.TryLap(0, 0.f));
    NEAR(p.BestLap(0), 69.f, 1e-6);
    CHECK(p.Pending());
    p.DrawNames();
    CHECK(p.CarName(3).size() > 3 && !p.CarShop(3).empty());
}

TEST(SaveEstragadoERecusado)
{
    Prefs a;
    a.SetText("texto=com\\sinais", "linha 1\nlinha=2\\fim\r");
    a.SetInt("n", -2147483647 - 1);
    a.SetFloat("f", 0.1f);
    const std::string file = a.Encode();
    Prefs b;
    CHECK(b.Decode(file) && b.Text("texto=com\\sinais") == "linha 1\nlinha=2\\fim\r" && b.Int("n") == -2147483647 - 1 && b.Float("f") == 0.1f);
    CHECK(b.Int("f", 7) == 7); // outro tipo
    for (size_t i = 0; i < file.size(); ++i)
    {
        std::string bad = file;
        bad[i] = static_cast<char>(bad[i] ^ 1);
        Prefs c;
        c.SetInt("antes", 1);
        // Letra trocada no cabecalho pode dar o mesmo numero (maiuscula); no resto, nunca.
        if (!c.Decode(bad)) CHECK(c.Int("antes") == 1); else CHECK(c.Text("texto=com\\sinais") == b.Text("texto=com\\sinais"));
        Prefs d;
        CHECK(!d.Decode(file.substr(0, i)));
    }
    Prefs empty;
    CHECK(empty.Decode(Prefs().Encode()) && empty.Size() == 0);
}

TEST(ToqueCabeNaTelaEGrava)
{
    TouchLayout t;
    CHECK(static_cast<int>(t.Items.size()) == TouchLayout::Count);
    for (float w : {1440.f, 1920.f, 2400.f, 2600.f})
        for (int i = 0; i < TouchLayout::Count; ++i)
        {
            const TouchLayout::Box b = t.Place(i, w);
            CHECK(b.X >= 0.f && b.Y >= 0.f && b.X + b.W <= w + 0.01f && b.Y + b.H <= 1080.01f);
            // Os que aparecem juntos nao se cobrem.
            for (int k = 0; k < i; ++k)
                for (int s = 0; s < 3; ++s)
                    if (TouchLayout::Shown(i, s, true) && TouchLayout::Shown(k, s, true))
                    {
                        const TouchLayout::Box o = t.Place(k, w);
                        CHECK(b.X >= o.X + o.W || o.X >= b.X + b.W || b.Y >= o.Y + o.H || o.Y >= b.Y + b.H);
                    }
        }
    const TouchLayout::Box gas = t.Place(TouchLayout::Gas, 1920.f);
    NEAR(gas.X, 1920.f - 44.f - 170.f, 0.01);
    NEAR(gas.Y + gas.H, 1040.f, 0.01);
    t.Drag(TouchLayout::Brake, -100.f, -50.f, 1920.f);
    t.Resize(TouchLayout::Brake, 0.2f);
    t.Drag(TouchLayout::Pause, 900.f, -900.f, 1920.f);
    t.Alpha = 0.6f;
    ControlOptions o;
    o.Sensitivity = 1.25f; o.Steering = 1;
    const std::string saved = t.Save(o);
    CHECK(saved.size() <= 700);
    TouchLayout u;
    u.Load(saved);
    for (int i = 0; i < TouchLayout::Count; ++i) { NEAR(u.Items[i].X, t.Items[i].X, 0.06); NEAR(u.Items[i].Y, t.Items[i].Y, 0.06); NEAR(u.Items[i].Size, t.Items[i].Size, 1e-3); }
    NEAR(u.Alpha, 0.6f, 1e-4);
    ControlOptions q;
    CHECK(q.Read(saved) && q.Steering == 1);
    NEAR(q.Sensitivity, 1.25f, 1e-4);
    // Texto do jogo original (Alpha|NOME:x:y:tamanho|#opcoes) e lixo.
    u.Load("0.5|ACELERADOR:-200:300:1.2|FREIO:x:1:1|NADA:1:1:1|#0.8;0.1;1;2;0;1");
    NEAR(u.Items[TouchLayout::Gas].X, -200.f, 1e-4);
    NEAR(u.Items[TouchLayout::Brake].X, u.Items[TouchLayout::Brake].HomeX, 1e-4);

    ProfileData p;
    p.Load(Game().Cars, Game().Maps);
    p.SaveControls(saved);
    o.Steering = 2;
    p.SaveOptions(o);
    CHECK(p.Options().Steering == 2);
    u.Load(p.Controls());
    NEAR(u.Items[TouchLayout::Brake].Size, 1.2f, 1e-3);
}

TEST(ToqueVariosDedos)
{
    const TouchLayout t;
    const float w = 2400.f, dt = 1.f / 60.f;
    TouchPad pad;
    const TouchLayout::Box wheel = t.Place(TouchLayout::Wheel, w), gas = t.Place(TouchLayout::Gas, w), brake = t.Place(TouchLayout::Brake, w);
    CHECK(pad.Down(0, wheel.CenterX(), wheel.Y + 20.f, t, w, 0, false) == TouchLayout::Wheel);
    CHECK(pad.Down(1, gas.CenterX(), gas.CenterY(), t, w, 0, false) == TouchLayout::Gas);
    CHECK(pad.Down(2, brake.CenterX(), brake.CenterY(), t, w, 0, false) == TouchLayout::Brake);
    CHECK(pad.Down(3, w * 0.5f, 500.f, t, w, 0, false) == -1);
    const TouchLayout::Box up = t.Place(TouchLayout::GearUp, w);
    CHECK(pad.Down(4, up.CenterX(), up.CenterY(), t, w, 0, false) == -1 && pad.Down(4, up.CenterX(), up.CenterY(), t, w, 0, true) == TouchLayout::GearUp);
    pad.Move(0, wheel.X + wheel.W - 20.f, wheel.CenterY()); // um quarto de volta a direita
    for (int i = 0; i < 60; ++i) pad.Step(dt, 0, 1.f, 0.f);
    NEAR(pad.WheelAngle, 90.f, 0.5);
    CHECK(pad.Steer > 0.75f && pad.Steer < 0.85f);
    NEAR(pad.Gas, (0.5f - 0.06f) / 0.84f, 0.01);
    NEAR(pad.Brake, 1.f, 1e-4);
    pad.Move(3, w * 0.5f + 300.f, 500.f);
    NEAR(pad.LookX, 100.f, 0.01);
    CHECK(pad.Parked);
    for (int f = 0; f < 5; ++f) pad.Up(f, 1.f);
    for (int i = 0; i < 60; ++i) pad.Step(dt, 0, 1.f, 0.f);
    CHECK(pad.Steer == 0.f && pad.Gas == 0.f && pad.Brake == 0.f);
    // Dois toques rapidos na tela livre centralizam a camera.
    for (float at : {2.f, 2.3f}) { pad.Down(0, w * 0.5f, 500.f, t, w, 0, false); pad.Up(0, at); }
    CHECK(pad.CenterLook && !pad.Parked);
    // Setas e inclinacao.
    const TouchLayout::Box left = t.Place(TouchLayout::Left, w);
    pad.Down(0, left.CenterX(), left.CenterY(), t, w, 1, false);
    for (int i = 0; i < 60; ++i) pad.Step(dt, 1, 1.f, 0.f);
    NEAR(pad.Steer, -1.f, 1e-4);
    pad.Reset();
    for (int i = 0; i < 60; ++i) pad.Step(dt, 2, 1.f, 1.f);
    CHECK(pad.Steer == 0.f);
    for (int i = 0; i < 120; ++i) pad.Step(dt, 2, 1.f, 40.f);
    NEAR(pad.Steer, 1.f, 0.01);
}
