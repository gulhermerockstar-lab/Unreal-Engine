#pragma once
// Clima e passagem do dia. Portado de Weather.cs, Forecast.cs, SkyClock.cs e SkyModel.cs, sem nada da engine.
#include "Rally/Types.h"

namespace rally
{
enum class WeatherKind : uint8_t { Clear, Cloudy, Rain, Storm, Fog, Snow, Count };

/// O que o clima precisa saber do mapa.
struct ClimateMap
{
    bool Cycle = false;     // o dia passa sozinho e o tempo muda
    bool Snowfall = false;  // no automatico, cai neve
    float Snow = 0.f;       // 1 = chao de neve
    float Wet = 0.f;        // asfalto molhado mesmo sem chuva
    int Hour = 2;           // 1 manha, 2 dia, 3 entardecer, 4 noite
    float FogDensity = 0.00125f; // por metro
};

/// Luz e ceu de um instante. Cores lineares; Direction aponta para o sol (ou a lua), nos eixos do nucleo.
struct SkyLook
{
    Vec3 Direction{0.f, 1.f, 0.f};
    Vec3 Sun, Up, Side, Fog, Near, Sky{1.f, 1.f, 1.f};
    float Night = 0.f, Stars = 0.f;
};

namespace sky
{
    inline float Hash(int x, int y)
    {
        uint32_t h = static_cast<uint32_t>(x) * 374761393u + static_cast<uint32_t>(y) * 668265263u;
        h = (h ^ (h >> 13)) * 1274126177u;
        return static_cast<float>((h ^ (h >> 16)) & 0xFFFFFFu) / static_cast<float>(0xFFFFFF);
    }
    inline float Ease(float t) { return t * t * t * (t * (t * 6.f - 15.f) + 10.f); }
    /// Ruido suave de -1 a 1.
    inline float Smooth(float x, float y)
    {
        const float fx = std::floor(x), fy = std::floor(y);
        const int ix = static_cast<int>(fx), iy = static_cast<int>(fy);
        const float tx = Ease(x - fx), ty = Ease(y - fy);
        const float a = Lerp(Hash(ix, iy), Hash(ix + 1, iy), tx), b = Lerp(Hash(ix, iy + 1), Hash(ix + 1, iy + 1), tx);
        return Lerp(a, b, ty) * 2.f - 1.f;
    }
    inline Vec3 Mix(const Vec3& a, const Vec3& b, float t) { return a + (b - a) * Clamp01(t); }
    inline Vec3 Mul(const Vec3& a, const Vec3& b) { return {a.x * b.x, a.y * b.y, a.z * b.z}; }
    inline Vec3 High(float degrees)
    {
        const float a = degrees * Deg2Rad;
        return Vec3(-0.80f, 0.f, 0.57f).Unit() * std::cos(a) + Vec3(0.f, std::sin(a), 0.f);
    }

    /// Fotos do ceu, na ordem usada por Climate::SkyFrom e SkyTo.
    inline const char* File(int i)
    {
        static const char* const N[6] = {"manha", "dia", "tarde", "noite", "nublado", "tempestade"};
        return N[ClampInt(i, 0, 5)];
    }

