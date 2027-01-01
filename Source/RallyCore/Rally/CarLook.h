#pragma once
// Visual de cada carro (CarLook, em CarSpec.cs do original). O texto gravado e o mesmo: vai para a conta e volta.
#include "Rally/CarSpec.h"
#include "Rally/Types.h"
#include <climits>
#include <cstdio>
#include <cstdlib>
#include <string>
#include <vector>

namespace rally
{
/// Ajudas de texto com as mesmas regras do C#, sem excecoes.
namespace text
{
inline std::vector<std::string> Split(const std::string& s, char by)
{
    std::vector<std::string> out;
    size_t from = 0;
    for (;;)
    {
        const size_t at = s.find(by, from);
        out.push_back(s.substr(from, at == std::string::npos ? std::string::npos : at - from));
        if (at == std::string::npos) return out;
        from = at + 1;
    }
}

inline std::string Join(const std::vector<std::string>& all, char by)
{
    std::string s;
    for (size_t i = 0; i < all.size(); ++i) { if (i) s += by; s += all[i]; }
    return s;
}

/// Como int.TryParse: aceita espacos em volta e sinal; recusa sobra de texto e numero que nao cabe.
inline bool Int(const std::string& s, int& out)
{
    size_t a = 0, b = s.size();
    auto space = [](char c) { return c == ' ' || (c >= 9 && c <= 13); };
    while (a < b && space(s[a])) ++a;
    while (b > a && space(s[b - 1])) --b;
    bool minus = false;
    if (a < b && (s[a] == '-' || s[a] == '+')) minus = s[a++] == '-';
    if (a == b) return false;
    long long v = 0;
    for (; a < b; ++a)
    {
        if (s[a] < '0' || s[a] > '9') return false;
        v = v * 10 + (s[a] - '0');
        if (v > 2147483648LL) return false;
    }
    if (minus) v = -v;
    if (v > INT_MAX) return false;
    out = static_cast<int>(v);
    return true;
}

inline bool Float(const std::string& s, float& out)
{
    if (s.empty()) return false;
    char* end = nullptr;
    const float v = std::strtof(s.c_str(), &end);
    if (end == s.c_str() || *end != 0 || !std::isfinite(v)) return false;
    out = v;
    return true;
}

/// Ate "places" casas, sem zeros a direita: o "0.###" do C#.
inline std::string Short(float v, int places)
{
    char b[48];
    std::snprintf(b, sizeof b, "%.*f", places, static_cast<double>(v));
    std::string s = b;
    if (s.find('.') != std::string::npos)
    {
        while (s.back() == '0') s.pop_back();
        if (s.back() == '.') s.pop_back();
    }
    return s == "-0" ? "0" : s;
}

inline bool Starts(const std::string& s, const std::string& with) { return s.compare(0, with.size(), with) == 0; }

/// Mathf.RoundToInt: meio arredonda para o par.
inline int Round(float v) { return static_cast<int>(std::nearbyint(v)); }
}

struct CarLook
{
    int Paint = 0, Finish = 0, Wheel = 0, Rim = 0, Wing = 0, Decal = 0, DecalColor = 0, Number = 7, Light = 0, Height = 1;
    /// Criador de carros. Guardados para nao perder o que a conta ja tem; a montagem de lataria ainda nao existe nesta versao.
    int Nose = 0, Tail = 0, Cab = 0, Kit = 0, Armor = 0, Spikes = 0;

    enum Part { PaintPart, FinishPart, WheelPart, RimPart, WingPart, DecalPart, DecalColorPart, NumberPart, LightPart, HeightPart, EditableParts };
    static constexpr int Donors = 22; // carros em Kit.All mais "original"

    static const std::vector<const char*>& Finishes() { static const std::vector<const char*> v{"BRILHANTE", "METÁLICA", "FOSCA", "PEROLADA", "CROMADA"}; return v; }
    static const std::vector<const char*>& Wheels() { static const std::vector<const char*> v{"SEIS RAIOS", "CINCO RAIOS", "MULTIRRAIOS", "FECHADA", "AÇO"}; return v; }
    static const std::vector<const char*>& Wings() { static const std::vector<const char*> v{"SEM ASA", "DUPLA", "ALTA", "NO TETO", "GIGANTE"}; return v; }
    static const std::vector<const char*>& Decals() { static const std::vector<const char*> v{"NENHUM", "DUAS FAIXAS", "RAIO", "SAIA E BLUSA", "BANDEIRADA", "CHAMAS", "BLOCOS"}; return v; }
    static const std::vector<const char*>& Heights() { static const std::vector<const char*> v{"BAIXA", "NORMAL", "ALTA"}; return v; }
    static const std::vector<const char*>& Lights() { static const std::vector<const char*> v{"BRANCO", "AMARELO", "AZULADO", "VERDE", "ROSA"}; return v; }

