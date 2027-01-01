#pragma once
// Controles da tela: posicao, tamanho, transparencia e leitura dos dedos (TouchLayout.cs e TouchControls.cs).
// Unidades da tela de referencia: 1080 de altura, largura livre; origem no canto de cima, a esquerda, Y para baixo.
// O texto salvo e o do original (ancora + deslocamento com Y para cima), para a conta valer nos dois jogos.
#include "Rally/ProfileData.h"
#include "Rally/Types.h"
#include <algorithm>
#include <string>
#include <vector>

namespace rally
{
struct TouchLayout
{
    static constexpr float Height = 1080.f, MinSize = 0.6f, MaxSize = 1.6f, MinAlpha = 0.25f;
    enum Id { Wheel, Left, Right, Level, Gas, Brake, Hand, GearUp, GearDown, Pause, Camera, Track, Count };
    enum class Corner : uint8_t { BottomLeft, BottomRight, TopRight };

    struct Item
    {
        const char* Name;
        Corner At;
        float W, H;
        float HomeX, HomeY; // centro em relacao ao canto, Y para cima
        float X, Y, Size;
    };
    struct Box { float X, Y, W, H; bool Has(float x, float y) const { return x >= X && y >= Y && x <= X + W && y <= Y + H; } float CenterX() const { return X + W * 0.5f; } float CenterY() const { return Y + H * 0.5f; } };

    std::vector<Item> Items;
    float Alpha = 1.f;

    TouchLayout()
    {
        // Canto do retangulo em relacao ao canto da tela, como no Hud.cs; aqui vira o centro.
        auto add = [this](const char* n, Corner c, float x, float y, float w, float h)
        {
            const float cx = c == Corner::BottomLeft ? x + w * 0.5f : x - w * 0.5f, cy = c == Corner::TopRight ? y - h * 0.5f : y + h * 0.5f;
            Items.push_back({n, c, w, h, cx, cy, cx, cy, 1.f});
        };
        add("VOLANTE", Corner::BottomLeft, 48.f, 40.f, 430.f, 430.f);
        add("ESQUERDA", Corner::BottomLeft, 40.f, 40.f, 226.f, 270.f);
        add("DIREITA", Corner::BottomLeft, 282.f, 40.f, 226.f, 270.f);
        add("NIVELAR", Corner::BottomLeft, 48.f, 40.f, 210.f, 110.f);
        add("ACELERADOR", Corner::BottomRight, -44.f, 40.f, 170.f, 480.f);
        add("FREIO", Corner::BottomRight, -238.f, 40.f, 190.f, 230.f);
        add("FREIO DE MÃO", Corner::BottomRight, -238.f, 290.f, 190.f, 230.f);
        add("MARCHA +", Corner::BottomRight, -452.f, 165.f, 120.f, 105.f);
        add("MARCHA -", Corner::BottomRight, -452.f, 40.f, 120.f, 105.f);
        add("PAUSA", Corner::TopRight, -36.f, -30.f, 150.f, 92.f);
        add("CÂMERA", Corner::TopRight, -200.f, -30.f, 170.f, 92.f);
        add("PISTA", Corner::TopRight, -384.f, -30.f, 150.f, 92.f);
    }

    /// Retangulo na tela de referencia, sempre dentro dela.
    Box Place(int i, float screenWidth) const
    {
        const Item& t = Items[i];
        const float w = t.W * t.Size, h = t.H * t.Size;
        const float ax = t.At == Corner::BottomLeft ? 0.f : screenWidth, ay = t.At == Corner::TopRight ? 0.f : Height;
        const float cx = Clamp(ax + t.X, w * 0.5f, std::max(w * 0.5f, screenWidth - w * 0.5f)), cy = Clamp(ay - t.Y, h * 0.5f, std::max(h * 0.5f, Height - h * 0.5f));
        return {cx - w * 0.5f, cy - h * 0.5f, w, h};
    }

