#pragma once
// Economia, compras, recordes, opcoes e conta: Profile.cs, AccountMerge.cs, Nicknames.cs e os textos de ControlSettings.cs.
// As chaves e os textos sao os mesmos do original, para a conta do Supabase (Servidor/banco.sql) valer nos dois jogos.
#include "Rally/CarLook.h"
#include "Rally/CarParts.h"
#include "Rally/CarSpec.h"
#include "Rally/MapInfo.h"
#include "Rally/SaveFile.h"
#include "Rally/Types.h"
#include <algorithm>
#include <functional>
#include <map>
#include <random>
#include <string>
#include <utility>
#include <vector>

namespace rally
{
/// Junta o progresso da conta com o que este aparelho mudou sem conseguir enviar. So mexe em textos.
namespace merge
{
static constexpr const char* Coins = "rally.moedas";
static constexpr const char* Cars = "rally.carros";
static constexpr const char* Maps = "rally.mapas";
static constexpr const char* Parts = "rally.pecas.";
static constexpr const char* Record = "rally.melhor";
static constexpr const char* Packed = "rally.recordes";
static constexpr const char* Sends = "rally.envios";

/// Dicionario que guarda a ordem de chegada, como o do C#: o texto sai sempre igual.
struct Lines
{
    std::vector<std::pair<std::string, std::string>> All;
    void Set(const std::string& k, const std::string& v)
    {
        for (auto& p : All) if (p.first == k) { p.second = v; return; }
        All.emplace_back(k, v);
    }
    std::string Get(const std::string& k) const { for (const auto& p : All) if (p.first == k) return p.second; return ""; }
    bool Has(const std::string& k) const { for (const auto& p : All) if (p.first == k) return true; return false; }
};

inline Lines Parse(const std::string& s)
{
    Lines d;
    for (const std::string& line : text::Split(s, '\n'))
    {
        const size_t cut = line.find('=');
        if (cut == std::string::npos || cut < 1) continue;
        const std::string key = line.substr(0, cut), value = line.substr(cut + 1);
        if (key != Packed) { d.Set(key, value); continue; }
        for (const std::string& r : text::Split(value, ','))
        {
            const size_t colon = r.find(':');
            if (colon != std::string::npos && colon > 0) d.Set(Record + r.substr(0, colon), r.substr(colon + 1));
        }
    }
    return d;
}

/// Valor de "name" em uma lista "nome:valor,...".
inline std::string Find(const std::string& list, const std::string& name)
{
    for (const std::string& x : text::Split(list, ',')) if (x.size() > name.size() && x[name.size()] == ':' && text::Starts(x, name)) return x.substr(name.size() + 1);
    return "";
}

/// Poe ou troca um valor; o que mudou vai para o fim e ficam so os "most" mais novos.
inline std::string Put(const std::string& list, const std::string& name, int value, int most = 6)
{
    std::vector<std::string> all;
    for (const std::string& x : text::Split(list, ','))
    {
        const size_t c = x.find(':');
        if (c != std::string::npos && c > 0 && !text::Starts(x, name + ":")) all.push_back(x);
    }
    all.push_back(name + ":" + std::to_string(value));
    if (static_cast<int>(all.size()) > most) all.erase(all.begin(), all.end() - most);
    return text::Join(all, ',');
}

inline int Number(const std::string& s, int otherwise) { int n = 0; return text::Int(s, n) ? n : otherwise; }

/// Tudo que um dos dois tem, menos o que saiu daqui (carro aposentado, ja pago de volta).
inline std::string Union(const std::string& server, const std::string& known, const std::string& mine)
{
    const std::vector<std::string> here = text::Split(mine, ','), before = text::Split(known, ',');
    std::vector<std::string> all;
    auto in = [](const std::vector<std::string>& v, const std::string& x) { return std::find(v.begin(), v.end(), x) != v.end(); };
    for (const std::string& x : text::Split(server, ',')) if (!x.empty() && (in(here, x) || !in(before, x))) all.push_back(x);
    for (const std::string& x : here) if (!x.empty() && !in(all, x)) all.push_back(x);
    return text::Join(all, ',');
}

/// Pecas compradas em qualquer um dos lados, montadas como em "fitted".
inline std::string Better(const std::string& fitted, const std::string& a, const std::string& b)
{
    CarParts f = CarParts::Load(fitted);
    const CarParts x = CarParts::Load(a), y = CarParts::Load(b);
    for (int i = 0; i < CarParts::Count; ++i) f.Owned[i] = std::max(x.Owned[i], y.Owned[i]);
    return f.Save();
}

/// server: a conta agora. known: o que ela tinha quando este aparelho a viu. mine: este aparelho. sent: moedas em cada envio.
inline std::string Merge(const std::string& server, const std::string& known, const std::string& mine, const std::string& sent, const std::string& device)
{
    const Lines s = Parse(server), k = Parse(known), m = Parse(mine);
    // Moedas: as da conta mais o que entrou ou saiu aqui depois do ultimo envio que chegou la. Um envio gravado sem a
    // resposta voltar nao pode contar duas vezes: por isso a conta guarda o numero dele.
    const int there = Number(s.Get(Coins), 0), here = Number(m.Get(Coins), there);
    int from = Number(k.Get(Coins), here);
    const int last = Number(Find(s.Get(Sends), device), -1);
    if (last >= 0) from = Number(Find(sent, std::to_string(last)), from);
    const long long coins = static_cast<long long>(there) + here - from;
    std::string t = std::string(Coins) + "=" + std::to_string(coins < 0 ? 0 : coins > 99999999 ? 99999999 : coins);

    std::vector<std::string> keys;
    for (const auto& p : s.All) keys.push_back(p.first);
    for (const auto& p : m.All) if (!s.Has(p.first)) keys.push_back(p.first);
    for (const std::string& key : keys)
    {
        if (key == Coins) continue;
        const std::string a = s.Get(key), b = k.Get(key), c = m.Get(key);
        std::string v;
        if (key == Sends) v = a;
        else if (key == Cars || key == Maps) v = Union(a, b, c);
        else if (text::Starts(key, Record))
        {
            const int x = Number(a, 0), y = Number(c, 0);
            v = std::to_string(x <= 0 ? y : y <= 0 ? x : std::min(x, y));
        }
        else
        {
            // Sem saber o que a conta tinha, so entra o que falta nela.
            const bool changed = !k.All.empty() ? c != b : a.empty();
            v = changed ? c : a;
            if (text::Starts(key, Parts) && !a.empty() && !c.empty()) v = Better(v, a, c);
        }
        if (!v.empty()) t += "\n" + key + "=" + v;
    }
    return t;
}
}

/// Nomes zoados dos veiculos. A mesma semente da os mesmos nomes do original: inclui o sorteio do System.Random com semente.
namespace nicknames
{
class Dice
{
public:
    explicit Dice(int seed)
    {
        const int sub = seed == INT_MIN ? INT_MAX : std::abs(seed);
        int mj = 161803398 - sub, mk = 1, ii = 0;
        Seeds[55] = mj;
        for (int i = 1; i < 55; ++i)
        {
            if ((ii += 21) >= 55) ii -= 55;
            Seeds[ii] = mk;
            mk = mj - mk;
            if (mk < 0) mk += INT_MAX;
            mj = Seeds[ii];
        }
        for (int k = 1; k < 5; ++k)
            for (int i = 1; i < 56; ++i)
            {
                int n = i + 30;
                if (n >= 55) n -= 55;
                Seeds[i] = static_cast<int>(static_cast<uint32_t>(Seeds[i]) - static_cast<uint32_t>(Seeds[1 + n]));
                if (Seeds[i] < 0) Seeds[i] += INT_MAX;
            }
    }
    int Next(int below) { return static_cast<int>(Sample() * below); }

private:
    int Seeds[56] = {}, A = 0, B = 21;
    double Sample()
    {
        if (++A >= 56) A = 1;
        if (++B >= 56) B = 1;
        int r = Seeds[A] - Seeds[B];
        if (r == INT_MAX) --r;
        if (r < 0) r += INT_MAX;
        Seeds[A] = r;
        return r * (1.0 / INT_MAX);
    }
};

inline void Shuffle(std::vector<std::string>& all, Dice& dice) { for (int i = static_cast<int>(all.size()) - 1; i > 0; --i) std::swap(all[i], all[dice.Next(i + 1)]); }

inline std::vector<std::string> Draw(int count, int seed)
{
        static const std::vector<std::string> she{
            "VESPA", "LESMA", "BARATA", "COXINHA", "MARMITA", "CAPIVARA", "LACRAIA", "GALINHA", "MUTUCA", "GELADEIRA", "PAMONHA", "TANAJURA", "LAGARTIXA", "MARRECA", "CHALEIRA",
            "PEREBA", "JAMANTA", "ROLINHA", "CANOA", "MULA", "PANELA", "JABUTICABA", "TAPIOCA", "MORTADELA", "CIGARRA", "PIRANHA", "MINHOCA", "COTIA", "GAMBIARRA", "BATEDEIRA"};
        static const std::vector<std::string> he{
            "JEGUE", "TATU", "URUBU", "PASTEL", "CHINELO", "PERNILONGO", "GAMBÁ", "BODE", "CALANGO", "BOTIJÃO", "FOGÃO", "MARIMBONDO", "CABRITO", "SAPO", "TORRESMO",
            "PICOLÉ", "TAMANCO", "BESOURO", "JACARÉ", "PINGUIM", "CUSCUZ", "PENICO", "GRILO", "ESCORPIÃO", "TIJOLO", "PAPAGAIO", "JABUTI", "CARAMUJO", "ABACATE", "TROVÃO"};
        std::vector<std::string> flaws{
            "PERNILONG*", "TURBINAD*", "MANC*", "CARECA", "ESTRESSAD*", "ENFERRUJAD*", "TORT*", "BANGUELA", "ASSANHAD*", "INVOCAD*", "ATRASAD*", "FUMACENT*", "PELAD*", "CANSAD*", "ENFEZAD*",
            "TREMID*", "VOADOR+", "FEDORENT*", "GULOS*", "MALUC*", "BARRIGUD*", "DESCALÇ*", "ENDIVIDAD*", "RADIOATIV*", "SEM FREIO", "DO AGRESTE", "ATÔMIC*", "ENSABOAD*", "PIRATA", "GOURMET",
            "DE PIJAMA", "NARIGUD*", "RABUGENT*", "SUAD*", "QUEIMAD*", "PREGUIÇOS*", "CABELUD*", "DO PARAGUAI", "BÊBAD* DE SONO", "AMASSAD*"};
        Dice dice(seed);
        std::vector<std::string> nouns;
        Shuffle(flaws, dice);
        for (const std::string& s : she) nouns.push_back(s + "|A");
        for (const std::string& s : he) nouns.push_back(s + "|O");
        Shuffle(nouns, dice);
        std::vector<std::string> names;
        for (int i = 0; i < count; ++i)
        {
            const std::string& noun = nouns[static_cast<size_t>(i) % nouns.size()];
            const bool female = noun.back() == 'A';
            std::string flaw;
            for (char c : flaws[(static_cast<size_t>(i) + static_cast<size_t>(i) / flaws.size()) % flaws.size()]) { if (c == '*') flaw += noun.back(); else if (c == '+') { if (female) flaw += 'A'; } else flaw += c; }
            names.push_back(noun.substr(0, noun.size() - 2) + " " + flaw);
        }
        return names;
}

inline std::string Shop(int car, int seed)
{
        static const std::vector<std::string> shops{
            "OFICINA DO ZÉ", "FUNDO DE QUINTAL", "MECÂNICA SÓ JESUS", "FERRO VELHO S.A.", "GAMBIARRA MOTORS", "TIA NEIDE RACING", "BOTECO GARAGE", "PRESTAÇÃO MOTORS", "GRAXA & CIA", "DESMANCHE VIP"};
        const int n = static_cast<int>(shops.size());
        return shops[static_cast<size_t>(((seed + car * 7) % n + n) % n)];
}
}

/// Opcoes de controle e painel: vao para a conta no fim do texto dos controles, depois de '#'.
struct ControlOptions
{
    float Sensitivity = 1.f; // 0,5 a 1,5
    float DeadZone = 0.10f;  // 0 a 0,3
    bool Rumble = true;
    int Steering = 0;        // 0 volante, 1 setas, 2 inclinar
    int Panel = 0;           // 0 relogios, 1 simples
    int MapKind = 0;         // 0 girando, 1 inteiro

