// O que o exportador gravou, lido pelo C++, tem de dar os mesmos valores do codigo C# original.
// Dados: Content/Data e SourceArt, feitos por Tools/Exporter/run.sh. Gabaritos: SourceArt/Gabaritos.
#include "check.h"
#include "Rally/EngineMix.h"
#include "Rally/Json.h"
#include "Rally/RmshFile.h"
#include "Rally/Track.h"
#include <cstdlib>
#include <fstream>
#include <iterator>

using namespace rally;

namespace
{
bool Load(const std::string& path, std::string& out)
{
    std::ifstream f(std::string(RALLY_ROOT "/") + path, std::ios::binary);
    if (!f) return false;
    out.assign(std::istreambuf_iterator<char>(f), {});
    return true;
}

/// Sem os dados: falha, a nao ser que se tenha pedido SEM_DADOS=1.
bool Need(const std::string& path, std::string& out)
{
    if (Load(path, out)) return true;
    if (std::getenv("SEM_DADOS")) { std::printf("  pulado: falta %s\n", path.c_str()); return false; }
    std::printf("  falta %s\n", path.c_str());
    CHECK(!"arquivo exportado ausente");
    return false;
}

bool NeedJson(const std::string& path, Json& out)
{
    std::string text, erro;
    if (!Need(path, text)) return false;
    const bool ok = Json::Parse(text, out, erro);
    if (!ok) std::printf("  %s: %s\n", path.c_str(), erro.c_str());
    CHECK(ok);
    return ok;
}

bool Maps(std::vector<MapInfo>& maps)
{
    std::string text, erro;
    if (!Need("Content/Data/maps.json", text)) return false;
    CHECK(LoadMaps(text, maps, erro));
    return !maps.empty();
}

bool Mesh(const std::string& name, RmshFile& m)
{
    std::string data, erro;
    if (!Need("SourceArt/Meshes/" + name + ".rmsh", data)) return false;
    const bool ok = RmshFile::Read(reinterpret_cast<const uint8_t*>(data.data()), data.size(), m, erro);
    if (!ok) std::printf("  %s: %s\n", name.c_str(), erro.c_str());
    CHECK(ok);
    return ok;
}

/// Parte da area cujo lado da frente (regra da Unreal) concorda com as normais. flat: sem contar as saias verticais
/// que tapam a fresta entre ladrilhos, porque as normais delas apontam para cima.
double Facing(const RmshFile& m, bool flat = false)
{
    double good = 0.0, all = 0.0;
    for (size_t t = 0; t + 2 < m.Indices.size(); t += 3)
    {
        const RmshVertex &a = m.Vertices[m.Indices[t]], &b = m.Vertices[m.Indices[t + 1]], &c = m.Vertices[m.Indices[t + 2]];
        const auto at = [](const float* p) { return Vec3(p[0], p[1], p[2]); };
        const Vec3 n = Cross(at(c.Position) - at(a.Position), at(b.Position) - at(a.Position));
        const double area = n.Len();
        if (flat && std::fabs(n.z) < 0.01 * area) continue;
        all += area;
        if (Dot(n, at(a.Normal) + at(b.Normal) + at(c.Normal)) > 0.f) good += area;
    }
    return all > 0.0 ? good / all : 0.0;
}

/// "Maps/neve/SM_T_0_0_Ground" -> "Maps/neve/T_0_0_Ground"
std::string File(std::string mesh) { const size_t i = mesh.rfind("SM_"); return i == std::string::npos ? mesh : mesh.erase(i, 3); }
}

TEST(JsonLeitor)
{
    Json j; std::string erro;
    CHECK(Json::Parse(" {\"a\": [1, -2.5e1, 3], \"b\": {\"c\": \"x\\n\\u00e3\\\"\"}, \"d\": true, \"e\": null, \"f\": [] } ", j, erro));
    NEAR(j["a"].N(1), -25.f, 0.f);
    CHECK(j["a"].Numbers.size() == 3);
    CHECK(j["b"]["c"].S() == "x\n\xC3\xA3\"");
    CHECK(j["d"].B() && !j["e"].B() && j["f"].Numbers.empty() && !j.Has("z") && j["z"]["y"].I(7) == 7);
    for (const char* bad : {"", "{", "[1,", "{\"a\"}", "[1] x", "\"abc", "\"\\u12", "\"\\uZZZZ\"", "-", "nul", "{\"a\":1,}"}) CHECK(!Json::Parse(bad, j, erro));
    CHECK(!Json::Parse(std::string(100, '['), j, erro));
}

