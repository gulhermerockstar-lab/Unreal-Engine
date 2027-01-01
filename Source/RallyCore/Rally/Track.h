#pragma once
// A estrada de um mapa: linha central, pisos e tracado ideal. Lida de Content/Data/tracks/<mapa>.rtrk.
// Project, At e SurfaceAt fazem as mesmas contas de RoadPath.cs e TrackLayout.cs.
#include "Rally/Types.h"
#include <algorithm>
#include <cfloat>
#include <cstring>

namespace rally
{
/// Ruido do jogo original (Noise.cs), igual em qualquer aparelho.
namespace noise
{
inline float Hash(int x, int y)
{
    uint32_t h = static_cast<uint32_t>(x) * 374761393u + static_cast<uint32_t>(y) * 668265263u;
    h = (h ^ (h >> 13)) * 1274126177u;
    return static_cast<float>((h ^ (h >> 16)) & 0xFFFFFFu) / static_cast<float>(0xFFFFFF);
}
inline float Ease(float t) { return t * t * t * (t * (t * 6.f - 15.f) + 10.f); }
inline float Smooth(float x, float y)
{
    const float fx = std::floor(x), fy = std::floor(y);
    const int ix = static_cast<int>(fx), iy = static_cast<int>(fy);
    const float tx = Ease(x - fx), ty = Ease(y - fy);
    const float a0 = Hash(ix, iy), a1 = Hash(ix + 1, iy), b0 = Hash(ix, iy + 1), b1 = Hash(ix + 1, iy + 1);
    const float a = a0 + (a1 - a0) * tx, b = b0 + (b1 - b0) * tx;
    return (a + (b - a) * ty) * 2.f - 1.f;
}
inline float SmoothStep(float from, float to, float v) { return Ease(Clamp01((v - from) / (to - from))); }
}

struct Sample
{
    Vec3 Position;
    Vec3 Forward, Right;   // horizontais
    float Curvature = 0.f; // 1/m, positivo = curva para a direita
};

/// Uma linha central amostrada a cada ~2 m, com busca rapida do ponto mais proximo.
class Path
{
public:
    std::vector<Sample> Samples;
    float LengthM = 0.f, Step = 2.f, Start = 0.f, Wide = 0.f;
    bool Closed = true;

    /// Da largura comum (6 = borda da pista) para metros de verdade, nas rodovias largas.
    float Out(float lateral) const
    {
        const float a = std::fabs(lateral);
        return Wide <= 0.f ? lateral : a <= Edge ? lateral * (Edge + Wide) / Edge : lateral + Sign(lateral) * Wide;
    }

    int Index(int i) const
    {
        const int n = static_cast<int>(Samples.size());
        return Closed ? (i % n + n) % n : ClampInt(i, 0, n - 1);
    }

    Sample At(float distance) const
    {
        const float d = (Closed ? Repeat(distance + Start, LengthM) : Clamp(distance + Start, 0.f, LengthM)) / Step;
        const int i = Index(static_cast<int>(d)), j = Index(static_cast<int>(d) + 1);
        const float t = d - std::floor(d);
        Sample s = Samples[i];
        const Sample& q = Samples[j];
        s.Position = s.Position + (q.Position - s.Position) * t;
        s.Forward = (s.Forward + (q.Forward - s.Forward) * t).Unit();
        s.Right = {s.Forward.z, 0.f, -s.Forward.x};
        s.Curvature += (q.Curvature - s.Curvature) * t;
        return s;
    }