    std::string Pack() const
    {
        return "#" + text::Short(Sensitivity, 3) + ";" + text::Short(DeadZone, 3) + ";" + (Rumble ? "1" : "0") + ";" + std::to_string(Steering) + ";" + std::to_string(Panel) + ";" + std::to_string(MapKind);
    }

    /// Falso se o texto nao tem opcoes.
    bool Read(const std::string& controls)
    {
        const size_t at = controls.rfind('#');
        if (at == std::string::npos) return false;
        const std::vector<std::string> p = text::Split(text::Split(controls.substr(at + 1), '|')[0], ';');
        auto number = [&p](size_t i, float otherwise) { float v = 0.f; return i < p.size() && text::Float(p[i], v) ? v : otherwise; };
        Sensitivity = Clamp(number(0, Sensitivity), 0.5f, 1.5f);
        DeadZone = Clamp(number(1, DeadZone), 0.f, 0.3f);
        Rumble = number(2, Rumble ? 1.f : 0.f) > 0.5f;
        Steering = text::Round(Clamp(number(3, static_cast<float>(Steering)), 0.f, 2.f));
        Panel = text::Round(Clamp(number(4, static_cast<float>(Panel)), 0.f, 1.f));
        MapKind = text::Round(Clamp(number(5, static_cast<float>(MapKind)), 0.f, 1.f));
        return true;
    }

