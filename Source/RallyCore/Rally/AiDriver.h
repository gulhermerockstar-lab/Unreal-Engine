#pragma once
// Piloto automatico: mira um ponto a frente, calcula a velocidade que a curva permite e usa os comandos do jogador.
// Porte de Nucleo/AiDriver.cs (com o mesmo sorteio) e da parte de RaceManager que escolhe a folga e o ritmo.
#include "Rally/Track.h"
#include "Rally/Types.h"
#include "Rally/Tyre.h"

namespace rally
{
/// Mesmos numeros do System.Random com semente do .NET.
class NetRandom
{
public:
    explicit NetRandom(int seed)
    {
        const int sub = seed == INT32_MIN ? INT32_MAX : seed < 0 ? -seed : seed;
        int mj = 161803398 - sub, mk = 1, ii = 0;
        a[55] = mj;
        for (int i = 1; i < 55; i++)
        {
            if ((ii += 21) >= 55) ii -= 55;
            a[ii] = mk;
            mk = Wrap(int64_t(mj) - mk);
            if (mk < 0) mk = Wrap(int64_t(mk) + INT32_MAX);
            mj = a[ii];
        }
        for (int k = 1; k < 5; k++)
            for (int i = 1; i < 56; i++)
            {
                int n = i + 30;
                if (n >= 55) n -= 55;
                a[i] = Wrap(int64_t(a[i]) - a[1 + n]);
                if (a[i] < 0) a[i] = Wrap(int64_t(a[i]) + INT32_MAX);
            }
    }
    double NextDouble() { return Sample() * (1.0 / INT32_MAX); }
    int Next(int below) { return int(NextDouble() * below); }
    int Next(int from, int below) { return int(NextDouble() * (int64_t(below) - from)) + from; }
    float Roll(float from, float to) { return from + (to - from) * float(NextDouble()); }

private:
    static int Wrap(int64_t v) { return int(int32_t(uint32_t(v))); }
    int Sample()
    {
        if (++p >= 56) p = 1;
        if (++q >= 56) q = 1;
        int r = Wrap(int64_t(a[p]) - a[q]);
        if (r == INT32_MAX) r--;
        if (r < 0) r += INT32_MAX;
        return a[p] = r;
    }
    int a[56] = {}, p = 0, q = 21;
};

/// Jeito de um piloto: sorteado a cada corrida.
struct Nature
{
    float Skill = 1.f;    // 1 = no limite
    float Lane = 0.f;     // lado preferido
    float Mood = 0.f;     // quanto o ritmo varia
    float Wander = 0.f;   // quanto troca de faixa
    float Mistakes = 0.f; // erros por minuto
    float Reaction = 0.f; // atraso na largada, s
    int Seed = 1;

    /// strength: 0,94 a 1,05 conforme a forca sorteada.
    static Nature Draw(NetRandom& dice, Difficulty level, float strength)
    {
        static const float skill[] = {0.80f, 0.93f, 1.07f};
        const int hard = int(level);
        Nature n;
        n.Skill = (strength + dice.Roll(-0.035f, 0.035f)) * skill[hard];
        n.Lane = dice.Roll(-2.2f, 2.2f);
        n.Mood = dice.Roll(0.02f, 0.09f);
        n.Wander = dice.Roll(0.4f, 2.f);
        n.Mistakes = dice.Roll(0.5f, 1.5f) * (2.6f - 0.8f * float(hard));
        n.Reaction = dice.Roll(0.f, 0.65f - 0.15f * float(hard));
        n.Seed = dice.Next(1, 1000000);
        return n;
    }
};

/// Ritmo ajustado pela distancia ao jogador (lead > 0: o rival esta na frente).
inline float RivalPace(Difficulty level, float lead)
{
    static const float band[] = {0.0010f, 0.0006f, 0.0003f};
    return Clamp(1.f - lead * band[int(level)], 0.90f, 1.05f);
}

/// Alguem parado ou freando na mesma linha: freia em vez de bater na traseira.
inline bool MustBrake(float mySpeed, float otherSpeed, float room, float myLateral, float otherLateral)
{
    const float closing = mySpeed - otherSpeed;
    return std::fabs(otherLateral - myLateral) < 2.1f && closing > 2.5f && room < 5.5f + closing * closing / 14.f;
}

/// Angulo com sinal, em graus, de "a" para "b" em torno do eixo Y (positivo = direita).
inline float YawBetween(const Vec3& a, const Vec3& b)
{
    const Vec3 u = a.Unit(), v = b.Unit();
    const float deg = std::acos(Clamp(Dot(u, v), -1.f, 1.f)) * Rad2Deg;
    return Cross(a, b).y < 0.f ? -deg : deg;
}

class AiDriver
{
public:
    /// Chuva de 0 a 1: muda a velocidade que ele acha segura.
    float Rain = 0.f;

    AiDriver(const Track& t, float skillLevel, float preferred) : track(&t), skill(skillLevel), lane(preferred), offset(preferred), laneNow(preferred) {}
    AiDriver(const Track& t, const Nature& n) : AiDriver(t, n.Skill, n.Lane)
    {
        nature = n;
        random = NetRandom(n.Seed);
        alive = true;
        delay = n.Reaction;
        untilMistake = NextMistake();
    }