    void Project(float x, float z, float& distance, float& lateral, float& height) const
    {
        int coarse = Nearest(x, z);
        int best = coarse;
        float bestSq = Sq(coarse, x, z);
        for (int k = 1 - Stride; k < Stride; k++)
        {
            const int i = Index(coarse + k);
            const float sq = Sq(i, x, z);
            if (sq < bestSq) { bestSq = sq; best = i; }
        }
        const Sample& s = Samples[best];
        const float dx = x - s.Position.x, dz = z - s.Position.z;
        const float along = Clamp(dx * s.Forward.x + dz * s.Forward.z, -Step, Step);
        const float side = dx * s.Right.x + dz * s.Right.z;
        lateral = In(std::sqrt(std::max(0.f, bestSq - along * along)) * (side < 0.f ? -1.f : 1.f));
        distance = best * Step + along - Start;
        if (Closed) distance = Repeat(distance, LengthM);
        const int next = Index(best + (along >= 0.f ? 1 : -1));
        height = s.Position.y + (Samples[next].Position.y - s.Position.y) * std::fabs(along) / Step;
    }

    /// Falso quando a estrada com certeza passa mais longe do que range.
    bool Near(float x, float z, float range) const
    {
        const float r = range + Wide;
        return x >= LowX - r && z >= LowZ - r && x <= HighX + r && z <= HighZ + r;
    }

    /// Chamar depois de preencher Samples.
    void Build()
    {
        LowX = LowZ = FLT_MAX; HighX = HighZ = -FLT_MAX;
        for (const Sample& s : Samples)
        {
            LowX = std::min(LowX, s.Position.x); LowZ = std::min(LowZ, s.Position.z);
            HighX = std::max(HighX, s.Position.x); HighZ = std::max(HighZ, s.Position.z);
        }
        Columns = static_cast<int>((HighX - LowX) / Cell) + 1;
        Rows = static_cast<int>((HighZ - LowZ) / Cell) + 1;
        Cells.assign(static_cast<size_t>(Columns) * Rows, {});
        for (int i = 0; i < static_cast<int>(Samples.size()); i += Stride)
            Cells[CellZ(Samples[i].Position.z) * Columns + CellX(Samples[i].Position.x)].push_back(i);
    }

private:
    static constexpr float Edge = 6.f, Cell = 40.f;
    static constexpr int Stride = 4;
    float LowX = 0.f, LowZ = 0.f, HighX = 0.f, HighZ = 0.f;
    int Columns = 0, Rows = 0;
    std::vector<std::vector<int>> Cells;

    float In(float metres) const
    {
        const float a = std::fabs(metres);
        return Wide <= 0.f ? metres : a <= Edge + Wide ? metres * Edge / (Edge + Wide) : metres - Sign(metres) * Wide;
    }
    int CellX(float x) const { return ClampInt(static_cast<int>(std::floor((x - LowX) / Cell)), 0, Columns - 1); }
    int CellZ(float z) const { return ClampInt(static_cast<int>(std::floor((z - LowZ) / Cell)), 0, Rows - 1); }
    float Sq(int i, float x, float z) const
    {
        const float dx = x - Samples[i].Position.x, dz = z - Samples[i].Position.z;
        return dx * dx + dz * dz;
    }

    /// Amostra grossa (multipla de Stride) mais proxima: aneis de celulas em volta do ponto, ate nenhuma celula nova poder ganhar.
    int Nearest(float x, float z) const
    {
        const int cx = CellX(x), cz = CellZ(z), most = std::max(Columns, Rows);
        int best = 0;
        float bestSq = FLT_MAX;
        for (int ring = 0; ring <= most; ring++)
        {
            if (bestSq < FLT_MAX)
            {
                // Distancia minima ate qualquer celula deste anel, vale tambem para pontos fora da grade.
                const float gap = std::min(std::min(x - (LowX + (cx - ring + 1) * Cell), LowX + (cx + ring) * Cell - x),
                                           std::min(z - (LowZ + (cz - ring + 1) * Cell), LowZ + (cz + ring) * Cell - z));
                const bool inside = x >= LowX && x <= HighX && z >= LowZ && z <= HighZ;
                if (inside && gap > 0.f && gap * gap > bestSq) break;
            }
            for (int j = cz - ring; j <= cz + ring; j++)
            {
                if (j < 0 || j >= Rows) continue;
                const bool edge = j == cz - ring || j == cz + ring;
                for (int i = cx - ring; i <= cx + ring; i += edge || ring == 0 ? 1 : 2 * ring)
                {
                    if (i < 0 || i >= Columns) continue;
                    for (int k : Cells[j * Columns + i])
                    {
                        const float sq = Sq(k, x, z);
                        if (sq < bestSq || (sq == bestSq && k < best)) { bestSq = sq; best = k; }
                    }
                }
            }
        }
        return best;
    }
};

class Track
{
public:
    struct Side { Path Road; Surface Floor = Surface::Dirt; };
    struct Pool { float x = 0.f, z = 0.f, rx = 1.f, rz = 1.f; };