    /// Tira a folga do analogico e da mais precisao perto do centro quanto menor a sensibilidade.
    float Stick(float x) const
    {
        const float far = std::fabs(x);
        if (far <= DeadZone) return 0.f;
        return Sign(x) * std::pow(Clamp01((far - DeadZone) / (0.97f - DeadZone)), 2.5f - Sensitivity);
    }
    static float Trigger(float x) { return Clamp01((x - 0.04f) / 0.92f); }
};

/// Tudo que fica salvo. Quem muda algo direto no Store chama Changed; URallyProfile::Commit grava no aparelho e envia a conta.
class ProfileData
{
public:
    static constexpr int StartCoins = 500, MaxCars = 8, MostCoins = 99999999, MostText = 7900;

    /// Valores guardados, com as chaves do original. Opcoes que sao so do aparelho: use Store direto e chame Save().
    Prefs Store;
    /// Conta de administrador: compra sem gastar. Quem diz isso e o banco, a cada entrada.
    bool Infinite = false;
    /// Sorteio de "a" ate "b"-1; os testes trocam por um fixo.
    std::function<int(int, int)> Random = [](int a, int b) { static std::mt19937 g{std::random_device{}()}; return a + static_cast<int>(g() % static_cast<unsigned>(b - a)); };
    /// Chamado a cada mudanca que precisa ser gravada.
    std::function<void()> OnCommit;
    /// Os dados do aparelho foram trocados pelos da conta.
    std::function<void()> OnReplaced;

    /// Carros e mapas do jogo, na ordem original. Precisam continuar vivos.
    void Load(const std::vector<CarSpec>& allCars, const std::vector<MapInfo>& allMaps)
    {
        Specs = &allCars;
        Worlds = &allMaps;
        Load();
    }

    int Coins() const { return Money; }
    int Car() const { return Chosen; }
    int Map() const { return ChosenMap; }
    Difficulty Level() const { return Hard; }
    bool Contact() const { return Touching; }
    int Laps() const { return Turns; }      // 0 = as do mapa
    int Rivals() const { return Bots; }
    int Line() const { return Guide; }      // 0 desligado, 1 so nas freadas, 2 completo
    float Volume() const { return Loud; }
    float EngineVolume() const { return LoudEngine; }
    float MusicVolume() const { return LoudMusic; }
    float AmbientVolume() const { return Clamp01(Store.Float("rally.volumeAmbiente", 0.7f)); }
    const std::vector<CarSpec>& Cars() const { return *Specs; }
    const std::vector<MapInfo>& Maps() const { return *Worlds; }