    /// Cores em RGB (sRGB, 0 a 1), como no original.
    static const std::vector<Vec3>& Paints()
    {
        static const std::vector<Vec3> v{
            {0.72f, 0.03f, 0.02f}, {0.03f, 0.12f, 0.50f}, {0.85f, 0.45f, 0.03f}, {0.04f, 0.30f, 0.14f}, {0.88f, 0.88f, 0.86f}, {0.03f, 0.03f, 0.035f},
            {0.90f, 0.72f, 0.05f}, {0.02f, 0.45f, 0.52f}, {0.36f, 0.05f, 0.42f}, {0.80f, 0.12f, 0.35f}, {0.42f, 0.44f, 0.47f}, {0.34f, 0.20f, 0.10f}};
        return v;
    }
    static const std::vector<Vec3>& LightColors()
    {
        static const std::vector<Vec3> v{{1.f, 0.97f, 0.90f}, {1.f, 0.76f, 0.24f}, {0.62f, 0.82f, 1.f}, {0.45f, 1.f, 0.55f}, {1.f, 0.50f, 0.80f}};
        return v;
    }
    static const std::vector<Vec3>& Rims()
    {
        static const std::vector<Vec3> v{{0.55f, 0.40f, 0.14f}, {0.60f, 0.61f, 0.63f}, {0.05f, 0.05f, 0.055f}, {0.86f, 0.86f, 0.85f}, {0.62f, 0.05f, 0.03f}, {0.05f, 0.20f, 0.55f}};
        return v;
    }

    Vec3 PaintColor() const { return Paints()[Paint]; }
    Vec3 DecalTint() const { return Paints()[DecalColor]; }
    Vec3 RimColor() const { return Rims()[Rim]; }
    Vec3 LightColor() const { return LightColors()[Light]; }
    /// Quanto a suspensao levanta ou abaixa a carroceria, em metros.
    float Raise() const { return static_cast<float>(Height - 1) * 0.045f; }

    /// Visual de fabrica.
    static CarLook For(const CarSpec& spec)
    {
        CarLook k;
        k.Paint = spec.Look[0]; k.Decal = spec.Look[1]; k.Finish = spec.Look[2]; k.DecalColor = spec.Look[3]; k.Wheel = spec.Look[4]; k.Rim = spec.Look[5];
        k.Wing = spec.Wing;
        return k;
    }

    int* Field(int part)
    {
        int* const all[] = {&Paint, &Finish, &Wheel, &Rim, &Wing, &Decal, &DecalColor, &Number, &Light, &Height, &Nose, &Tail, &Cab, &Kit, &Armor, &Spikes};
        return part >= 0 && part < 16 ? all[part] : nullptr;
    }

    static int CountOf(int part)
    {
        // Pintura, acabamento, roda, cor da roda, asa, adesivo, cor do adesivo, numero, farol, altura | frente, traseira, cabine, kit, blindagem, espinhos.
        static const int n[] = {12, 5, 5, 6, 5, 7, 12, 100, 5, 3, Donors, Donors, Donors, 2, 4, 3};
        return part >= 0 && part < 16 ? n[part] : 0;
    }

    /// Muda uma parte (EditableParts) e da a volta no fim da lista.
    void Step(int part, int way)
    {
        if (part < 0 || part >= EditableParts) return;
        int* f = Field(part);
        const int n = CountOf(part);
        *f = ((*f + way) % n + n) % n;
    }

    static const char* PartName(int part)
    {
        static const char* const names[] = {"PINTURA", "ACABAMENTO", "RODA", "COR DA RODA", "AEROFÓLIO", "ADESIVO", "COR ADESIVO", "NÚMERO", "FARÓIS", "SUSPENSÃO"};
        return part >= 0 && part < EditableParts ? names[part] : "";
    }

    /// Nome do que esta escolhido; vazio nas cores, que a tela mostra como amostra.
    std::string ValueName(int part) const
    {
        switch (part)
        {
        case FinishPart: return Finishes()[Finish];
        case WheelPart: return Wheels()[Wheel];
        case WingPart: return Wings()[Wing];
        case DecalPart: return Decals()[Decal];
        case NumberPart: return std::to_string(Number);
        case LightPart: return Lights()[Light];
        case HeightPart: return Heights()[Height];
        default: return "";
        }
    }

    std::string Save() const
    {
        CarLook c = *this;
        std::string s;
        for (int i = 0; i < 16; ++i) { if (i) s += ','; s += std::to_string(*c.Field(i)); }
        return s;
    }

    /// Valores fora da lista (versao antiga ou texto estragado) voltam ao visual de fabrica.
    static CarLook Load(const std::string& saved, const CarSpec& spec)
    {
        CarLook look = For(spec), read = look;
        const std::vector<std::string> p = text::Split(saved, ',');
        if (p.size() != 10 && p.size() != 16) return look; // 10: gravado antes do criador de carros
        for (int i = 0; i < 16; ++i) { if (i >= 10) *read.Field(i) = 0; }
        for (size_t i = 0; i < p.size(); ++i)
        {
            int v = 0;
            if (!text::Int(p[i], v) || v < 0 || v >= CountOf(static_cast<int>(i))) return look;
            *read.Field(static_cast<int>(i)) = v;
        }
        return read;
    }
};
}