    std::string Key;
    Path Main;
    std::vector<Side> Extra;

    float Length() const { return Main.LengthM; }
    Sample At(float distance) const { return Main.At(distance); }
    /// lateral: 6 e sempre a borda da pista; OutMetres converte para metros nas rodovias largas.
    void Project(float x, float z, float& distance, float& lateral, float& height) const { Main.Project(x, z, distance, lateral, height); }
    float OutMetres(float lateral) const { return Main.Out(lateral); }
    /// Distancias dos checkpoints a partir do portico; o ultimo e a chegada.
    const std::vector<float>& Checkpoints() const { return Gates; }
    float HalfWidth() const { return 6.f; }

    /// Tracado ideal: afastamento do centro (m) e velocidade (m/s) a uma distancia.
    float LineOffset(float distance) const { return Interpolate(Offsets, distance); }
    float LineSpeed(float distance) const { return Interpolate(Speeds, distance); }

    Surface RoadSurface(float distance) const
    {
        if (Chunks.empty()) return Ground;
        const int i = static_cast<int>(Repeat(distance + Main.Start, Main.LengthM) / Main.Step) / ChunkSamples;
        return Chunks[ClampInt(i, 0, static_cast<int>(Chunks.size()) - 1)];
    }

    /// Quanto de gelo ou lama aparece na estrada, de 0 a 1.
    float RoadPatch(float distance, float lateral) const
    {
        const float n = noise::Smooth(distance / 21.f + 5.f, lateral / 5.f + 2.f) * 0.7f + noise::Smooth(distance / 6.f, lateral / 2.5f) * 0.3f;
        return noise::SmoothStep(PatchFrom, PatchTo, n) * (1.f - noise::SmoothStep(4.5f, 6.f, std::fabs(lateral)));
    }

    Surface SurfaceAt(float distance, float lateral, float x, float z) const
    {
        if (std::fabs(lateral) <= 6.6f)
        {
            const Surface road = RoadSurface(distance);
            return road != Surface::Asphalt && RoadPatch(distance, lateral) > 0.5f ? Patch : road;
        }
        if (CitySize > 0.f && CityDistance(x, z) < 0.f) return Surface::Asphalt;
        for (const Side& s : Extra)
        {
            if (!s.Road.Near(x, z, 7.f)) continue;
            float d, l, h;
            s.Road.Project(x, z, d, l, h);
            if (std::fabs(l) < 6.6f) return s.Floor;
        }
        if (HasSea && Coast(x, z) < 48.f) return Surface::Sand;
        if (HasLake && LakeDistance(x, z) < 0.93f) return LakeIsWater ? Surface::Mud : Surface::Ice;
        return GroundAt(x, z);
    }

    /// Perfil da estrada de lado a lado, em metros acima do eixo.
    float RoadProfile(float lateral) const
    {
        const float d = std::fabs(lateral);
        return -0.012f * std::min(d, 6.f) + Berm * noise::SmoothStep(6.f, 8.3f, d) - (1.98f + Berm) * noise::SmoothStep(9.1f, 10.5f, d);
    }

    /// Nivel da agua funda em um ponto; NoWater onde nao ha.
    static constexpr float NoWater = -1.0e9f;
    float WaterLevel(float x, float z) const
    {
        if (HasSea && Coast(x, z) < 0.f) return SeaLevel;
        return HasLake && LakeIsWater && LakeDistance(x, z) < 1.f ? LakeLevel : NoWater;
    }