    bool OwnsCar(int i) const { return ValidCar(i) && ((*Specs)[i].Price == 0 || Has(OwnedCars, (*Specs)[i].Key)); }
    bool OwnsMap(int i) const { return ValidMap(i) && ((*Worlds)[i].Price == 0 || Has(OwnedMaps, (*Worlds)[i].Key)); }
    CarLook& Look(int car) { return Looks[car]; }
    const CarLook& Look(int car) const { return Looks[car]; }
    const CarParts& Parts(int car) const { return Fittings[car]; }
    CarSpec Spec(int car) const { return Fittings[car].Apply((*Specs)[car]); }
    const std::string& CarName(int i) const { return Names[i]; }
    std::string CarShop(int i) const { return nicknames::Shop(i, Store.Int("rally.nomes", 1)); }

    bool CanPay(int price) const { return Infinite || Money >= price; }

    bool BuyCar(int i)
    {
        if (!ValidCar(i) || OwnsCar(i) || !Buy((*Specs)[i].Price, (*Specs)[i].Key, OwnedCars, merge::Cars)) return false;
        return true;
    }
    bool BuyMap(int i)
    {
        if (!ValidMap(i) || OwnsMap(i) || !Buy((*Worlds)[i].Price, (*Worlds)[i].Key, OwnedMaps, merge::Maps)) return false;
        return true;
    }

    /// Compra uma peca e ja monta no carro.
    bool BuyPart(int car, int part, int level)
    {
        if (!OwnsCar(car) || part < 0 || part >= CarParts::Count || level <= Fittings[car].Owned[part] || level > CarParts::Top(part)) return false;
        const int price = CarParts::Price((*Specs)[car], part, level);
        if (!CanPay(price)) return false;
        if (!Infinite) Money -= price;
        Store.SetInt(merge::Coins, Money);
        Fittings[car].Owned[part] = level;
        FitPart(car, part, level);
        return true;
    }

    /// Monta um nivel ja comprado, ou volta para o original.
    void FitPart(int car, int part, int level)
    {
        Fittings[car].Fitted[part] = ClampInt(level, 0, Fittings[car].Owned[part]);
        Store.SetText(merge::Parts + (*Specs)[car].Key, Fittings[car].Save());
        Commit();
    }

    void SaveLook(int car) { Store.SetText(LookKey((*Specs)[car].Key), Looks[car].Save()); Commit(); }

    void ResetLook(int car)
    {
        const CarLook old = Looks[car];
        CarLook look = CarLook::For((*Specs)[car]);
        look.Nose = old.Nose; look.Tail = old.Tail; look.Cab = old.Cab; look.Kit = old.Kit; look.Armor = old.Armor; look.Spikes = old.Spikes;
        Looks[car] = look;
        SaveLook(car);
    }

    void PickCar(int i) { if (OwnsCar(i)) { Chosen = i; Store.SetText("rally.carro", (*Specs)[i].Key); Commit(); } }
    void PickMap(int i) { if (OwnsMap(i)) { ChosenMap = i; Store.SetText("rally.mapa", (*Worlds)[i].Key); Commit(); } }

    /// "later": gravar no meio da corrida pode travar o celular; fica para a pausa ou a chegada (Flush).
    void Earn(int coins, bool later = false)
    {
        Money = std::min(Money + coins, MostCoins);
        Store.SetInt(merge::Coins, Money);
        if (later) Unsaved = true; else Commit();
    }
    void Later() { Unsaved = true; }
    void Touch() { Commit(); }
    void Flush() { if (Unsaved) Commit(); }
    /// Opcao so deste aparelho mudou: grava, sem pedir envio a conta.
    void Save() { if (OnCommit) OnCommit(); }

    void SetLevel(Difficulty level) { Hard = level; Store.SetInt("rally.dificuldade", static_cast<int>(level)); Commit(); }
    void SetLine(int line) { Guide = ((line % 3) + 3) % 3; Store.SetInt("rally.tracado", Guide); Commit(); }
    void StepRivals(int way) { Bots = (Bots + way + MaxCars) % MaxCars; Store.SetInt("rally.adversarios", Bots); Commit(); }
    void StepLaps(int way)
    {
        const std::vector<int>& c = LapChoices();
        int at = 0;
        for (size_t i = 0; i < c.size(); ++i) if (c[i] == Turns) at = static_cast<int>(i);
        const int n = static_cast<int>(c.size());
        Turns = c[static_cast<size_t>((at + way + n) % n)];
        Store.SetInt("rally.voltas", Turns);
        Commit();
    }
    void SetContact(bool on) { Touching = on; Store.SetInt("rally.colisao", on ? 1 : 0); Commit(); }
    /// "save" so ao soltar a barra.
    void SetVolume(float v, bool save) { Loud = Clamp01(v); if (save) { Store.SetFloat("rally.volume", Loud); Commit(); } }
    void SetEngineVolume(float v, bool save) { LoudEngine = Clamp01(v); if (save) { Store.SetFloat("rally.volumeMotor", LoudEngine); Commit(); } }
    void SetMusicVolume(float v, bool save) { LoudMusic = Clamp01(v); if (save) { Store.SetFloat("rally.musica", LoudMusic); Commit(); } }
    void SetAmbientVolume(float v, bool save) { Store.SetFloat("rally.volumeAmbiente", Clamp01(v)); if (save) Commit(); }

    static const std::vector<int>& LapChoices() { static const std::vector<int> v{0, 1, 2, 3, 5, 10}; return v; }
    int LapsOn(const MapInfo& map) const { return Turns == 0 ? map.Laps : Turns; }