    bool WantsRespawn() const { return wantsRespawn; }
    void Reset() { stuck = reversing = 0.f; wantsRespawn = false; offset = laneNow; }

    /// gap: metros ate o carro da frente (grande se nao houver) e gapLateral o lado dele; pace 0,90 a 1,05; tyres = CarSpec.Grip.
    DriveInput Step(float dt, const Vec3& position, const Vec3& forward, const Vec3& velocity, float distance, float lateral, float gap, float gapLateral, float pace, float tyres = 1.f)
    {
        DriveInput d;
        Feel(dt);
        const float speed = Dot(velocity, forward);

        // Desvia de quem esta na frente; senao volta aos poucos para a sua faixa.
        float wanted = laneNow;
        if (gap < 16.f && std::fabs(gapLateral - lateral) < 2.4f) wanted = gapLateral > 0.f ? gapLateral - 3.1f : gapLateral + 3.1f;
        offset = MoveTowards(offset, Clamp(wanted, -3.6f, 3.6f), dt * 2.2f);

        const float look = 7.f + std::fmax(speed, 0.f) * 0.52f;
        const Sample aim = track->At(distance + look);
        const float inside = Clamp(aim.Curvature * 95.f, -1.6f, 1.6f);
        Vec3 to = aim.Position + aim.Right * track->OutMetres(Clamp(offset + inside, -4.f, 4.f)) - position;
        to.y = 0.f;
        const Vec3 flat = Vec3(forward.x, 0.f, forward.z).Unit();
        const float angle = YawBetween(flat, to);
        // Contraesterco: corrige pela direcao em que o carro realmente anda.
        const float slip = speed > 5.f ? YawBetween(flat, Vec3(velocity.x, 0.f, velocity.z)) : 0.f;
        d.Steer = Clamp(angle / 21.f + slip * 0.012f, -1.f, 1.f);

        // Menor velocidade segura nos proximos metros, contando a freada ate la.
        const float grip = 5.1f * skill * form * pace * tyres;
        float limit = 60.f;
        for (float s = 4.f; s < 95.f; s += 6.f)
        {
            const float k = std::fabs(track->At(distance + s).Curvature);
            const float hold = Grip(track->RoadSurface(distance + s), Rain) / 0.95f;
            const float corner = std::sqrt(grip * hold / std::fmax(k, 0.0008f));
            limit = std::fmin(limit, std::sqrt(corner * corner + 2.f * 3.4f * std::fmax(0.f, s - 5.f)));
        }
        if (std::fabs(slip) > 25.f) limit *= 0.8f;
        // Erros de gente: freia tarde, alivia sem precisar ou abre demais na curva.
        if (mistake > 0.f)
        {
            limit *= kind == 0 ? 1.13f : kind == 1 ? 0.78f : 1.04f;
            if (kind == 2) d.Steer *= 0.72f;
        }
        const float error = limit - speed;
        d.Throttle = Clamp01(error * 0.35f + 0.12f);
        d.Brake = error < -1.2f ? Clamp01(-error * 0.16f) : 0.f;

        if (delay > 0.f) { delay -= dt; d.Throttle = 0.f; return d; }

        // Preso no barranco: da re; se nao resolver, pede para voltar a pista.
        stuck = std::fabs(speed) < 1.2f ? stuck + dt : std::fmax(0.f, stuck - dt * 2.f);
        if (stuck > 1.8f && reversing <= 0.f) reversing = 1.6f;
        wantsRespawn = stuck > 6.f || std::fabs(lateral) > 24.f;
        if (reversing > 0.f)
        {
            reversing -= dt;
            d.Throttle = 0.f;
            d.Brake = 1.f;
            d.Steer = -d.Steer;
        }
        return d;
    }

private:
    float NextMistake() { return nature.Mistakes > 0.f ? random.Roll(0.5f, 1.5f) * 60.f / nature.Mistakes : 3.4e38f; }
    void Feel(float dt)
    {
        if (!alive) return;
        change -= dt;
        if (change <= 0.f)
        {
            change = random.Roll(4.f, 11.f);
            formGoal = 1.f + random.Roll(-nature.Mood, nature.Mood);
            laneNow = Clamp(lane + random.Roll(-nature.Wander, nature.Wander), -3.f, 3.f);
        }
        form = MoveTowards(form, formGoal, dt * 0.05f);
        mistake -= dt;
        untilMistake -= dt;
        if (untilMistake > 0.f) return;
        untilMistake = NextMistake();
        mistake = random.Roll(0.6f, 1.4f);
        kind = random.Next(3);
    }

    const Track* track;
    float skill, lane, offset, laneNow;
    float stuck = 0.f, reversing = 0.f, form = 1.f, formGoal = 1.f, change = 0.f, delay = 0.f, mistake = 0.f, untilMistake = 3.4e38f;
    Nature nature;
    NetRandom random{1};
    bool alive = false, wantsRespawn = false;
    int kind = 0;
};
}