    inline SkyLook Of(int photo, int hour)
    {
        static const SkyLook L[6] = {
            {High(15.f), {2.75f, 2.12f, 1.38f}, {0.31f, 0.45f, 0.57f}, {0.45f, 0.53f, 0.55f}, {0.37f, 0.41f, 0.41f}, {1.42f, 1.08f, 0.54f}, {1.f, 1.f, 1.f}, 0.f, 0.f},
            {High(48.f), {2.78f, 2.62f, 2.34f}, {0.48f, 0.60f, 0.88f}, {0.49f, 0.54f, 0.65f}, {0.41f, 0.455f, 0.585f}, {0.88f, 1.00f, 1.25f}, {1.f, 1.f, 1.f}, 0.f, 0.f},
            {High(10.f), {2.95f, 1.72f, 0.82f}, {0.24f, 0.34f, 0.56f}, {0.45f, 0.46f, 0.55f}, {0.56f, 0.43f, 0.39f}, {1.75f, 1.02f, 0.47f}, {1.f, 1.f, 1.f}, 0.f, 0.f},
            {High(38.f), {0.42f, 0.55f, 0.86f}, {0.125f, 0.160f, 0.265f}, {0.115f, 0.142f, 0.220f}, {0.050f, 0.060f, 0.090f}, {0.060f, 0.100f, 0.170f}, {0.85f, 0.85f, 0.95f}, 1.f, 1.f},
            {High(50.f), {0.52f, 0.52f, 0.53f}, {0.60f, 0.62f, 0.68f}, {0.46f, 0.47f, 0.51f}, {0.30f, 0.303f, 0.322f}, {0.335f, 0.335f, 0.345f}, {1.f, 1.f, 1.f}, 0.f, 0.f},
            {High(50.f), {0.48f, 0.48f, 0.49f}, {0.62f, 0.64f, 0.69f}, {0.45f, 0.46f, 0.48f}, {0.235f, 0.240f, 0.245f}, {0.345f, 0.315f, 0.275f}, {1.65f, 1.65f, 1.65f}, 0.f, 0.f}};
        // Com o ceu fechado, a hora aparece como tinta sobre a foto.
        static const Vec3 Under[4] = {{0.80f, 0.80f, 0.84f}, {1.f, 1.f, 1.f}, {0.66f, 0.55f, 0.50f}, {0.10f, 0.125f, 0.19f}};
        SkyLook l = L[ClampInt(photo, 0, 5)];
        if (photo < 4) return l;
        const Vec3 t = Under[ClampInt(hour, 1, 4) - 1];
        l.Sun = Mul(l.Sun, t); l.Fog = Mul(l.Fog, t); l.Near = Mul(l.Near, t); l.Sky = Mul(l.Sky, t); l.Up = Mul(l.Up, t); l.Side = Mul(l.Side, t);
        if (hour == 4)
        {
            l.Night = 1.f;
            l.Up = l.Up + Vec3(0.080f, 0.095f, 0.135f);
            l.Side = l.Side + Vec3(0.070f, 0.082f, 0.115f);
            l.Sun = l.Sun + Vec3(0.08f, 0.10f, 0.16f);
        }
        return l;
    }

    inline SkyLook Mix(const SkyLook& a, const SkyLook& b, float t)
    {
        t = Clamp01(t);
        SkyLook o;
        o.Direction = Mix(a.Direction, b.Direction, t).Unit();
        o.Sun = Mix(a.Sun, b.Sun, t); o.Up = Mix(a.Up, b.Up, t); o.Side = Mix(a.Side, b.Side, t);
        o.Fog = Mix(a.Fog, b.Fog, t); o.Near = Mix(a.Near, b.Near, t); o.Sky = Mix(a.Sky, b.Sky, t);
        o.Night = Lerp(a.Night, b.Night, t); o.Stars = Lerp(a.Stars, b.Stars, t);
        return o;
    }

    /// Entre o sol e a lua um some no horizonte antes de o outro aparecer.
    inline SkyLook Between(int photo1, int hour1, int photo2, int hour2, float t)
    {
        const SkyLook a = Of(photo1, hour1);
        if ((hour1 == hour2 && photo1 == photo2) || t <= 0.f) return a;
        const SkyLook b = Of(photo2, hour2);
        if (t >= 1.f) return b;
        SkyLook l = Mix(a, b, Ease(t));
        if (a.Night == b.Night) return l;
        const bool first = t < 0.5f;
        const SkyLook& lit = first ? a : b;
        const float there = first ? 1.f - t * 2.f : t * 2.f - 1.f;
        const Vec3 low = (Vec3(lit.Direction.x, 0.f, lit.Direction.z).Unit() + Vec3(0.f, 0.045f, 0.f)).Unit();
        l.Direction = lit.Night > 0.5f ? lit.Direction : Mix(low, lit.Direction, Ease(there)).Unit();
        l.Sun = lit.Sun * Ease(there);
        return l;
    }

    /// Momento do dia (0 a 1) de uma hora fixa.
    inline float At(int hour) { static const float M[4] = {0.03f, 0.30f, 0.585f, 0.78f}; return M[ClampInt(hour, 1, 4) - 1]; }

