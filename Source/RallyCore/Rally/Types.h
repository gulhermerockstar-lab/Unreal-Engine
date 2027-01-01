#pragma once
// Tipos comuns do nucleo. C++17 puro: nada daqui pode incluir cabecalhos da Unreal.
#include <cmath>
#include <cstdint>
#include <string>
#include <vector>

namespace rally
{
constexpr float Pi = 3.14159265358979f;
constexpr float Deg2Rad = Pi / 180.f;
constexpr float Rad2Deg = 180.f / Pi;

/// Mesma ordem do jogo original (TrackLayout.cs). Gravada nos arquivos: nao reordenar.
enum class Surface : uint8_t { PackedSnow, Ice, DeepSnow, Gravel, Dirt, Mud, Grass, Asphalt, Sand, Count };

enum class Difficulty : uint8_t { Easy, Medium, Hard };

inline float Clamp(float v, float a, float b) { return v < a ? a : v > b ? b : v; }
inline int ClampInt(int v, int a, int b) { return v < a ? a : v > b ? b : v; }
inline float Clamp01(float v) { return Clamp(v, 0.f, 1.f); }
inline float Lerp(float a, float b, float t) { return a + (b - a) * Clamp01(t); }
inline float InverseLerp(float a, float b, float v) { return a == b ? 0.f : Clamp01((v - a) / (b - a)); }
inline float Repeat(float t, float l) { return Clamp(t - std::floor(t / l) * l, 0.f, l); }
inline float MoveTowards(float c, float t, float d) { return std::fabs(t - c) <= d ? t : c + (t > c ? d : -d); }
inline float SmoothStep01(float t) { t = Clamp01(t); return t * t * (3.f - 2.f * t); }
inline float Sign(float f) { return f >= 0.f ? 1.f : -1.f; }

/// Metros, Y para cima, Z para a frente, X para a direita (eixos do jogo original).
struct Vec3
{
    float x = 0.f, y = 0.f, z = 0.f;
    Vec3() = default;
    Vec3(float X, float Y, float Z) : x(X), y(Y), z(Z) {}
    Vec3 operator+(const Vec3& o) const { return {x + o.x, y + o.y, z + o.z}; }
    Vec3 operator-(const Vec3& o) const { return {x - o.x, y - o.y, z - o.z}; }
    Vec3 operator*(float f) const { return {x * f, y * f, z * f}; }
    float SqrLen() const { return x * x + y * y + z * z; }
    float Len() const { return std::sqrt(SqrLen()); }
    Vec3 Unit() const { const float l = Len(); return l > 1e-5f ? *this * (1.f / l) : Vec3(); }
};
inline float Dot(const Vec3& a, const Vec3& b) { return a.x * b.x + a.y * b.y + a.z * b.z; }
inline Vec3 Cross(const Vec3& a, const Vec3& b) { return {a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x}; }

/// O que o motorista (pessoa ou computador) pede ao carro.
struct DriveInput
{
    float Steer = 0.f;     // -1 a 1
    float Throttle = 0.f;  // 0 a 1
    float Brake = 0.f;     // 0 a 1
    float Handbrake = 0.f; // 0 a 1
};
}