    /// Arrasta um controle; o lugar que vale e o que coube na tela.
    void Drag(int i, float dx, float dy, float screenWidth)
    {
        Item& t = Items[i];
        t.X += dx;
        t.Y -= dy;
        const Box b = Place(i, screenWidth);
        t.X = b.CenterX() - (t.At == Corner::BottomLeft ? 0.f : screenWidth);
        t.Y = (t.At == Corner::TopRight ? 0.f : Height) - b.CenterY();
    }
    void Resize(int i, float step) { Items[i].Size = Clamp(Items[i].Size + step, MinSize, MaxSize); }
    void Restore() { for (Item& t : Items) { t.X = t.HomeX; t.Y = t.HomeY; t.Size = 1.f; } Alpha = 1.f; }

    /// Quais controles aparecem com o tipo de direcao e o cambio escolhidos.
    static bool Shown(int id, int steering, bool manual)
    {
        if (id == Wheel) return steering == 0;
        if (id == Left || id == Right) return steering == 1;
        if (id == Level) return steering == 2;
        return (id != GearUp && id != GearDown) || manual;
    }

    std::string Save(const ControlOptions& options) const
    {
        std::string s = text::Short(Alpha, 3);
        for (const Item& t : Items) s += std::string("|") + t.Name + ":" + text::Short(t.X, 1) + ":" + text::Short(t.Y, 1) + ":" + text::Short(t.Size, 3);
        return s + "|" + options.Pack();
    }

    /// O que nao der para ler fica no padrao.
    void Load(const std::string& saved)
    {
        Restore();
        const std::vector<std::string> parts = text::Split(saved, '|');
        float v = 0.f;
        if (text::Float(parts[0], v)) Alpha = Clamp(v, MinAlpha, 1.f);
        for (size_t k = 1; k < parts.size(); ++k)
        {
            const std::vector<std::string> p = text::Split(parts[k], ':');
            float x = 0.f, y = 0.f, size = 0.f;
            if (p.size() != 4 || !text::Float(p[1], x) || !text::Float(p[2], y) || !text::Float(p[3], size)) continue;
            for (Item& t : Items) if (p[0] == t.Name) { t.X = x; t.Y = y; t.Size = Clamp(size, MinSize, MaxSize); }
        }
    }
};

/// Le os dedos: cada um fica preso ao controle em que encostou. Sem nenhum dedo, tudo volta sozinho.
class TouchPad
{
public:
    static constexpr int Fingers = 10;
    float Steer = 0.f, Gas = 0.f, Brake = 0.f, Hand = 0.f;
    float WheelAngle = 0.f;            // graus, para desenhar o volante
    float LookX = 0.f, LookY = 0.f;    // graus arrastados desde a ultima leitura
    bool Parked = false;               // a camera ficou onde o dedo deixou
    bool CenterLook = false;           // dois toques: volta para tras do carro

    void Reset() { *this = TouchPad(); }

    /// Encostou. Devolve o controle tocado (TouchLayout::Id) ou -1 para a tela livre, que gira a camera.
    int Down(int finger, float x, float y, const TouchLayout& layout, float screenWidth, int steering, bool manual)
    {
        if (finger < 0 || finger >= Fingers) return -1;
        Finger& f = All[finger];
        f = Finger();
        f.On = true;
        f.X = x;
        f.Y = y;
        f.Target = -1;
        for (int i = TouchLayout::Count - 1; i >= 0; --i)
            if (TouchLayout::Shown(i, steering, manual) && layout.Place(i, screenWidth).Has(x, y)) { f.Target = i; break; }
        // Um controle de segurar obedece so ao primeiro dedo.
        for (int k = 0; k < Fingers; ++k) if (k != finger && All[k].On && All[k].Target == f.Target) f.Second = true;
        f.Box = f.Target >= 0 ? layout.Place(f.Target, screenWidth) : TouchLayout::Box{0.f, 0.f, 0.f, 0.f};
        if (f.Target == TouchLayout::Wheel) f.Angle = AngleOf(f);
        return f.Target;
    }