    inline void Hours(float time, int& first, int& second, float& blend)
    {
        static const float B[4] = {0.08f, 0.44f, 0.615f, 0.89f}, E[4] = {0.20f, 0.56f, 0.705f, 0.985f};
        time = Repeat(time, 1.f);
        for (int i = 0; i < 4; ++i)
        {
            if (time < B[i]) { first = second = i + 1; blend = 0.f; return; }
            if (time < E[i]) { first = i + 1; second = i == 3 ? 1 : i + 2; blend = (time - B[i]) / (E[i] - B[i]); return; }
        }
        first = second = 1;
        blend = 0.f;
    }
}

/// Previsao do automatico: um clima a cada cinco minutos, com o ceu fechando antes da chuva.
struct Forecast
{
    static bool Falls(WeatherKind k) { return k == WeatherKind::Rain || k == WeatherKind::Storm || k == WeatherKind::Snow; }
    static WeatherKind Of(int slot, bool snowing)
    {
        const float luck = sky::Hash(slot, 77);
        if (luck < 0.58f) return WeatherKind::Clear;
        if (luck < 0.72f) return WeatherKind::Cloudy;
        if (luck < 0.91f) return snowing ? WeatherKind::Snow : luck < 0.86f ? WeatherKind::Rain : WeatherKind::Storm;
        return WeatherKind::Fog;
    }
    static WeatherKind At(int slot, float into, bool snowing)
    {
        const WeatherKind now = Of(slot, snowing);
        if (now == WeatherKind::Clear && ((into > 0.78f && Falls(Of(slot + 1, snowing))) || (into < 0.2f && Falls(Of(slot - 1, snowing))))) return WeatherKind::Cloudy;
        return now;
    }
};

class Climate
{
public:
    static constexpr float DaySeconds = 1200.f, SlotSeconds = 300.f;
    static constexpr int ClockCycle = 5;

    /// Mapa novo: o clima ja comeca como esta, sem transicao. "seconds" e o relogio do mundo, para o sorteio do tempo.
    void Begin(const ClimateMap& map, double seconds = 0.0)
    {
        Map_ = map;
        Time_ = seconds;
        Own_ = sky::At(map.Hour);
        Now_ = Wanted();
        LastMode_ = Mode_;
        Falling_ = Strength();
        Puddles_ = IsWet(Now_) ? 0.55f : 0.f;
        Wet_ = std::fmax(Falling_ > 0.f && IsWet(Now_) ? 1.f : 0.f, map.Wet);
        Snowing_ = SnowTarget();
        Mist_ = Now_ == WeatherKind::Fog ? 1.f : 0.f;
        Bolt_ = Roll_ = 0.f;
        NextBolt_ = 3.f;
        Ease_ = 1.f;
        Look_ = Last_ = Aim();
    }

    /// 0 automatico, depois limpo, nublado, chuva, tempestade, neblina, neve.
    void SetMode(int mode) { Mode_ = ClampInt(mode, 0, static_cast<int>(WeatherKind::Count)); }
    /// 0 a hora do mapa (ou o ciclo, se o mapa tem), 1 a 4 hora fixa, 5 ciclo.
    void SetClock(int clock)
    {
        clock = ClampInt(clock, 0, ClockCycle);
        if (clock == Clock_) return;
        if (!Cycling()) Own_ = sky::At(FixedHour());
        Clock_ = clock;
        StartFade(2.5f);
    }
    int Mode() const { return Mode_; }
    int Clock() const { return Clock_; }

