#pragma once
// Leitor de JSON minimo e os carregadores de cars.json, maps.json e worlds/<mapa>.json.
#include "Rally/CarSpec.h"
#include "Rally/MapInfo.h"
#include <cstdlib>
#include <cstring>
#include <map>

namespace rally
{
class Json
{
public:
    enum class Kind : uint8_t { Null, Bool, Number, Text, List, Object };
    Kind Type = Kind::Null;
    double Number = 0.0;
    std::string Text;
    std::vector<Json> Items;
    std::vector<float> Numbers; // lista so de numeros: guardada assim, sem um Json por item
    std::map<std::string, Json> Fields;

    const Json& operator[](const std::string& key) const { const auto i = Fields.find(key); return i == Fields.end() ? Nothing() : i->second; }
    bool Has(const std::string& key) const { return Fields.count(key) != 0; }
    float F(float d = 0.f) const { return Type == Kind::Number ? static_cast<float>(Number) : d; }
    int I(int d = 0) const { return Type == Kind::Number ? static_cast<int>(Number) : d; }
    bool B(bool d = false) const { return Type == Kind::Bool ? Number != 0.0 : d; }
    std::string S(const std::string& d = "") const { return Type == Kind::Text ? Text : d; }
    float N(size_t i, float d = 0.f) const { return i < Numbers.size() ? Numbers[i] : d; }

    /// Devolve falso e explica quando o texto nao e JSON.
    static bool Parse(const std::string& text, Json& out, std::string& erro)
    {
        const char* p = text.c_str();
        const char* const end = p + text.size();
        out = Json();
        if (!Value(p, end, out, 0)) { erro = "JSON invalido perto da posicao " + std::to_string(p - text.c_str()); return false; }
        Space(p, end);
        if (p != end) { erro = "sobrou texto depois do JSON"; return false; }
        return true;
    }

private:
    static const Json& Nothing() { static const Json n; return n; }
    static void Space(const char*& p, const char* end) { while (p < end && (*p == ' ' || *p == '\n' || *p == '\r' || *p == '\t')) p++; }

    static bool Word(const char*& p, const char* end, const char* word)
    {
        const size_t n = std::strlen(word);
        if (static_cast<size_t>(end - p) < n || std::strncmp(p, word, n) != 0) return false;
        p += n;
        return true;
    }

    static bool String(const char*& p, const char* end, std::string& out)
    {
        if (p >= end || *p != '"') return false;
        for (p++; p < end && *p != '"'; p++)
        {
            if (*p != '\\') { out += *p; continue; }
            if (++p >= end) return false;
            switch (*p)
            {
            case 'n': out += '\n'; break;
            case 't': out += '\t'; break;
            case 'r': out += '\r'; break;
            case 'b': out += '\b'; break;
            case 'f': out += '\f'; break;
            case 'u':
            {
                if (end - p < 5) return false;
                unsigned c = 0;
                for (int k = 1; k <= 4; k++)
                {
                    const char h = p[k];
                    c = c * 16 + (h >= '0' && h <= '9' ? h - '0' : h >= 'a' && h <= 'f' ? h - 'a' + 10 : h >= 'A' && h <= 'F' ? h - 'A' + 10 : 1000);
                    if (c > 0xFFFF) return false;
                }
                p += 4;
                if (c < 0x80) out += static_cast<char>(c);
                else if (c < 0x800) { out += static_cast<char>(0xC0 | (c >> 6)); out += static_cast<char>(0x80 | (c & 63)); }
                else { out += static_cast<char>(0xE0 | (c >> 12)); out += static_cast<char>(0x80 | ((c >> 6) & 63)); out += static_cast<char>(0x80 | (c & 63)); }
                break;
            }
            default: out += *p; break; // aspas, barra e barra invertida
            }
        }
        if (p >= end) return false;
        p++;
        return true;
    }