TEST(MigracaoCarros)
{
    std::string text, erro;
    std::vector<CarSpec> cars;
    Json g;
    if (!Need("Content/Data/cars.json", text) || !NeedJson("SourceArt/Gabaritos/fichas.json", g)) return;
    CHECK(LoadCars(text, cars, erro));
    CHECK(cars.size() == 21 && g["cars"].Items.size() == cars.size());
    for (size_t i = 0; i < cars.size() && i < g["cars"].Items.size(); i++)
    {
        const CarSpec& s = cars[i];
        const Json& w = g["cars"].Items[i];
        CHECK(s.Key == w["Key"].S());
        CHECK(s.Horsepower() == w["Horsepower"].I());
        NEAR(s.TopSpeedKmh(), w["TopSpeedKmh"].F(), 1e-3 * s.TopSpeedKmh());
        NEAR(s.BonnetEye().y, w["BonnetEye"].N(1), 1e-4); NEAR(s.BonnetEye().z, w["BonnetEye"].N(2), 1e-4);
        NEAR(s.SpeedScore(), w["SpeedScore"].F(), 1e-4); NEAR(s.PowerScore(), w["PowerScore"].F(), 1e-4);
        NEAR(s.GripScore(), w["GripScore"].F(), 1e-4); NEAR(s.OffRoadScore(), w["OffRoadScore"].F(), 1e-4);
        CHECK(s.Voice.Rpm.size() == 3 && !s.Exhausts.empty() && s.Eye.y > 0.4f && s.TailZ() < -1.f && s.NoseZ() > 1.f);
        for (int k = 0; k < 60; k++) for (size_t v = 0; v < s.Voice.Rpm.size(); v++)
            NEAR(enginemix::Weight(s.Voice.Rpm, v, 800.f + k * 130.f), w["weights"].N(k * 3 + v), 1e-4);

        RmshFile m;
        const std::string dir = "Cars/" + s.Key;
        if (!Mesh(dir + "_Body", m)) continue;
        // Comprimento da malha em X da Unreal, com folga para para-choque e asa.
        float low = 1e9f, high = -1e9f;
        for (const RmshVertex& p : m.Vertices) { low = std::min(low, p.Position[0]); high = std::max(high, p.Position[0]); }
        CHECK(high >= s.NoseZ() * 100.f - 20.f && high < s.NoseZ() * 100.f + 60.f);
        CHECK(low <= s.TailZ() * 100.f + 20.f && low > s.TailZ() * 100.f - 70.f);
        CHECK(Facing(m) > 0.9);
        for (const char* part : {"_BodyLod", "_WheelL", "_WheelR", "_WheelLLod", "_WheelRLod", "_Interior", "_SteeringWheel"}) { RmshFile q; if (Mesh(dir + part, q)) CHECK(Facing(q) > 0.85); }
        for (const char* voice : {"_0_On", "_1_Off", "_2_On", "_Admissao", "_Mecanica"}) { std::string wav; if (Need("SourceArt/Audio/L_Motor_" + s.Key + voice + ".wav", wav)) CHECK(wav.size() > 4000 && wav.compare(0, 4, "RIFF") == 0); }
    }
    const std::vector<float>& x = g["mix"].Numbers;
    CHECK(x.size() == 64u * 17u);
    for (size_t i = 0; i + 16 < x.size(); i += 17)
    {
        const float a = x[i], b = x[i + 1], c = x[i + 2];
        const float mine[14] = {enginemix::Open(a), enginemix::Shut(a), enginemix::Strength(a, b, c > 0.5f), enginemix::Intake(a, b, c), enginemix::Mechanical(a, b, c), soundmix::Wind(a, b, c), soundmix::Turbo(a),
                                soundmix::Asphalt(a, b, c), soundmix::Loose(a, c), soundmix::Squeal(a, b, c), soundmix::Crash(a * 15.f), soundmix::Duck(a * 20.f), soundmix::Under(a, b), soundmix::Outside(c)};
        for (int k = 0; k < 14; k++) NEAR(mine[k], x[i + 3 + k], 1e-5);
    }
}