    /// Distancia ate a area urbana; negativa dentro dela.
    float CityDistance(float x, float z) const
    {
        if (CitySize <= 0.f) return 9999.f;
        const float h = CitySize * 0.5f + 8.f;
        float dx = std::fabs(x - CityX - CitySize * 0.5f) - h, dz = std::fabs(z - CityZ - CitySize * 0.5f) - h;
        if (dx <= 0.f && dz <= 0.f) return std::max(dx, dz);
        dx = std::max(dx, 0.f); dz = std::max(dz, 0.f);
        return std::sqrt(dx * dx + dz * dz);
    }

    float Coast(float x, float z) const
    {
        return HasSea ? x - CoastLine - 20.f * noise::Smooth(z / 150.f + Offset, 3.f) - 6.f * noise::Smooth(z / 42.f, 9.f) : 9999.f;
    }

    float LakeDistance(float x, float z) const
    {
        float best = FLT_MAX;
        for (const Pool& p : Pools)
        {
            const float dx = (x - p.x) / p.rx, dz = (z - p.z) / p.rz;
            best = std::min(best, std::sqrt(dx * dx + dz * dz));
        }
        return best * (1.f + 0.13f * noise::Smooth(x / 24.f + 40.f, z / 24.f));
    }

    static constexpr uint32_t Version = 1;

    /// Formato .rtrk (little-endian): ver Tools/Exporter/Trilha.cs, que escreve na mesma ordem.
    static bool Read(const uint8_t* data, size_t size, Track& out, std::string& erro)
    {
        Reader r{data, size, 0, true};
        out = Track();
        char magic[4] = {0, 0, 0, 0};
        r.Raw(magic, 4);
        if (!r.Ok || std::memcmp(magic, "RTRK", 4) != 0) { erro = "nao e um arquivo .rtrk"; return false; }
        if (r.U32() != Version) { erro = "versao de .rtrk desconhecida"; return false; }
        out.Key = r.Text();
        r.ReadPath(out.Main);
        r.Floats(out.Offsets); r.Floats(out.Speeds); r.Floats(out.Gates);
        uint32_t n = r.Count(1);
        for (uint32_t i = 0; i < n && r.Ok; i++) out.Chunks.push_back(r.Floor());
        out.Ground = r.Floor(); out.Patch = r.Floor();
        out.PatchFrom = r.F32(); out.PatchTo = r.F32(); out.Berm = r.F32();
        out.CityX = r.F32(); out.CityZ = r.F32(); out.CitySize = r.F32();
        out.HasSea = r.U32() != 0; out.CoastLine = r.F32(); out.Offset = r.F32(); out.SeaLevel = r.F32();
        out.HasLake = r.U32() != 0; out.LakeIsWater = r.U32() != 0; out.LakeLevel = r.F32();
        n = r.Count(16);
        for (uint32_t i = 0; i < n && r.Ok; i++) { Pool p; p.x = r.F32(); p.z = r.F32(); p.rx = r.F32(); p.rz = r.F32(); out.Pools.push_back(p); }
        n = r.Count(16);
        for (uint32_t i = 0; i < n && r.Ok; i++) { out.Extra.emplace_back(); out.Extra.back().Floor = r.Floor(); r.ReadPath(out.Extra.back().Road); }
        // Pisos por regiao, so no mundo aberto.
        out.GridX = r.F32(); out.GridZ = r.F32(); out.GridCell = r.F32();
        out.GridColumns = r.U32(); out.GridRows = r.U32();
        n = r.Count(1);
        if (r.Ok && n != static_cast<uint64_t>(out.GridColumns) * out.GridRows) r.Ok = false;
        for (uint32_t i = 0; i < n && r.Ok; i++) out.Grid.push_back(r.Floor());
        const size_t m = out.Main.Samples.size();
        if (!r.Ok || r.At != size) { erro = "arquivo .rtrk cortado ou estragado"; return false; }
        if (m < 16 || out.Offsets.size() != m || out.Speeds.size() != m || out.Gates.empty() || out.Chunks.empty()) { erro = ".rtrk sem estrada"; return false; }
        out.Main.Build();
        for (Side& s : out.Extra) { if (s.Road.Samples.size() < 2) { erro = ".rtrk com estrada extra vazia"; return false; } s.Road.Build(); }
        return true;
    }

private:
    static constexpr int ChunkSamples = 48;
    std::vector<float> Offsets, Speeds, Gates;
    std::vector<Surface> Chunks, Grid;
    Surface Ground = Surface::Grass, Patch = Surface::Mud;
    float PatchFrom = 2.f, PatchTo = 3.f, Berm = 0.f;
    float CityX = 0.f, CityZ = 0.f, CitySize = 0.f;
    bool HasSea = false, HasLake = false, LakeIsWater = false;
    float CoastLine = 0.f, Offset = 0.f, SeaLevel = 0.f, LakeLevel = 0.f;
    std::vector<Pool> Pools; // o primeiro e o lago do mapa
    float GridX = 0.f, GridZ = 0.f, GridCell = 1.f;
    uint32_t GridColumns = 0, GridRows = 0;