    static bool Value(const char*& p, const char* end, Json& out, int depth)
    {
        Space(p, end);
        if (p >= end || depth > 32) return false;
        if (*p == '"') { out.Type = Kind::Text; return String(p, end, out.Text); }
        if (*p == '{')
        {
            out.Type = Kind::Object;
            p++;
            Space(p, end);
            if (p < end && *p == '}') { p++; return true; }
            while (true)
            {
                std::string key;
                Space(p, end);
                if (!String(p, end, key)) return false;
                Space(p, end);
                if (p >= end || *p++ != ':') return false;
                if (!Value(p, end, out.Fields[key], depth + 1)) return false;
                Space(p, end);
                if (p >= end) return false;
                if (*p == ',') { p++; continue; }
                return *p++ == '}';
            }
        }
        if (*p == '[')
        {
            out.Type = Kind::List;
            p++;
            Space(p, end);
            if (p < end && *p == ']') { p++; return true; }
            while (true)
            {
                Json item;
                if (!Value(p, end, item, depth + 1)) return false;
                if (item.Type == Kind::Number) out.Numbers.push_back(static_cast<float>(item.Number)); else out.Items.push_back(std::move(item));
                Space(p, end);
                if (p >= end) return false;
                if (*p == ',') { p++; continue; }
                return *p++ == ']';
            }
        }
        if (Word(p, end, "null")) return true;
        if (Word(p, end, "true")) { out.Type = Kind::Bool; out.Number = 1.0; return true; }
        if (Word(p, end, "false")) { out.Type = Kind::Bool; return true; }
        if (*p != '-' && (*p < '0' || *p > '9')) return false;
        char* stop = nullptr;
        out.Number = std::strtod(p, &stop);
        if (stop == p || stop > end) return false;
        out.Type = Kind::Number;
        p = stop;
        return true;
    }
};

namespace jsonread
{
template <size_t N> void Fill(const Json& j, std::array<float, N>& to) { for (size_t i = 0; i < N && i < j.Numbers.size(); i++) to[i] = j.Numbers[i]; }
template <size_t N> void Fill(const Json& j, std::array<int, N>& to) { for (size_t i = 0; i < N && i < j.Numbers.size(); i++) to[i] = static_cast<int>(j.Numbers[i]); }
inline Vec3 V(const Json& j, const Vec3& d = Vec3()) { return j.Numbers.size() < 3 ? d : Vec3(j.Numbers[0], j.Numbers[1], j.Numbers[2]); }
inline Rgb C(const Json& j) { Rgb c; c.r = j.N(0); c.g = j.N(1); c.b = j.N(2); c.a = j.N(3, 1.f); return c; }
inline Surface Floor(const Json& j, Surface d) { const int i = j.I(-1); return i < 0 || i >= static_cast<int>(Surface::Count) ? d : static_cast<Surface>(i); }
}

inline bool LoadCars(const std::string& text, std::vector<CarSpec>& out, std::string& erro)
{
    Json root;
    out.clear();
    if (!Json::Parse(text, root, erro)) return false;
    for (const Json& j : root["cars"].Items)
    {
        CarSpec s;
        s.Key = j["Key"].S(); s.Brand = j["Brand"].S(); s.Name = j["Name"].S(); s.Kind = j["Kind"].S(); s.Summary = j["Summary"].S();
        s.Price = j["Price"].I();
#define RALLY_F(N) s.N = j[#N].F(s.N);
#define RALLY_I(N) s.N = j[#N].I(s.N);
#define RALLY_B(N) s.N = j[#N].B(s.N);
        RALLY_F(Mass) RALLY_F(Torque) RALLY_F(Redline) RALLY_F(FinalDrive) RALLY_F(Front) RALLY_F(Grip) RALLY_F(Brakes) RALLY_F(SteerSlow) RALLY_F(SteerFast)
        RALLY_F(Spring) RALLY_F(Damper) RALLY_F(Travel) RALLY_F(AntiRoll) RALLY_F(MassHeight) RALLY_F(OffRoad) RALLY_F(Drag) RALLY_F(Downforce)
        RALLY_F(Depth) RALLY_F(Rough) RALLY_F(Turbo) RALLY_F(Loud) RALLY_F(Flames) RALLY_F(ShiftTime) RALLY_F(Spool) RALLY_F(PipeSize) RALLY_F(Tough)
        RALLY_F(WheelRadius) RALLY_F(TyreWidth) RALLY_F(HalfTrack) RALLY_F(FrontAxle) RALLY_F(RearAxle) RALLY_F(Arch) RALLY_F(Lift)
        RALLY_I(Cylinders) RALLY_I(Armor) RALLY_I(Spikes) RALLY_I(Wing)
        RALLY_B(Diesel) RALLY_B(RearEngine) RALLY_B(AntiLag) RALLY_B(Open) RALLY_B(Low) RALLY_B(Street) RALLY_B(Fixed)
#undef RALLY_F
#undef RALLY_I
#undef RALLY_B
        jsonread::Fill(j["Ratios"], s.Ratios);
        jsonread::Fill(j["Cabin"], s.Cabin);
        jsonread::Fill(j["Look"], s.Look);
        const std::vector<float>& keys = j["Keys"].Numbers; // lista corrida, quatro por corte
        for (size_t i = 0; i + 3 < keys.size(); i += 4) s.Keys.push_back({{keys[i], keys[i + 1], keys[i + 2], keys[i + 3]}});
        const std::vector<float>& pipes = j["Exhausts"].Numbers;
        for (size_t i = 0; i + 2 < pipes.size(); i += 3) s.Exhausts.push_back(Vec3(pipes[i], pipes[i + 1], pipes[i + 2]));
        s.ExhaustWay = jsonread::V(j["ExhaustWay"], s.ExhaustWay);
        s.Eye = jsonread::V(j["Eye"]);
        s.SteeringPivotPoint = jsonread::V(j["SteeringPivot"]);
        s.Voice.Rpm = j["VoiceRpm"].Numbers;
        s.Voice.IntakeRpm = j["IntakeRpm"].F(1.f);
        s.Voice.MechanicalRpm = j["MechanicalRpm"].F(1.f);
        const Json& k = j["Way"];
        Kit& w = s.Way;
        w.Balance = k["Balance"].F(w.Balance); w.Inertia = k["Inertia"].F(w.Inertia); w.Bite = k["Bite"].F(w.Bite); w.Slide = k["Slide"].F(w.Slide);
        w.BrakeFront = k["BrakeFront"].F(w.BrakeFront); w.Nose = k["Nose"].F(w.Nose);
        w.Engine = k["Engine"].F(1.f); w.Turbo = k["Turbo"].F(1.f); w.Tyres = k["Tyres"].F(1.f); w.Weight = k["Weight"].F(1.f);
        w.Swap1 = k["Swap1"].S(w.Swap1); w.Swap2 = k["Swap2"].S(w.Swap2);
        w.Cyl1 = k["Cyl1"].I(w.Cyl1); w.Cyl2 = k["Cyl2"].I(w.Cyl2); w.Force1 = k["Force1"].F(w.Force1); w.Force2 = k["Force2"].F(w.Force2);
        if (s.Key.empty() || s.Keys.size() < 2) { erro = "carro sem chave ou sem medidas em cars.json"; out.clear(); return false; }
        out.push_back(std::move(s));
    }
    if (out.empty()) { erro = "cars.json sem carros"; return false; }
    return true;
}

inline bool LoadMaps(const std::string& text, std::vector<MapInfo>& out, std::string& erro)
{
    Json root;
    out.clear();
    if (!Json::Parse(text, root, erro)) return false;
    for (const Json& j : root["maps"].Items)
    {
        MapInfo m;
        m.Key = j["Key"].S(); m.Name = j["Name"].S(); m.Summary = j["Summary"].S();
        m.Price = j["Price"].I(); m.Laps = j["Laps"].I(2); m.Checkpoints = j["Checkpoints"].I(6); m.Hour = j["Hour"].I(3);
        m.Reward = j["Reward"].F(1.f); m.Length = j["Length"].F(); m.Wet = j["Wet"].F(); m.FogDensity = j["FogDensity"].F(m.FogDensity);
        m.Strata = j["Strata"].F(); m.Snow = j["Snow"].F(); m.RockCover = j["RockCover"].F(1.f); m.MountainCover = j["MountainCover"].F(1.f); m.Grass = j["Grass"].F();
        m.Explore = j["Explore"].B(); m.Exported = j["Exported"].B(true); m.Snows = j["Snows"].B(); m.Cycle = j["Cycle"].B(); m.Neon = j["Neon"].B();
        m.Lake = j["Lake"].B(); m.Water = j["Water"].B(); m.Sea = j["Sea"].B();
        m.Road = jsonread::Floor(j["Road"], m.Road); m.Ground = jsonread::Floor(j["Ground"], m.Ground); m.Patch = jsonread::Floor(j["Patch"], m.Patch);
        m.Blend = static_cast<GroundBlendKind>(ClampInt(j["Blend"].I(), 0, 4));
        m.Trees = static_cast<TreeKind>(ClampInt(j["Trees"].I(), 0, 6));
#define RALLY_C(N) m.N = jsonread::C(j[#N]);
        RALLY_C(Fog) RALLY_C(FogSun) RALLY_C(Dust) RALLY_C(LooseA) RALLY_C(LooseB) RALLY_C(RoadA) RALLY_C(RoadB) RALLY_C(PatchA) RALLY_C(PatchB)
        RALLY_C(BlendA) RALLY_C(BlendB) RALLY_C(AltA) RALLY_C(AltB) RALLY_C(RockTop) RALLY_C(Mountain) RALLY_C(Stone) RALLY_C(Leaf) RALLY_C(ShrubLeaf) RALLY_C(GrassLeaf)
#undef RALLY_C
        for (size_t i = 0; i < 4; i++) m.Area[i] = j["Area"].N(i);
        if (m.Key.empty()) { erro = "mapa sem chave em maps.json"; out.clear(); return false; }
        out.push_back(std::move(m));
    }
    if (out.empty()) { erro = "maps.json sem mapas"; return false; }
    return true;
}

// ------------------------------------------------------------ cenario (Content/Data/worlds/<mapa>.json)
/// Uma malha parada do cenario. Os vertices ja estao no lugar: o componente fica na origem.
struct WorldPiece
{
    std::string Mesh;    // relativo a /Game/Gerado, ex.: "Maps/neve/SM_T_3_4_Ground"
    std::string Kind;    // ground, road, street, city, props, rocks, water, mountains, gate, signs, rails
    Vec3 Center;         // metros
    float Radius = 0.f;
    Surface Floor = Surface::Asphalt; // so nas estradas: o piso diz as cores (Road ou Alt de MapInfo)
    float Range = 0.f;   // ate que distancia o original a desenhava, em metros; 0 = sempre
};

struct Placed { Vec3 Position, Scale; float Yaw = 0.f; }; // guinada em graus
struct PlantKind { std::string Mesh; bool Tree = false; std::vector<Placed> Items; };
struct SolidBox { Vec3 Center, Size; float Yaw = 0.f; };

enum class BreakWay : uint8_t { Fling, Shatter, Topple, Push };
/// Objeto que cede. Na malha da peca Piece os vertices dele tem uv1.x = Id. Model e a mesma forma, solta, com a origem na base.
struct BreakableItem
{
    int Id = 0, Piece = 0, Pieces = 1;
    BreakWay How = BreakWay::Fling;
    float Strength = 0.f, Mass = 0.f, Yaw = 0.f, Size = 1.f;
    bool Thin = false;
    Vec3 Position;
    std::string Model;
    std::vector<SolidBox> Boxes;
};
struct LampPoint { Vec3 Position; Rgb Color; float Radius = 0.f, Power = 0.f; };

struct WorldData
{
    std::vector<WorldPiece> Pieces;
    std::vector<PlantKind> Plants;
    std::vector<SolidBox> Solids;          // firmes, sem contar terreno, predios e pedras, que colidem pela malha
    std::vector<BreakableItem> Breakables; // ordenados por Id, a partir de 1
    std::vector<LampPoint> Lamps;
};

inline std::vector<SolidBox> ReadBoxes(const Json& j)
{
    std::vector<SolidBox> list;
    const std::vector<float>& n = j.Numbers;
    for (size_t i = 0; i + 6 < n.size(); i += 7) { SolidBox b; b.Center = Vec3(n[i], n[i + 1], n[i + 2]); b.Size = Vec3(n[i + 3], n[i + 4], n[i + 5]); b.Yaw = n[i + 6]; list.push_back(b); }
    return list;
}

inline bool LoadWorld(const std::string& text, WorldData& out, std::string& erro)
{
    Json root;
    out = WorldData();
    if (!Json::Parse(text, root, erro)) return false;
    for (const Json& j : root["pieces"].Items)
    {
        WorldPiece p;
        p.Mesh = j["mesh"].S(); p.Kind = j["kind"].S(); p.Center = jsonread::V(j["center"]); p.Radius = j["radius"].F(); p.Range = j["range"].F();
        p.Floor = jsonread::Floor(j["floor"], p.Floor);
        out.Pieces.push_back(std::move(p));
    }
    for (const Json& j : root["plants"].Items)
    {
        PlantKind k;
        k.Mesh = j["mesh"].S(); k.Tree = j["tree"].B();
        const std::vector<float>& n = j["items"].Numbers;
        k.Items.reserve(n.size() / 7);
        for (size_t i = 0; i + 6 < n.size(); i += 7) { Placed t; t.Position = Vec3(n[i], n[i + 1], n[i + 2]); t.Scale = Vec3(n[i + 3], n[i + 4], n[i + 5]); t.Yaw = n[i + 6]; k.Items.push_back(t); }
        out.Plants.push_back(std::move(k));
    }
    out.Solids = ReadBoxes(root["solids"]);
    for (const Json& j : root["breakables"].Items)
    {
        BreakableItem b;
        b.Id = j["id"].I(); b.Piece = j["piece"].I(); b.Pieces = j["pieces"].I(1); b.How = static_cast<BreakWay>(ClampInt(j["how"].I(), 0, 3));
        b.Strength = j["strength"].F(); b.Mass = j["mass"].F(); b.Yaw = j["yaw"].F(); b.Size = j["size"].F(1.f); b.Thin = j["thin"].B();
        b.Position = jsonread::V(j["at"]); b.Model = j["model"].S(); b.Boxes = ReadBoxes(j["boxes"]);
        if (b.Piece < 0 || b.Piece >= static_cast<int>(out.Pieces.size())) { erro = "quebravel sem malha em worlds/*.json"; return false; }
        out.Breakables.push_back(std::move(b));
    }
    const std::vector<float>& l = root["lamps"].Numbers;
    for (size_t i = 0; i + 7 < l.size(); i += 8) { LampPoint p; p.Position = Vec3(l[i], l[i + 1], l[i + 2]); p.Color.r = l[i + 3]; p.Color.g = l[i + 4]; p.Color.b = l[i + 5]; p.Radius = l[i + 6]; p.Power = l[i + 7]; out.Lamps.push_back(p); }
    if (out.Pieces.empty()) { erro = "cenario sem malhas"; return false; }
    return true;
}
}