TEST(MigracaoPistas)
{
    std::vector<MapInfo> maps;
    if (!Maps(maps)) return;
    CHECK(maps.size() == 9);
    int done = 0;
    for (const MapInfo& m : maps)
    {
        if (!m.Exported) continue;
        std::string data, erro;
        Json g;
        if (!Need("Content/Data/tracks/" + m.Key + ".rtrk", data) || !NeedJson("SourceArt/Gabaritos/" + m.Key + ".json", g)) continue;
        Track t;
        const uint8_t* bytes = reinterpret_cast<const uint8_t*>(data.data());
        CHECK(Track::Read(bytes, data.size(), t, erro));
        done++;
        CHECK(t.Key == m.Key);
        NEAR(t.Length(), m.Length, 1e-2); NEAR(t.Length(), g["length"].F(), 1e-2);
        CHECK(static_cast<int>(t.Checkpoints().size()) == m.Checkpoints);
        const std::vector<float>& at = g["at"].Numbers;
        for (size_t i = 0; i + 6 < at.size(); i += 7)
        {
            const Sample s = t.At(at[i]);
            NEAR(s.Position.x, at[i + 1], 0.01); NEAR(s.Position.y, at[i + 2], 0.01); NEAR(s.Position.z, at[i + 3], 0.01);
            NEAR(s.Forward.x, at[i + 4], 1e-3); NEAR(s.Forward.z, at[i + 5], 1e-3); NEAR(s.Curvature, at[i + 6], 1e-4);
        }
        const std::vector<float>& p = g["project"].Numbers;
        size_t floors = 0, same = 0, points = 0, equal = 0;
        for (size_t i = 0; i + 6 < p.size(); i += 7)
        {
            float d, l, h;
            t.Project(p[i], p[i + 1], d, l, h);
            // No meio do nada dois pontos da pista podem empatar: conta a concordancia. Perto da pista a conta e exata.
            const float gap = std::fabs(Repeat(d - p[i + 2] + t.Length() * 0.5f, t.Length()) - t.Length() * 0.5f);
            const bool near = std::fabs(p[i + 3]) < 20.f;
            points++;
            if (gap < 0.02f && std::fabs(l - p[i + 3]) < 0.02f && std::fabs(h - p[i + 4]) < 0.02f) equal++;
            else if (near) { NEAR(gap, 0.0, 0.02); NEAR(l, p[i + 3], 0.02); NEAR(h, p[i + 4], 0.02); }
            floors++;
            if (static_cast<int>(t.SurfaceAt(p[i + 2], p[i + 3], p[i], p[i + 1])) == static_cast<int>(p[i + 5])) same++;
            NEAR(t.WaterLevel(p[i], p[i + 1]), p[i + 6], p[i + 6] < -1e8f ? 1e3 : 1e-3);
        }
        std::printf("  %-8s projecao %zu/%zu, piso %zu/%zu, %zu estradas a mais\n", m.Key.c_str(), equal, points, same, floors, t.Extra.size());
        CHECK(equal * 1000 >= points * 998);
        CHECK(same * 1000 >= floors * (m.Explore ? 985 : 998)); // no mundo livre o piso do campo vem em quadros de 24 m
        const std::vector<float>& line = g["line"].Numbers;
        for (size_t i = 0; i + 2 < line.size(); i += 3) { NEAR(t.LineOffset(line[i]), line[i + 1], 0.02); NEAR(t.LineSpeed(line[i]), line[i + 2], 0.05); }
        // Cortado ou com sobra, o arquivo e recusado.
        Track broken;
        for (size_t cut : {size_t(3), size_t(40), data.size() / 2, data.size() - 1}) CHECK(!Track::Read(bytes, cut, broken, erro));
        data += 'x';
        CHECK(!Track::Read(reinterpret_cast<const uint8_t*>(data.data()), data.size(), broken, erro));
    }
    CHECK(done >= 1 || std::getenv("SEM_DADOS"));
}