    void DrawNames() { Store.SetInt("rally.nomes", Random(1, 1000000)); Names = nicknames::Draw(static_cast<int>(Specs->size()), Store.Int("rally.nomes", 1)); Save(); }

    // ------------------------------------------------------------ so deste aparelho
    bool Manual() const { return Store.Int("rally.manual", 0) == 1; }
    void SetManual(bool on) { Store.SetInt("rally.manual", on ? 1 : 0); Save(); }
    int Clock() const { return ClampInt(Store.Int("rally.hora", 0), 0, 5); }
    void SetClock(int mode) { Store.SetInt("rally.hora", ClampInt(mode, 0, 5)); Save(); }
    int Weather() const { return ClampInt(Store.Int("rally.clima", 0), 0, 6); }
    void SetWeather(int mode) { Store.SetInt("rally.clima", ClampInt(mode, 0, 6)); Save(); }
    int View() const { return Store.Int("rally.camera", 0); }
    void SetView(int view) { Store.SetInt("rally.camera", view); Save(); }
    /// -1 automatica, 0 baixa a 3 ultra.
    int Quality() const { return ClampInt(Store.Int("rally.unreal.qualidade", -1), -1, 3); }
    void SetQuality(int tier) { Store.SetInt("rally.unreal.qualidade", ClampInt(tier, -1, 3)); Save(); }
    /// 0 automatico, 30 ou 60.
    int FrameRate() const { const int v = Store.Int("rally.unreal.fps", 0); return v == 30 || v == 60 ? v : 0; }
    void SetFrameRate(int fps) { Store.SetInt("rally.unreal.fps", fps); Save(); }
    bool Meter() const { return Store.Int("rally.medidor", 0) == 1; }
    void SetMeter(bool on) { Store.SetInt("rally.medidor", on ? 1 : 0); Save(); }
    float TiltLevel() const { return Clamp(Store.Float("rally.nivelCelular", 0.f), -35.f, 35.f); }
    void SetTiltLevel(float a) { Store.SetFloat("rally.nivelCelular", Clamp(a, -35.f, 35.f)); Save(); }

    // ------------------------------------------------------------ controles
    std::string Controls() const { return Store.Text(ControlsKey()); }
    bool SaveControls(const std::string& s)
    {
        if (s == Controls() || s.size() > 700 || s.find('\n') != std::string::npos) return false;
        Store.SetText(ControlsKey(), s);
        Commit();
        return true;
    }
    ControlOptions Options() const { ControlOptions o; o.Read(Controls()); return o; }
    /// Troca so o trecho das opcoes; o lugar dos botoes fica como esta.
    void SaveOptions(const ControlOptions& o)
    {
        const std::vector<std::string> parts = text::Split(Controls(), '|');
        std::string s = parts[0].empty() || parts[0][0] == '#' ? "1" : parts[0];
        for (size_t i = 1; i < parts.size(); ++i) if (!parts[i].empty() && parts[i][0] != '#') s += "|" + parts[i];
        SaveControls(s + "|" + o.Pack());
    }

    // ------------------------------------------------------------ recordes e premios
    static std::string LapSuffix(const MapInfo& map, int laps) { return laps == 0 || laps == map.Laps ? "" : ".v" + std::to_string(laps); }
    /// Em segundos; 0 = ainda sem recorde.
    float BestLap(int map) const { return Store.Float(LapRecord(map)); }
    float BestRace(int map, int laps) const { return Store.Float(RaceRecord(map, laps)); }
    /// Guardam so se for melhor. Devolvem se e recorde. A gravacao fica para Flush ou o proximo Earn.
    bool TryLap(int map, float seconds) { return Try(LapRecord(map), seconds); }
    bool TryRace(int map, int laps, float seconds) { return Try(RaceRecord(map, laps), seconds); }

    /// Moedas de uma corrida: colocacao x adversarios x dificuldade x voltas, mais um bonus por recorde, vezes o mapa.
    static int Reward(int position, const MapInfo& map, Difficulty level, bool record, int laps, int rivals)
    {
        static const int place[] = {600, 420, 300, 200, 160, 130, 100, 80};
        static const float crowd[] = {0.35f, 0.6f, 0.85f, 1.f, 1.08f, 1.16f, 1.24f, 1.32f};
        const float hard = level == Difficulty::Easy ? 0.75f : level == Difficulty::Medium ? 1.f : 1.4f;
        const float base = static_cast<float>(place[ClampInt(position, 1, 8) - 1]) * crowd[ClampInt(rivals, 0, 7)] * hard * static_cast<float>(laps) / static_cast<float>(map.Laps);
        return text::Round((base + (record ? 100.f : 0.f)) * map.Reward / 10.f) * 10;
    }

    // ------------------------------------------------------------ conta
    bool HasAccount() const { return !Account().empty(); }
    std::string Account() const { return Store.Text("rally.conta"); }
    int Revision() const { return Store.Int("rally.revisao", 0); }
    bool Pending() const { return Unsaved || Store.Int("rally.pendente", 0) == 1; }

    /// Linhas chave=valor, recordes em milesimos. Se passar do limite do banco, sai tudo que e de fabrica e os recordes vao em uma linha.
    std::string Export() const
    {
        const std::string all = Export(false);
        return static_cast<int>(all.size()) <= MostText ? all : Export(true);
    }

