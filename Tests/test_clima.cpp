#include "check.h"
#include "Rally/Climate.h"
#include "Rally/Quality.h"
using namespace rally;

static void Run(Climate& c, float seconds) { for (float t = 0.f; t < seconds; t += 0.05f) c.Step(0.05f); }

TEST(ClimaChuvaMolhaEseca)
{
    Climate c; ClimateMap m; c.Begin(m);
    CHECK(c.Kind() == WeatherKind::Clear); CHECK(c.Rain() == 0.f);
    c.SetMode(3); Run(c, 40.f);
    CHECK(c.Kind() == WeatherKind::Rain); CHECK(c.Rain() > 0.40f && c.Rain() < 0.82f); CHECK(c.Wet() > 0.9f); CHECK(c.Puddles() > 0.4f);
    c.SetMode(1); Run(c, 10.f);
    CHECK(c.Rain() == 0.f); CHECK(c.Puddles() > 0.1f);
    Run(c, 200.f);
    CHECK(c.Wet() == 0.f); CHECK(c.Puddles() == 0.f);
}
TEST(ClimaTempestadeTemRaioEtrovao)
{
    Climate c; c.Begin(ClimateMap()); c.SetMode(4);
    int thunder = 0, flashes = 0;
    for (int i = 0; i < 2400; ++i) { c.Step(0.05f); thunder += c.TakeThunder(); flashes += c.Flash() > 0.5f; }
    CHECK(thunder >= 5 && thunder <= 22); CHECK(flashes > thunder); CHECK(c.Rain() >= 0.8f);
}
TEST(ClimaMapaMolhadoEneve)
{
    Climate c; ClimateMap m; m.Wet = 0.7f; c.Begin(m); Run(c, 60.f); NEAR(c.Wet(), 0.7, 1e-4);
    ClimateMap n; n.Snowfall = true; n.Snow = 1.f; Climate s; s.Begin(n); Run(s, 5.f); CHECK(s.Snowing() > 0.3f); CHECK(s.Rain() == 0.f);
    s.SetMode(6 + 0); Run(s, 10.f); NEAR(s.Snowing(), 1.0, 1e-3);
    s.SetMode(5); Run(s, 10.f); CHECK(s.Mist() > 0.99f); CHECK(s.FogDensity() > 0.01f);
}
TEST(DiaCompletoSemSaltos)
{
    // Um dia inteiro: a luz nunca salta, o sol nunca fica abaixo do horizonte aceso e a noite chega.
    Climate c; ClimateMap m; m.Cycle = true; c.Begin(m); c.SetMode(1); Run(c, 5.f);
    SkyLook was = c.Look(); float night = 0.f, light = 9.f;
    for (float t = 0.f; t < Climate::DaySeconds; t += 0.1f)
    {
        c.Step(0.1f);
        const SkyLook& l = c.Look();
        CHECK((l.Sun - was.Sun).Len() < 0.05f);
        CHECK(l.Direction.y > 0.03f);
        NEAR(l.Direction.Len(), 1.0, 1e-3);
        if ((l.Direction - was.Direction).Len() > 0.05f) CHECK(l.Sun.Len() < 0.12f); // so troca de astro apagado
        night = std::fmax(night, l.Night); light = std::fmin(light, l.Night); was = l;
    }
    NEAR(night, 1.0, 1e-3); NEAR(light, 0.0, 1e-3);
    int a, b; float k; c.SkyPhotos(a, b, k); CHECK(a >= 0 && a < 4 && b >= 0 && b < 4);
}
TEST(PrevisaoFechaAntesDaChuva)
{
    int falls = 0, n = 20000;
    for (int s = 1; s < n; ++s)
    {
        const WeatherKind k = Forecast::Of(s, false);
        falls += Forecast::Falls(k); CHECK(k != WeatherKind::Snow);
        if (Forecast::Falls(Forecast::Of(s + 1, false))) CHECK(Forecast::At(s, 0.9f, false) != WeatherKind::Clear);
    }
    NEAR(static_cast<double>(falls) / n, 0.19, 0.02);
}
TEST(ClimaTrocaDeHoraNoMenu)
{
    Climate c; ClimateMap m; m.Hour = 2; c.Begin(m); CHECK(c.Night() == 0.f);
    c.SetClock(4); Run(c, 3.f); NEAR(c.Night(), 1.0, 1e-4);
    c.SetClock(1); Run(c, 3.f); NEAR(c.Night(), 0.0, 1e-4); NEAR(c.TimeOfDay(), 0.03, 1e-4);
    c.SetClock(0); Run(c, 3.f); NEAR(c.TimeOfDay(), 0.30, 1e-4);
}
TEST(QualidadePorAparelho)
{
    auto T = [](const char* gpu, const char* model, float gb, bool vk = true) { DeviceInfo d; d.Gpu = gpu; d.Model = model; d.MemoryGb = gb; d.Vulkan = vk; return DetectQuality(d); };
    CHECK(T("Mali-G720 MC7", "", 11.2f).Tier == 2); CHECK(T("Mali-G720 MC7", "", 11.2f).Fps == 60); // POCO X7 Pro
    CHECK(T("Mali-G720", "2412DPC0AG", 7.3f).Tier == 2); CHECK(T("", "POCO X7 Pro", 0.f).Tier == 2);
    CHECK(T("Mali-G720-Immortalis MC12", "", 15.f).Tier == 3); CHECK(T("Adreno (TM) 830", "", 11.f).Tier == 3); CHECK(T("Adreno (TM) 740", "", 7.4f).Tier == 3);
    CHECK(T("Adreno (TM) 660", "", 7.4f).Tier == 2); CHECK(T("Adreno (TM) 619", "", 5.6f).Tier == 1); CHECK(T("Adreno (TM) 506", "", 3.6f).Tier == 0);
    CHECK(T("Mali-G57 MC2", "", 3.6f).Tier == 1); CHECK(T("Mali-G57 MC2", "", 2.8f).Tier == 0); CHECK(T("Mali-G52 MC2", "", 3.6f).Fps == 30);
    CHECK(T("Adreno (TM) 740", "", 11.f, false).Tier == 1);
}
TEST(QualidadeAutomatica)
{
    AutoQuality q; q.Begin(2, 60, true);
    // Folga: nada muda.
    for (int i = 0; i < 1000; ++i) q.Step(0.1f, 16.7f, 0, true);
    CHECK(q.Tier() == 2 && q.Fps() == 60 && q.Resolution() == 100.f);
    // Lento: primeiro a resolucao, depois o nivel (so quando pode).
    for (int i = 0; i < 80; ++i) q.Step(0.1f, 20.f, 0, false);
    CHECK(q.Tier() == 2 && q.Resolution() == 70.f);
    for (int i = 0; i < 14; ++i) q.Step(0.1f, 20.f, 0, true);
    CHECK(q.Tier() == 1);
    // Quente: 30 quadros, e volta depois de esfriar.
    AutoQuality h; h.Begin(2, 60, true);
    for (int i = 0; i < 60; ++i) h.Step(0.1f, 16.7f, 2, true);
    CHECK(h.Fps() == 30 && h.Tier() == 2);
    for (int i = 0; i < 1000; ++i) h.Step(0.1f, 33.3f, 0, true);
    CHECK(h.Fps() == 60);
    AutoQuality fixed; fixed.Begin(3, 60, false); CHECK(!fixed.Step(1.f, 99.f, 3, true)); CHECK(fixed.Tier() == 3);
}