TEST(MigracaoCenarios)
{
    std::vector<MapInfo> maps;
    if (!Maps(maps)) return;
    for (const MapInfo& m : maps)
    {
        if (!m.Exported) continue;
        std::string text, erro, data;
        WorldData w;
        Track t;
        if (!Need("Content/Data/worlds/" + m.Key + ".json", text) || !Need("Content/Data/tracks/" + m.Key + ".rtrk", data)) continue;
        CHECK(LoadWorld(text, w, erro));
        CHECK(Track::Read(reinterpret_cast<const uint8_t*>(data.data()), data.size(), t, erro));
        size_t grounds = 0, roads = 0, points = 0;
        std::vector<char> seen(w.Breakables.size() + 1, 0);
        double worst = 0.0;
        for (size_t i = 0; i < w.Pieces.size(); i++)
        {
            const WorldPiece& p = w.Pieces[i];
            grounds += p.Kind == "ground"; roads += p.Kind == "road";
            const bool breaks = p.Kind == "props" || p.Kind == "signs" || p.Kind == "rails";
            // Todas as que tem quebraveis, e uma parte do resto.
            if (!breaks && i % 7 != 0) continue;
            RmshFile r;
            if (!Mesh(File(p.Mesh), r)) continue;
            if (p.Kind == "ground" || p.Kind == "road") CHECK(Facing(r, true) > 0.999);
            float low = 1e9f;
            for (const RmshVertex& v : r.Vertices)
            {
                low = std::min(low, v.Position[2]);
                if (breaks && v.Uv1[0] > 0.5f)
                {
                    const size_t id = static_cast<size_t>(v.Uv1[0] + 0.5f);
                    CHECK(id < seen.size());
                    if (id < seen.size()) { seen[id] = 1; if (static_cast<size_t>(w.Breakables[id - 1].Piece) != i) { CHECK(!"quebravel na malha errada"); break; } }
                }
                // A malha da estrada assenta no perfil que o codigo calcula: prova eixos, unidade e alturas.
                if (p.Kind == "road" && p.Mesh.find("SM_R_0_") != std::string::npos && std::fabs(v.Uv0[0]) < 6.01f)
                {
                    float d, l, h;
                    const float x = v.Position[1] * 0.01f, z = v.Position[0] * 0.01f;
                    t.Project(x, z, d, l, h);
                    worst = std::max(worst, std::fabs(double(h + t.RoadProfile(l) - v.Position[2] * 0.01f)));
                    points++;
                }
            }
            CHECK(low > -30000.f);
        }
        size_t lost = 0;
        for (size_t i = 0; i < w.Breakables.size(); i++) { CHECK(w.Breakables[i].Id == static_cast<int>(i) + 1); lost += !seen[i + 1]; }
        std::printf("  %-8s %zu pecas, %zu quebraveis (%zu sem vertices), estrada: erro maximo %.3f m em %zu vertices\n", m.Key.c_str(), w.Pieces.size(), w.Breakables.size(), lost, worst, points);
        CHECK(lost == 0 && grounds > 10 && roads > 5 && points > 100);
        CHECK(worst < 0.12);
        CHECK(!w.Plants.empty());
        for (const PlantKind& k : w.Plants) { RmshFile r; CHECK(!k.Items.empty()); if (Mesh(File(k.Mesh), r)) CHECK(r.Sections.size() == 1); if (k.Tree) { RmshFile a, b; Mesh(File(k.Mesh) + "_Lod", a); Mesh(File(k.Mesh) + "_Lod2", b); CHECK(a.Indices.size() < r.Indices.size()); } }
        std::string last;
        for (const BreakableItem& b : w.Breakables) { CHECK(!b.Boxes.empty() && b.Mass > 0.f); if (b.Model != last) { RmshFile r; Mesh(File(b.Model), r); last = b.Model; } }
    }
}

TEST(RmshRecusaEstragado)
{
    std::string data, erro;
    RmshFile m;
    CHECK(!RmshFile::Read(reinterpret_cast<const uint8_t*>("RMSH"), 4, m, erro));
    if (!Need("SourceArt/Meshes/Cars/compacto_WheelL.rmsh", data)) return;
    const uint8_t* p = reinterpret_cast<const uint8_t*>(data.data());
    CHECK(RmshFile::Read(p, data.size(), m, erro));
    CHECK(!RmshFile::Read(p, data.size() - 1, m, erro));
    const size_t index = 20 + m.Vertices.size() * sizeof(RmshVertex);
    RmshFile q;
    std::memset(&data[index], 0xFF, 4); // indice fora da lista
    CHECK(!RmshFile::Read(reinterpret_cast<const uint8_t*>(data.data()), data.size(), q, erro));
}
