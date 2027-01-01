#pragma once
// Niveis de qualidade, deteccao do aparelho e decisao automatica. Sem nada da engine, para poder ser testado.
#include "Rally/Types.h"
#include <cctype>
#include <cstdlib>

namespace rally
{
struct QualityTable
{
    const char* Name;
    int Scalability;         // grupo sg.* usado (0 a 3)
    float Resolution;        // % da tela no melhor caso
    float LeastResolution;   // ate onde a resolucao dinamica desce
    float View;              // multiplica as distancias de desenho
    float PlantNear, PlantFar; // m: modelo de perto / onde a planta some
    float ShadowDistance;    // m; 0 = sem sombra em tempo real
    int Cascades, ShadowMap;
    int Puffs;               // particulas por carro
    int Drops;               // pingos ou flocos
    bool Bloom, AmbientOcclusion, CarReflection;
    int MaxFps;
};

inline const QualityTable& QualityOf(int tier)
{
    static const QualityTable T[4] = {
        //  nome    sg   res  min   vis  perto  longe  sombra casc mapa  puffs gotas bloom  ao     reflexo fps
        {"BAIXA",   0,  70.f, 55.f, 0.60f, 28.f, 110.f,  0.f, 1,  512,   40,  250, false, false, false, 60},
        {"MÉDIA",   1,  82.f, 62.f, 0.80f, 40.f, 170.f, 30.f, 1, 1024,   90,  500, true,  false, false, 60},
        {"ALTA",    2, 100.f, 70.f, 1.00f, 55.f, 240.f, 55.f, 2, 1024,  160,  900, true,  false, true,  60},
        {"ULTRA",   3, 100.f, 80.f, 1.30f, 80.f, 340.f, 90.f, 2, 2048,  240, 1500, true,  true,  true,  60}};
    return T[ClampInt(tier, 0, 3)];
}

struct DeviceInfo
{
    std::string Gpu;      // nome dado pelo driver, ex.: "Mali-G720-Immortalis MC12", "Adreno (TM) 740"
    std::string Model;    // modelo do aparelho, ex.: "2412DPC0AG"
    float MemoryGb = 0.f; // RAM total
    int Cores = 0;
    bool Vulkan = true;
    bool Mobile = true;
};

struct QualityChoice { int Tier = 1; int Fps = 60; };

inline std::string LowerCase(std::string s) { for (char& c : s) c = static_cast<char>(std::tolower(static_cast<unsigned char>(c))); return s; }

/// Primeiro numero depois de "mark"; -1 se nao houver.
inline int NumberAfter(const std::string& text, const std::string& mark)
{
    size_t i = text.find(mark);
    if (i == std::string::npos) return -1;
    for (i += mark.size(); i < text.size() && !std::isdigit(static_cast<unsigned char>(text[i])); ++i) {}
    return i < text.size() ? std::atoi(text.c_str() + i) : -1;
}

/// Nota da GPU: 0 basica, 1 media, 2 forte, 3 de ponta.
inline int GpuClass(const std::string& name)
{
    const std::string g = LowerCase(name);
    if (g.find("adreno") != std::string::npos)
    {
        const int n = NumberAfter(g, "adreno");
        if (n < 0) return 1;
        if (n == 829 || n == 825) return 2; // 8s Gen 4 e parentes
        return n >= 740 ? 3 : n >= 650 ? 2 : n >= 618 ? 1 : 0;
    }
    if (g.find("mali") != std::string::npos || g.find("immortalis") != std::string::npos)
    {
        const int n = NumberAfter(g, "-g"), cores = NumberAfter(g, "mc") > 0 ? NumberAfter(g, "mc") : NumberAfter(g, " mp");
        if (n < 0) return 0;
        if (n < 100) // geracao antiga: G57, G68, G76, G77, G78
            return n >= 77 ? (cores > 0 && cores < 8 ? 1 : 2) : n >= 68 || n == 57 ? 1 : n >= 72 ? 1 : 0;
        if (n >= 715) // G715, G720, G725, G925: o numero de nucleos separa intermediario de topo
            return cores >= 10 || g.find("immortalis") != std::string::npos ? 3 : 2;
        return n >= 710 ? 2 : n >= 610 ? 1 : 0;
    }
    if (g.find("xclipse") != std::string::npos) { const int n = NumberAfter(g, "xclipse"); return n >= 940 ? 3 : n >= 920 ? 2 : 1; }
    if (g.find("powervr") != std::string::npos) return 0;
    return 1;
}

/// Ponto de partida do automatico. O POCO X7 Pro (Dimensity 8400-Ultra, Mali-G720 MC7) comeca em ALTA a 60 quadros.
inline QualityChoice DetectQuality(const DeviceInfo& d)
{
    QualityChoice c;
    if (!d.Mobile) { c.Tier = 3; return c; }
    const std::string model = LowerCase(d.Model);
    if (model.find("poco x7 pro") != std::string::npos || model.rfind("2412dpc0a", 0) == 0) { c.Tier = 2; return c; }
    c.Tier = GpuClass(d.Gpu);
    if (!d.Vulkan) c.Tier = c.Tier > 1 ? 1 : c.Tier;
    if (d.MemoryGb > 0.f) // o sistema mostra menos do que o anunciado: um aparelho de 4 GB diz 3,6
    {
        if (d.MemoryGb < 3.3f) c.Tier = 0;
        else if (d.MemoryGb < 5.2f && c.Tier > 1) c.Tier = 1;
        else if (d.MemoryGb < 7.0f && c.Tier > 2) c.Tier = 2;
    }
    c.Fps = c.Tier == 0 ? 30 : 60;
    return c;
}

/// Ajuste com o jogo andando: desce a resolucao antes do nivel, sobe devagar e respeita a temperatura.
class AutoQuality
{
public:
    void Begin(int tier, int fps, bool automatic)
    {
        Tier_ = ClampInt(tier, 0, 3);
        Wanted_ = Target_ = fps <= 30 ? 30 : 60;
        Automatic_ = automatic;
        Scale_ = QualityOf(Tier_).Resolution;
        Slow_ = Fast_ = Hot_ = Cool_ = Held_ = 0.f;
        Settled_ = false;
    }