    void Step(float dt)
    {
        if (dt <= 0.f) return;
        dt = std::fmin(dt, 0.25f);
        Time_ += dt;
        if (Cycling()) Own_ = Repeat(Own_ + dt / DaySeconds, 1.f);

        if (Mode_ != LastMode_) { LastMode_ = Mode_; Hurry_ = 6.f; }
        Hurry_ = std::fmax(0.f, Hurry_ - dt);
        const bool slow = Mode_ == 0 && Hurry_ <= 0.f;
        const WeatherKind wanted = Wanted();
        // Parou de chover no automatico: o ceu so abre depois da ultima gota.
        const bool ending = slow && Falling_ > 0.12f && !IsWet(wanted) && IsWet(Now_);
        if (!ending && wanted != Now_) { Now_ = wanted; StartFade(slow ? 24.f : 2.5f); }

        // No automatico a chuva espera o ceu fechar.
        const float target = ending || (slow && Falling_ <= 0.f && Ease_ < 0.55f) ? 0.f : Strength();
        Falling_ = MoveTowards(Falling_, target, dt * (slow ? 0.035f : 0.35f));
        Snowing_ = MoveTowards(Snowing_, SnowTarget(), dt * (slow ? 0.05f : 0.4f));
        Mist_ = MoveTowards(Mist_, Now_ == WeatherKind::Fog ? 1.f : 0.f, dt * (slow ? 0.05f : 0.4f));
        // Molha em segundos e seca devagar; a agua parada leva minutos para ir embora.
        const float wet = std::fmax(Falling_ > 0.02f ? Clamp01(0.35f + Falling_ * 1.4f) : 0.f, Map_.Wet);
        Wet_ = MoveTowards(Wet_, wet, dt * (wet > Wet_ ? (slow ? 0.06f : 0.25f) : 0.05f));
        Puddles_ = Clamp01(Puddles_ + dt * (Falling_ > 0.05f ? Falling_ / (slow ? 55.f : 22.f) : Now_ == WeatherKind::Clear ? -1.f / 130.f : -1.f / 210.f));

        Ease_ = std::fmin(1.f, Ease_ + dt / Fade_);
        const SkyLook goal = Aim();
        Look_ = Ease_ < 1.f ? sky::Mix(Last_, goal, sky::Ease(Ease_)) : goal;
        // Sem passar o sol aceso pelo ceu: numa troca entre dia e noite a luz apaga no meio.
        if (Ease_ < 1.f && std::fabs(Last_.Night - goal.Night) > 0.5f)
        {
            const float dark = std::fabs(Ease_ * 2.f - 1.f);
            Look_.Direction = Ease_ < 0.5f ? Last_.Direction : goal.Direction;
            Look_.Sun = (Ease_ < 0.5f ? Last_.Sun : goal.Sun) * dark;
        }
        Lightning(dt);
    }

    WeatherKind Kind() const { return Now_; }
    float Rain() const { return Falling_; }        // 0 a 1: pingos no ar
    float Wet() const { return Wet_; }             // brilho do chao molhado
    float Puddles() const { return Puddles_; }     // agua parada
    float Snowing() const { return Snowing_; }     // flocos no ar
    float Mist() const { return Mist_; }           // neblina pedida pelo clima
    float Flash() const { return Flash_; }         // clarao do raio, 0 a 1
    /// Verdadeiro uma vez, quando o som do trovao chega.
    bool TakeThunder() { const bool t = Thunder_; Thunder_ = false; return t; }
    /// Rajada do vento, de -0,85 a 0,85.
    float Gust() const { const float t = static_cast<float>(std::fmod(Time_, 3600.0)); return sky::Smooth(t / 5.5f, 8.1f) * 0.6f + sky::Smooth(t / 1.9f, 2.7f) * 0.25f; }
    /// Forca media do vento: 1 normal, 2 na tempestade.
    float Wind() const { return (Now_ == WeatherKind::Storm ? 2.f : 1.f) * (1.f + Gust()); }
    /// Densidade da nevoa por metro, com chuva, neve e neblina.
    float FogDensity() const { return Map_.FogDensity * (1.f + Falling_ * 2.2f + Snowing_ * 1.2f) + Mist_ * 0.011f; }
    const SkyLook& Look() const { return Look_; }
    float Night() const { return Look_.Night; }
    float TimeOfDay() const { return Cycling() ? Own_ : sky::At(FixedHour()); }

