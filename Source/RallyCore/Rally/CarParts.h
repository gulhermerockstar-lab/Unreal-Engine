#pragma once
// Pecas da oficina (CarParts.cs). Contas e precos iguais aos do original; o quanto cada peca rende vem de CarSpec::Way.
#include "Rally/CarLook.h"
#include "Rally/CarSpec.h"
#include <algorithm>
#include <string>
#include <vector>

namespace rally
{
/// "Owned" e o nivel mais alto comprado e "Fitted" o montado, que pode ser qualquer um ate ele. 0 = de fabrica.
struct CarParts
{
    enum { Engine, Turbo, Exhaust, Gearbox, Tyres, Brakes, Suspension, Weight, Count };
    int Owned[Count] = {}, Fitted[Count] = {};

    static const char* Name(int part)
    {
        static const char* const n[] = {"MOTOR", "TURBO", "ESCAPAMENTO", "CÂMBIO", "PNEUS", "FREIOS", "SUSPENSÃO", "PESO"};
        return n[part];
    }

    static const std::vector<std::vector<const char*>>& Levels()
    {
        static const std::vector<std::vector<const char*>> v{
            {"ORIGINAL", "PREPARADO", "FORJADO", "TROCA: 6 CIL.", "TROCA: V8"}, {"ORIGINAL", "ESPORTIVO", "GRANDE", "BITURBO"},
            {"ORIGINAL", "ESPORTIVO", "RETO", "ANTI-LAG"}, {"ORIGINAL", "ESPORTIVO", "SEQUENCIAL", "DE COMPETIÇÃO"},
            {"ORIGINAIS", "MACIOS", "DE RALLY", "DE COMPETIÇÃO"}, {"ORIGINAIS", "VENTILADOS", "6 PISTÕES"},
            {"ORIGINAL", "ESPORTIVA", "DE COMPETIÇÃO"}, {"ORIGINAL", "ALIVIADO", "FIBRA DE CARBONO"}};
        return v;
    }

    static int Top(int part) { return static_cast<int>(Levels()[part].size()) - 1; }

    static std::string LevelName(const CarSpec& car, int part, int level)
    {
        if (part == Engine && level > 2) return level == 3 ? car.Way.Swap1 : car.Way.Swap2;
        return Levels()[part][level];
    }

    /// Ganho deste carro com a peca, para a ficha da oficina.
    static std::string Effect(const CarSpec& car, int part, int level)
    {
        if (level == 0) return "";
        const Kit& k = car.Way;
        auto percent = [](float gain) { return std::to_string(text::Round((gain - 1.f) * 100.f)); };
        switch (part)
        {
        case Engine: return "+" + percent(EngineGain(k, level)) + "% de força" + (level == 2 ? ", gira mais alto" : level > 2 ? ", ronco de " + std::to_string(level == 3 ? k.Cyl1 : k.Cyl2) + " cilindros" : "");
        case Turbo: return "+" + percent(Gain(TurboForce(level), k.Turbo)) + "% de força" + (level == 1 ? ", assobio" : level == 2 ? ", enche mais devagar" : ", enche rápido");
        case Exhaust: return level == 1 ? "+3% de força, ronco mais forte" : level == 2 ? "+6% de força, estouros e fogo" : "+8% de força, muito fogo";
        case Gearbox: return level == 1 ? "Trocas mais rápidas" : level == 2 ? "Trocas bem rápidas, mais final" : "Trocas instantâneas, mais final";
        case Tyres: return "+" + percent(Gain(TyreGrip(level), k.Tyres)) + "% de aderência" + (level == 2 ? ", melhor na lama" : "");
        case Brakes: return level == 1 ? "Freia 15% mais" : "Freia 30% mais";
        case Suspension: return level == 1 ? "Inclina menos na curva" : "Firme e estável, aterrissa melhor";
        default: return std::to_string(text::Round(6.f * static_cast<float>(level) * k.Weight)) + "% mais leve";
        }
    }

    /// Carro caro usa peca mais cara.
    static int Price(int carPrice, int part, int level)
    {
        static const int prices[Count][5] = {{0, 500, 1200, 2400, 4000}, {0, 400, 1000, 2200, 0}, {0, 250, 600, 1400, 0}, {0, 350, 900, 1900, 0},
                                             {0, 300, 700, 1500, 0}, {0, 250, 700, 0, 0}, {0, 300, 800, 0, 0}, {0, 500, 1300, 0, 0}};
        return text::Round(static_cast<float>(prices[part][level]) * (1.f + static_cast<float>(carPrice) / 12000.f) / 10.f) * 10;
    }
    static int Price(const CarSpec& car, int part, int level) { return Price(car.Price, part, level); }

    /// Proximo nivel a venda, ou -1.
    int Next(int part) const { return Owned[part] < Top(part) ? Owned[part] + 1 : -1; }

    /// Quanto o carro esta preparado, de 0 a 1.
    float Stage() const
    {
        float s = 0.f;
        for (int i = 0; i < Count; ++i) s += static_cast<float>(Fitted[i]) / static_cast<float>(Top(i));
        return s / static_cast<float>(Count);
    }