    /// Texto para enviar agora. Cada envio tem numero: ao voltar, da para saber se ele chegou.
    std::string Send()
    {
        const std::string device = Device();
        const int n = Store.Int("rally.envio", 0) + 1;
        Store.SetInt("rally.envio", n);
        Store.SetText("rally.enviados", merge::Put(Store.Text("rally.enviados"), std::to_string(n), Money, 12));
        Store.SetText(merge::Sends, merge::Put(Store.Text(merge::Sends), device, n));
        Save();
        return Export();
    }

    /// Abre uma conta. Verdadeiro quando este aparelho tem algo que a conta ainda nao tem e deve ser enviado.
    bool EnterAccount(const std::string& tag, int revision, const std::string& data)
    {
        if (Unsaved) { Unsaved = false; Store.SetInt("rally.pendente", 1); }
        const std::string old = Account(), keptKey = "rally.guardado." + tag;
        std::string known = Store.Text("rally.conhecido"), mine;
        bool have = false;
        int seen = Store.Int("rally.revisao", -1);
        const bool same = old == tag, empty = data.empty();
        if (same) { if (Store.Int("rally.pendente", 0) == 1) { mine = Export(); have = true; } }
        else
        {
            // De uma conta direto para outra, o progresso de visitante ja esta guardado.
            if (old.empty()) Store.SetText("rally.visitante", Export()); else Keep(old);
            // Da ultima vez, saiu desta conta sem conseguir enviar tudo. Revisao menor que a guardada: conta criada de novo com o mesmo nome.
            const std::string kept = Store.Text(keptKey);
            const size_t a = kept.find("\n\n"), b = a == std::string::npos ? a : kept.find("\n\n", a + 2);
            if (b != std::string::npos && kept.find("\n\n", b + 2) == std::string::npos && text::Int(kept.substr(0, a), seen) && seen <= revision)
            {
                known = kept.substr(a + 2, b - a - 2);
                mine = kept.substr(b + 2);
                have = true;
            }
            Store.Erase(keptKey);
        }
        Store.SetText("rally.conta", tag);
        Store.SetInt("rally.revisao", revision);
        if (same && (empty || (have && seen == revision))) { Store.SetInt("rally.pendente", 1); Save(); return true; }
        Store.SetText("rally.conhecido", data);
        if (have)
        {
            // Sobre a mesma versao do banco vale a do aparelho; se outro gravou no meio do caminho, as duas sao juntadas.
            Import(seen == revision || empty ? mine : merge::Merge(data, known, mine, Store.Text("rally.enviados"), Device()));
            Store.SetInt("rally.pendente", 1);
            Save();
            return true;
        }
        if (empty)
        {
            // Conta nova comeca com o que o visitante ja ganhou.
            if (!old.empty()) Import(Store.Text("rally.visitante"));
            Store.SetInt("rally.pendente", 1);
            Save();
            return true;
        }
        Store.SetInt("rally.pendente", 0);
        Import(data);
        return Store.Int("rally.pendente", 0) == 1;
    }

    /// "complete": nada mudou desde o texto enviado.
    void MarkSaved(int revision, bool complete)
    {
        Store.SetInt("rally.revisao", revision);
        if (complete && !Unsaved) { Store.SetInt("rally.pendente", 0); Store.SetText("rally.conhecido", Export()); }
        Save();
    }

    void LeaveAccount()
    {
        const std::string tag = Account(), guest = Store.Text("rally.visitante");
        if (!tag.empty()) Keep(tag);
        Unsaved = false;
        for (const char* k : {"rally.conta", "rally.visitante", "rally.revisao", "rally.pendente", "rally.conhecido"}) Store.Erase(k);
        Import(guest);
    }

private:
    const std::vector<CarSpec>* Specs = nullptr;
    const std::vector<MapInfo>* Worlds = nullptr;
    std::vector<std::string> OwnedCars, OwnedMaps, Names;
    std::vector<CarLook> Looks;
    std::vector<CarParts> Fittings;
    int Money = StartCoins, Chosen = 0, ChosenMap = 0, Turns = 0, Bots = 3, Guide = 2;
    Difficulty Hard = Difficulty::Medium;
    bool Touching = true, Unsaved = false;
    float Loud = 0.8f, LoudEngine = 0.8f, LoudMusic = 0.45f;

    static const char* ControlsKey() { return "rally.controles"; }
    static std::string LookKey(const std::string& car) { return "rally.visual." + car; }
    static bool Has(const std::vector<std::string>& list, const std::string& x) { return std::find(list.begin(), list.end(), x) != list.end(); }
    bool ValidCar(int i) const { return Specs && i >= 0 && i < static_cast<int>(Specs->size()); }
    bool ValidMap(int i) const { return Worlds && i >= 0 && i < static_cast<int>(Worlds->size()); }

    /// Veiculos que sairam do jogo, com o preco que tinham. A ordem e a do original, e aparece no texto da conta.
    static const std::vector<std::pair<const char*, int>>& Retired()
    {
        static const std::vector<std::pair<const char*, int>> v{
            {"motorali", 900}, {"motard", 2800}, {"bigtrail", 6000}, {"superbike", 13000}, {"motogp", 28000},
            {"seda", 1200}, {"cupe", 2500}, {"picape", 3200}, {"suv", 4200}, {"muscle", 3800}, {"turbinado", 7800}, {"gt", 9500}, {"supercarro", 17000},
            {"cavalobravo", 7600}, {"executivo", 12500}, {"parrudo", 3500}, {"sueco", 4700}, {"esquentadinho", 1100}};
        return v;
    }

    void Commit()
    {
        Unsaved = false;
        Store.SetInt("rally.pendente", 1);
        Save();
    }