    void Move(int finger, float x, float y)
    {
        if (finger < 0 || finger >= Fingers || !All[finger].On) return;
        Finger& f = All[finger];
        const float dx = x - f.X, dy = y - f.Y;
        f.X = x;
        f.Y = y;
        f.Far += std::fabs(dx) + std::fabs(dy);
        if (f.Second) return;
        if (f.Target == TouchLayout::Wheel)
        {
            const float a = AngleOf(f);
            float d = Repeat(a - f.Angle, 360.f);
            if (d > 180.f) d -= 360.f;
            f.Angle = a;
            Turned += d;
        }
        else if (f.Target < 0 && f.Far > 12.f)
        {
            // Metade da altura da tela da meia volta.
            LookX += dx * 360.f / TouchLayout::Height;
            LookY -= dy * 360.f / TouchLayout::Height;
            Parked = true;
        }
    }

    void Up(int finger, float now)
    {
        if (finger < 0 || finger >= Fingers || !All[finger].On) return;
        Finger& f = All[finger];
        if (f.Target < 0 && f.Far <= 12.f)
        {
            if (now - Tapped < 0.6f) { CenterLook = true; Parked = false; Tapped = -9.f; } else Tapped = now;
        }
        f.On = false;
        // Quem esperava atras dele assume o controle.
        for (Finger& o : All) if (o.On && o.Second && o.Target == f.Target) { o.Second = false; if (o.Target == TouchLayout::Wheel) o.Angle = AngleOf(o); break; }
    }

    /// steering: 0 volante, 1 setas, 2 inclinacao (tilt em graus, ja descontado o nivel).
    void Step(float dt, int steering, float sensitivity, float tilt)
    {
        const Finger* wheel = Held(TouchLayout::Wheel);
        const float full = 110.f / sensitivity;
        if (steering == 0)
        {
            WheelAngle = wheel ? Clamp(WheelAngle + Turned, -full, full) : MoveTowards(WheelAngle, 0.f, dt * 520.f);
            const float s = WheelAngle / full;
            Steer = Sign(s) * std::pow(std::fabs(s), 1.15f);
        }
        else if (steering == 1)
        {
            const float want = (Held(TouchLayout::Right) ? 1.f : 0.f) - (Held(TouchLayout::Left) ? 1.f : 0.f);
            const bool back = want == 0.f || want * Steer < 0.f;
            Steer = MoveTowards(Steer, want, dt * 3.2f * sensitivity * (back ? 2.f : 0.75f + 0.6f * std::fabs(Steer)));
        }
        else
        {
            const float far = std::fabs(tilt), want = far <= 1.5f ? 0.f : Sign(tilt) * std::pow(Clamp01((far - 1.5f) / (34.f / sensitivity - 1.5f)), 1.2f);
            Steer += (want - Steer) * (1.f - std::exp(-dt * 20.f));
        }
        Turned = 0.f;

        float gas = 0.f;
        if (const Finger* f = Held(TouchLayout::Gas)) gas = Clamp01(((f->Box.Y + f->Box.H - f->Y) / std::max(1.f, f->Box.H) - 0.06f) / 0.84f);
        Gas = MoveTowards(Gas, gas, dt * 6.f);
        Press(Brake, TouchLayout::Brake, 4.5f, dt);
        Press(Hand, TouchLayout::Hand, 9.f, dt);
    }

    bool Pressed(int id) const { return Held(id) != nullptr; }

private:
    struct Finger { bool On = false, Second = false; int Target = -1; float X = 0.f, Y = 0.f, Angle = 0.f, Far = 0.f; TouchLayout::Box Box{0.f, 0.f, 0.f, 0.f}; };
    Finger All[Fingers];
    float Turned = 0.f, Tapped = -9.f;

    /// Angulo do dedo em volta do centro, positivo no sentido horario.
    static float AngleOf(const Finger& f) { return std::atan2(f.X - f.Box.CenterX(), f.Box.CenterY() - f.Y) * Rad2Deg; }
    const Finger* Held(int id) const { for (const Finger& f : All) if (f.On && !f.Second && f.Target == id) return &f; return nullptr; }
    void Press(float& v, int id, float rise, float dt) { const bool on = Pressed(id); v = MoveTowards(v, on ? 1.f : 0.f, dt * (on ? rise : 9.f)); }
};
}