    /// thermal: 0 normal, 1 morno (leve ou moderado), 2 quente (severo), 3 critico; -1 desconhecido.
    /// Devolve verdadeiro se o nivel, a resolucao ou o limite de quadros mudou.
    bool Step(float dt, float frameMs, int thermal, bool canChangeTier)
    {
        if (!Automatic_ || dt <= 0.f || frameMs <= 0.f) return false;
        const int tier = Tier_, fps = Target_;
        const float scale = Scale_, budget = 1000.f / static_cast<float>(Target_);
        const QualityTable& q = QualityOf(Tier_);

        if (thermal >= 2) { Hot_ += dt; Cool_ = 0.f; } else { Hot_ = 0.f; Cool_ += dt; }
        Held_ += dt;
        // Quente: 30 quadros gastam bem menos que 60 com menos qualidade, e a imagem nao muda.
        if (Target_ == 60 && (Hot_ > 4.f || thermal >= 3)) { Target_ = 30; Scale_ = std::fmin(Scale_, q.LeastResolution + 8.f); Held_ = Slow_ = Fast_ = 0.f; }
        else if (Target_ < Wanted_ && Cool_ > 90.f && Held_ > 90.f && thermal <= 0 && !Settled_) { Target_ = Wanted_; Held_ = Slow_ = Fast_ = 0.f; }
        else
        {
            if (frameMs > budget * 1.12f) { Slow_ += dt; Fast_ = 0.f; }
            else if (frameMs < budget * 1.03f) { Fast_ += dt; Slow_ = std::fmax(0.f, Slow_ - dt * 2.f); }
            if (Slow_ > 1.2f)
            {
                Slow_ = 0.f;
                if (Scale_ > q.LeastResolution + 0.5f) Scale_ = std::fmax(q.LeastResolution, Scale_ - 6.f);
                else if (Tier_ > 0 && canChangeTier) { --Tier_; Scale_ = QualityOf(Tier_).Resolution; }
                // Nem no minimo segura 60: 30 constantes sao mais lisos que 42 irregulares.
                else if (Target_ == 60 && frameMs > budget * 1.35f) { Target_ = 30; Settled_ = true; Held_ = 0.f; }
            }
            // So sobe com folga comprovada por um bom tempo e com o aparelho frio.
            if (Fast_ > 8.f && thermal <= 0 && Scale_ < q.Resolution) { Fast_ = 4.f; Scale_ = std::fmin(q.Resolution, Scale_ + 4.f); }
        }
        return tier != Tier_ || fps != Target_ || scale != Scale_;
    }

    int Tier() const { return Tier_; }
    int Fps() const { return Target_; }
    float Resolution() const { return Scale_; }

private:
    int Tier_ = 1, Wanted_ = 60, Target_ = 60;
    bool Automatic_ = true, Settled_ = false;
    float Scale_ = 100.f, Slow_ = 0.f, Fast_ = 0.f, Hot_ = 0.f, Cool_ = 0.f, Held_ = 0.f;
};
}