    /// Fotos do ceu de agora e quanto da segunda aparece. Muda em saltos, a troca suave e de quem desenha.
    void SkyPhotos(int& from, int& to, float& mix) const
    {
        int h1, h2;
        HoursNow(h1, h2, mix);
        from = Photo(h1);
        to = Photo(h2);
        if (from == to) mix = 1.f;
    }

private:
    static bool IsWet(WeatherKind k) { return k == WeatherKind::Rain || k == WeatherKind::Storm; }
    bool Cycling() const { return Clock_ == ClockCycle || (Clock_ == 0 && Map_.Cycle); }
    int FixedHour() const { return Clock_ >= 1 && Clock_ <= 4 ? Clock_ : ClampInt(Map_.Hour, 1, 4); }
    bool Cold() const { return Map_.Snowfall || Map_.Snow > 0.5f; }
    int Cover() const { return Now_ == WeatherKind::Storm ? 5 : Now_ == WeatherKind::Clear ? 0 : 4; }
    int Photo(int hour) const { const int c = Cover(); return c > 0 ? c : hour - 1; }

    WeatherKind Wanted() const
    {
        if (Mode_ > 0) return static_cast<WeatherKind>(Mode_ - 1);
        if (!Cycling()) return WeatherKind::Clear; // nos circuitos, o ceu do proprio mapa
        const double slots = Time_ / SlotSeconds;
        return Forecast::At(static_cast<int>(std::fmod(slots, 100003.0)), static_cast<float>(slots - std::floor(slots)), Cold());
    }
    float Strength() const
    {
        if (!IsWet(Now_)) return 0.f;
        const float wave = 0.5f + 0.5f * sky::Smooth(static_cast<float>(std::fmod(Time_, 36000.0)) / 38.f, 3.3f);
        return Now_ == WeatherKind::Storm ? 0.82f + 0.18f * wave : Lerp(0.42f, 0.80f, wave);
    }
    float SnowTarget() const { return Now_ == WeatherKind::Snow ? 1.f : Mode_ == 0 && Map_.Snowfall && Falling_ <= 0.f ? 0.45f : 0.f; }

    void HoursNow(int& h1, int& h2, float& k) const
    {
        if (Cycling()) sky::Hours(Own_, h1, h2, k);
        else { h1 = h2 = FixedHour(); k = 0.f; }
    }
    SkyLook Aim() const
    {
        int h1, h2; float k;
        HoursNow(h1, h2, k);
        return sky::Between(Photo(h1), h1, Photo(h2), h2, k);
    }
    void StartFade(float seconds) { Last_ = Look_; Ease_ = 0.f; Fade_ = seconds; }

    float Random() { Seed_ = Seed_ * 1664525u + 1013904223u; return static_cast<float>(Seed_ >> 8) / 16777216.f; }
    void Lightning(float dt)
    {
        if (Now_ == WeatherKind::Storm && Falling_ > 0.6f && (NextBolt_ -= dt) <= 0.f)
        {
            NextBolt_ = Lerp(6.f, 17.f, Random());
            Bolt_ = 1.f;
            Roll_ = Lerp(0.5f, 2.6f, Random()); // a luz chega antes do som
        }
        if (Roll_ > 0.f && (Roll_ -= dt) <= 0.f) { Roll_ = 0.f; Thunder_ = true; }
        Bolt_ = std::fmax(0.f, Bolt_ - dt * 1.9f);
        Flash_ = Bolt_ <= 0.f ? 0.f : Bolt_ * Bolt_ * (sky::Hash(static_cast<int>(std::fmod(Time_, 3600.0) * 18.0), 5) > 0.35f ? 1.f : 0.15f);
    }

    ClimateMap Map_;
    SkyLook Look_, Last_;
    WeatherKind Now_ = WeatherKind::Clear;
    int Mode_ = 0, LastMode_ = 0, Clock_ = 0;
    double Time_ = 0.0;
    float Own_ = 0.3f, Falling_ = 0.f, Wet_ = 0.f, Puddles_ = 0.f, Snowing_ = 0.f, Mist_ = 0.f;
    float Ease_ = 1.f, Fade_ = 2.5f, Hurry_ = 0.f, Bolt_ = 0.f, NextBolt_ = 3.f, Roll_ = 0.f, Flash_ = 0.f;
    bool Thunder_ = false;
    uint32_t Seed_ = 2463534242u;
};
}