    bool Buy(int price, const std::string& item, std::vector<std::string>& list, const char* key)
    {
        if (!CanPay(price)) return false;
        if (!Infinite) Money -= price;
        list.push_back(item);
        Store.SetInt(merge::Coins, Money);
        Store.SetText(key, text::Join(list, ','));
        Commit();
        return true;
    }

    std::vector<std::string> List(const char* key) const
    {
        std::vector<std::string> out;
        for (const std::string& s : text::Split(Store.Text(key), ',')) if (!s.empty() && !Has(out, s)) out.push_back(s);
        return out;
    }

    void Load()
    {
        if (!Specs || !Worlds || Specs->empty() || Worlds->empty()) return;
        Money = std::max(0, Store.Int(merge::Coins, StartCoins));
        OwnedCars = List(merge::Cars);
        OwnedMaps = List(merge::Maps);
        if (Store.Int("rally.nomes", 0) == 0) Store.SetInt("rally.nomes", Random(1, 1000000));
        Names = nicknames::Draw(static_cast<int>(Specs->size()), Store.Int("rally.nomes", 1));
        Refund();
        Looks.clear();
        Fittings.clear();
        Chosen = ChosenMap = 0;
        const std::string car = Store.Text("rally.carro"), map = Store.Text("rally.mapa");
        for (size_t i = 0; i < Specs->size(); ++i)
        {
            const CarSpec& c = (*Specs)[i];
            Fittings.push_back(CarParts::Load(Store.Text(merge::Parts + c.Key)));
            Looks.push_back(CarLook::Load(Store.Text(LookKey(c.Key)), c));
            if (c.Key == car && OwnsCar(static_cast<int>(i))) Chosen = static_cast<int>(i);
        }
        for (size_t i = 0; i < Worlds->size(); ++i) if ((*Worlds)[i].Key == map && OwnsMap(static_cast<int>(i))) ChosenMap = static_cast<int>(i);
        Hard = static_cast<Difficulty>(ClampInt(Store.Int("rally.dificuldade", 1), 0, 2));
        Touching = Store.Int("rally.colisao", 1) == 1;
        Turns = ClampInt(Store.Int("rally.voltas", 0), 0, 10);
        Bots = ClampInt(Store.Int("rally.adversarios", 3), 0, MaxCars - 1);
        Guide = ClampInt(Store.Int("rally.tracado", 2), 0, 2);
        Loud = Clamp01(Store.Float("rally.volume", 0.8f));
        LoudEngine = Clamp01(Store.Float("rally.volumeMotor", 0.8f));
        LoudMusic = Clamp01(Store.Float("rally.musica", 0.45f));
    }

    /// Quem tinha um veiculo aposentado recebe de volta o que pagou, no carro e nas pecas.
    void Refund()
    {
        int back = 0;
        for (const auto& old : Retired())
        {
            const auto at = std::find(OwnedCars.begin(), OwnedCars.end(), old.first);
            if (at != OwnedCars.end()) { OwnedCars.erase(at); back += old.second; }
            const std::string key = std::string(merge::Parts) + old.first, saved = Store.Text(key);
            if (!saved.empty())
            {
                const CarParts p = CarParts::Load(saved);
                for (int i = 0; i < CarParts::Count; ++i) for (int k = 1; k <= p.Owned[i]; ++k) back += CarParts::Price(old.second, i, k);
                Store.Erase(key);
            }
            Store.Erase(LookKey(old.first));
        }
        if (back == 0) return;
        Money = std::min(Money + back, MostCoins);
        Store.SetInt(merge::Coins, Money);
        Store.SetText(merge::Cars, text::Join(OwnedCars, ','));
        Store.SetInt("rally.pendente", 1);
    }

    std::string MapEnd(int map) const { return map == 0 ? "" : "." + (*Worlds)[map].Key; }
    std::string LapRecord(int map) const { return "rally.melhorVolta" + MapEnd(map); }
    std::string RaceRecord(int map, int laps) const { return "rally.melhorCorrida" + MapEnd(map) + LapSuffix((*Worlds)[map], laps); }

    bool Try(const std::string& key, float seconds)
    {
        const float old = Store.Float(key);
        if (seconds <= 0.f || (old > 0.f && seconds >= old)) return false;
        Store.SetFloat(key, seconds);
        Unsaved = true;
        return true;
    }

    std::vector<std::string> Numbers() const
    {
        std::vector<std::string> keys;
        for (int i = 0; i < static_cast<int>(Worlds->size()); ++i)
        {
            keys.push_back(LapRecord(i));
            for (int laps : LapChoices()) if (laps != (*Worlds)[i].Laps) keys.push_back(RaceRecord(i, laps));
        }
        return keys;
    }

    std::vector<std::string> Texts() const
    {
        std::vector<std::string> keys{merge::Cars, merge::Maps, "rally.carro", "rally.mapa", ControlsKey(), merge::Sends};
        for (const CarSpec& c : *Specs) { keys.push_back(LookKey(c.Key)); keys.push_back(merge::Parts + c.Key); }
        for (const auto& old : Retired()) keys.push_back(std::string(merge::Parts) + old.first);
        return keys;
    }

    /// O valor e o mesmo que o jogo usaria sem ele.
    bool Factory(const std::string& key, const std::string& value) const
    {
        for (const CarSpec& c : *Specs)
        {
            if (key == LookKey(c.Key)) return value == CarLook::For(c).Save();
            if (key == merge::Parts + c.Key) return value == CarParts().Save();
        }
        return false;
    }

    int Percent(const char* key, float otherwise) const { return text::Round(Clamp01(Store.Float(key, otherwise)) * 100.f); }