    Surface GroundAt(float x, float z) const
    {
        if (Grid.empty()) return Ground;
        const int i = ClampInt(static_cast<int>(std::floor((x - GridX) / GridCell)), 0, static_cast<int>(GridColumns) - 1);
        const int j = ClampInt(static_cast<int>(std::floor((z - GridZ) / GridCell)), 0, static_cast<int>(GridRows) - 1);
        return Grid[static_cast<size_t>(j) * GridColumns + i];
    }

    float Interpolate(const std::vector<float>& list, float distance) const
    {
        const int n = static_cast<int>(list.size());
        const float d = Repeat(distance + Main.Start, Main.LengthM) / (Main.LengthM / n);
        const int i = static_cast<int>(d) % n;
        const float t = d - std::floor(d);
        return list[i] + (list[(i + 1) % n] - list[i]) * t;
    }

    struct Reader
    {
        const uint8_t* Data;
        size_t Size, At;
        bool Ok;
        void Raw(void* to, size_t n)
        {
            if (!Ok || n > Size - At) { Ok = false; std::memset(to, 0, n); return; }
            std::memcpy(to, Data + At, n);
            At += n;
        }
        uint32_t U32() { uint32_t v; Raw(&v, 4); return v; }
        float F32() { float v; Raw(&v, 4); return v; }
        Surface Floor()
        {
            uint8_t v; Raw(&v, 1);
            if (v >= static_cast<uint8_t>(Surface::Count)) { Ok = false; v = 0; }
            return static_cast<Surface>(v);
        }
        /// Quantidade de itens que com certeza cabem no que falta do arquivo.
        uint32_t Count(size_t each) { const uint32_t n = U32(); if (!Ok || n > (Size - At) / each) { Ok = false; return 0; } return n; }
        std::string Text() { const uint32_t n = Count(1); std::string s(n, ' '); if (n) Raw(&s[0], n); return s; }
        void Floats(std::vector<float>& to) { const uint32_t n = Count(4); to.resize(n); if (n) Raw(to.data(), size_t(n) * 4); }
        void ReadPath(Path& p)
        {
            p.Closed = U32() != 0; p.LengthM = F32(); p.Step = F32(); p.Start = F32(); p.Wide = F32();
            const uint32_t n = Count(24);
            p.Samples.resize(n);
            for (Sample& s : p.Samples)
            {
                s.Position.x = F32(); s.Position.y = F32(); s.Position.z = F32();
                s.Forward.x = F32(); s.Forward.z = F32(); s.Curvature = F32();
                s.Right = {s.Forward.z, 0.f, -s.Forward.x};
            }
            if (Ok && (!(p.Step > 0.f) || !(p.LengthM > 0.f))) Ok = false;
        }
    };
};
}