    /// Pecas de um adversario, em media no nivel pedido. "dice" devolve de 0 a 1.
    template <class Dice> static CarParts Random(float stage, Dice&& dice)
    {
        CarParts p;
        for (int i = 0; i < Count; ++i)
            p.Fitted[i] = p.Owned[i] = ClampInt(text::Round(static_cast<float>(Top(i)) * (stage + (static_cast<float>(dice()) - 0.5f) * 0.5f * std::min(1.f, stage * 4.f))), 0, Top(i));
        return p;
    }

    std::string Save() const
    {
        std::string s;
        for (int v : Owned) s += static_cast<char>('0' + v);
        s += '-';
        for (int v : Fitted) s += static_cast<char>('0' + v);
        return s;
    }

    /// Qualquer coisa fora do formato vira carro de fabrica.
    static CarParts Load(const std::string& s)
    {
        CarParts p;
        if (s.size() != Count * 2 + 1) return p;
        for (int i = 0; i < Count; ++i)
        {
            p.Owned[i] = ClampInt(static_cast<unsigned char>(s[i]) - '0', 0, Top(i));
            p.Fitted[i] = ClampInt(static_cast<unsigned char>(s[Count + 1 + i]) - '0', 0, p.Owned[i]);
        }
        return p;
    }

    /// Ficha do carro com as pecas montadas.
    CarSpec Apply(const CarSpec& stock) const
    {
        CarSpec s = stock;
        const int e = Fitted[Engine], t = Fitted[Turbo], x = Fitted[Exhaust], g = Fitted[Gearbox], w = Fitted[Weight], b = Fitted[Suspension];
        const Kit& k = stock.Way;
        s.Torque *= EngineGain(k, e) * Gain(TurboForce(t), k.Turbo) * ExhaustForce(x);
        s.Redline += e == 1 ? 200.f : e == 2 ? 600.f : e == 3 ? 400.f : 0.f;
        // Troca de motor: muda o numero de cilindros, o ronco e um pouco do peso.
        if (e == 3) { s.Cylinders = k.Cyl1; s.Depth = std::max(stock.Depth, 1.05f); s.Rough = k.Cyl1 == 8 ? 0.8f : 0.22f; s.Mass += 25.f; }
        else if (e == 4) { s.Cylinders = k.Cyl2; s.Depth = std::max(stock.Depth, k.Cyl2 == 8 ? 1.45f : 1.2f); s.Rough = k.Cyl2 == 8 ? 0.95f : 0.35f; s.Mass += 60.f; }
        if (e >= 3) s.Diesel = (e == 3 ? k.Swap1 : k.Swap2).find("DIESEL") != std::string::npos;
        s.Turbo = t == 0 ? stock.Turbo : std::max(stock.Turbo, 0.6f) + 0.35f * static_cast<float>(t);
        s.Spool = t == 2 ? 0.95f : t == 3 ? 2.6f : 1.6f;
        s.Loud = x == 0 ? 0.f : 0.25f + 0.25f * static_cast<float>(x);
        s.Flames = x == 0 ? 0.25f : x == 1 ? 0.5f : x == 2 ? 0.8f : 1.f;
        if (t > 0) s.Flames = std::min(1.f, s.Flames + 0.1f);
        s.AntiLag = x == 3;
        s.PipeSize = 1.f + 0.16f * static_cast<float>(x);
        s.ShiftTime = g == 0 ? stock.ShiftTime : g == 1 ? 0.11f : g == 2 ? 0.07f : 0.035f;
        // Cambio melhor aproveita a forca extra na velocidade final.
        s.FinalDrive *= g == 2 ? 0.96f : g == 3 ? 0.92f : 1.f;
        s.Grip *= Gain(TyreGrip(Fitted[Tyres]), k.Tyres);
        if (Fitted[Tyres] == 2) s.OffRoad = std::min(0.8f, s.OffRoad + 0.18f);
        s.Brakes *= 1.f + 0.15f * static_cast<float>(Fitted[Brakes]);
        s.AntiRoll *= 1.f + 0.22f * static_cast<float>(b);
        s.Damper *= 1.f + 0.12f * static_cast<float>(b);
        s.MassHeight -= 0.02f * static_cast<float>(b);
        s.Mass *= 1.f - 0.06f * static_cast<float>(w) * k.Weight;
        // Voice fica a de fabrica: as gravacoes exportadas sao uma por carro. Loud, Depth, Rough e Cylinders mudam para quem mistura o som.
        return s;
    }

private:
    static float Gain(float force, float yield) { return 1.f + (force - 1.f) * yield; }
    static float EngineGain(const Kit& k, int level)
    {
        static const float f[] = {1.f, 1.12f, 1.22f};
        return level == 3 ? k.Force1 : level == 4 ? k.Force2 : Gain(f[level], k.Engine);
    }
    static float TurboForce(int l) { static const float f[] = {1.f, 1.08f, 1.17f, 1.26f}; return f[l]; }
    static float ExhaustForce(int l) { static const float f[] = {1.f, 1.03f, 1.06f, 1.08f}; return f[l]; }
    static float TyreGrip(int l) { static const float f[] = {1.f, 1.04f, 1.08f, 1.13f}; return f[l]; }
};
}