    /// Volumes (geral, motor, musica, ambiente), dificuldade, adversarios, voltas, tracado e batida.
    std::string Preferences() const
    {
        std::string s;
        for (int v : {Percent("rally.volume", 0.8f), Percent("rally.volumeMotor", 0.8f), Percent("rally.musica", 0.45f), Percent("rally.volumeAmbiente", 0.7f), Store.Int("rally.dificuldade", 1),
                      Store.Int("rally.adversarios", 3), Store.Int("rally.voltas", 0), Store.Int("rally.tracado", 2), Store.Int("rally.colisao", 1)})
            s += (s.empty() ? "" : ",") + std::to_string(v);
        return s;
    }

    /// Texto estragado e ignorado inteiro; numeros a mais, de uma versao mais nova, tambem.
    bool TakePreferences(const std::string& s)
    {
        static const char* const volumes[] = {"rally.volume", "rally.volumeMotor", "rally.musica", "rally.volumeAmbiente"};
        static const char* const rules[] = {"rally.dificuldade", "rally.adversarios", "rally.voltas", "rally.tracado", "rally.colisao"};
        const std::vector<std::string> p = text::Split(s, ',');
        int v[9] = {};
        if (p.size() < 9) return false;
        for (size_t i = 0; i < 9; ++i) if (!text::Int(p[i], v[i]) || v[i] < 0 || v[i] > 100) return false;
        // So o que mudou de verdade: o volume do aparelho pode ter mais casas que o da conta.
        for (int i = 0; i < 4; ++i) if (!Store.Has(volumes[i]) || Percent(volumes[i], 0.f) != v[i]) Store.SetFloat(volumes[i], static_cast<float>(v[i]) / 100.f);
        for (int i = 0; i < 5; ++i) Store.SetInt(rules[i], v[i + 4]);
        return true;
    }

    std::string Export(bool tight) const
    {
        std::string s = std::string(merge::Coins) + "=" + std::to_string(Store.Int(merge::Coins, StartCoins));
        for (const std::string& k : Texts())
        {
            const std::string v = Store.Text(k);
            if (!v.empty() && !(tight && Factory(k, v))) s += "\n" + k + "=" + v;
        }
        s += "\nrally.opcoes=" + Preferences();
        bool first = true;
        for (const std::string& k : Numbers())
        {
            const float v = Store.Float(k);
            if (v <= 0.f) continue;
            if (tight) s += (first ? "\n" + std::string(merge::Packed) + "=" : std::string(",")) + k.substr(std::string(merge::Record).size()) + ":";
            else s += "\n" + k + "=";
            s += std::to_string(text::Round(v * 1000.f));
            first = false;
        }
        return s;
    }

    /// Troca o progresso do aparelho pelo recebido. So aceita chaves conhecidas.
    void Import(const std::string& data)
    {
        const std::vector<std::string> texts = Texts(), numbers = Numbers();
        Store.Erase(merge::Coins);
        // Conta gravada antes de os controles irem para o banco: fica com os deste aparelho, que sobem em seguida.
        const bool keep = data.find("\n" + std::string(ControlsKey()) + "=") == std::string::npos;
        if (keep && !Controls().empty()) Store.SetInt("rally.pendente", 1);
        for (const std::string& k : texts) if (!(keep && k == ControlsKey())) Store.Erase(k);
        for (const std::string& k : numbers) Store.Erase(k);
        bool options = false;
        int n = 0;
        for (const std::string& line : text::Split(data, '\n'))
        {
            const size_t cut = line.find('=');
            if (cut == std::string::npos || cut < 1) continue;
            const std::string key = line.substr(0, cut), value = line.substr(cut + 1);
            if (key == merge::Packed)
            {
                for (const std::string& r : text::Split(value, ','))
                {
                    const size_t colon = r.find(':');
                    if (colon == std::string::npos || colon < 1) continue;
                    const std::string record = merge::Record + r.substr(0, colon);
                    if (Has(numbers, record) && text::Int(r.substr(colon + 1), n) && n > 0) Store.SetFloat(record, static_cast<float>(n) * 0.001f);
                }
            }
            else if (key == merge::Coins) { if (text::Int(value, n)) Store.SetInt(key, ClampInt(n, 0, MostCoins)); }
            else if (key == "rally.opcoes") options = TakePreferences(value);
            else if (Has(texts, key)) Store.SetText(key, value);
            else if (Has(numbers, key) && text::Int(value, n) && n > 0) Store.SetFloat(key, static_cast<float>(n) * 0.001f);
        }
        // Conta de antes das preferencias: tambem fica com as deste aparelho.
        if (!options) Store.SetInt("rally.pendente", 1);
        Load();
        Save();
        if (OnReplaced) OnReplaced();
    }

    /// Nome sorteado, so para distinguir os aparelhos da mesma conta.
    std::string Device()
    {
        std::string d = Store.Text("rally.aparelho");
        if (!d.empty()) return d;
        for (int i = 0; i < 5; ++i) d += "abcdefghijkmnpqrstuvwxyz23456789"[Random(0, 32)];
        Store.SetText("rally.aparelho", d);
        return d;
    }

    /// Guarda a parte o que esta conta ainda nao recebeu, para juntar quando ela for aberta de novo aqui.
    void Keep(const std::string& tag)
    {
        if (!Pending()) return;
        Store.SetText("rally.guardado." + tag, std::to_string(Store.Int("rally.revisao", 0)) + "\n\n" + Store.Text("rally.conhecido") + "\n\n" + Export());
    }
};
}
