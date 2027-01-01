#pragma once
// Leitor de .rmsh, a malha intermediaria entre o exportador e a Unreal. Formato em docs/ARQUITETURA.md.
#include <cmath>
#include <cstdint>
#include <cstring>
#include <string>
#include <vector>

namespace rally
{
struct RmshVertex
{
    float Position[3]; // cm, eixos da Unreal
    float Normal[3];
    float Uv0[2], Uv1[2];
    uint8_t Color[4];  // RGBA
};
static_assert(sizeof(RmshVertex) == 44, "o vertice do .rmsh tem 44 bytes");

struct RmshSection { uint32_t First = 0, Count = 0; std::string Material; };

struct RmshFile
{
    std::vector<RmshVertex> Vertices;
    std::vector<uint32_t> Indices;
    std::vector<RmshSection> Sections;

    static bool Read(const uint8_t* data, size_t size, RmshFile& out, std::string& erro)
    {
        out = RmshFile();
        uint32_t head[4];
        if (size < 20 || std::memcmp(data, "RMSH", 4) != 0) { erro = "nao e um .rmsh"; return false; }
        std::memcpy(head, data + 4, sizeof head);
        if (head[0] != 1) { erro = "versao de .rmsh desconhecida"; return false; }
        const uint64_t want = 20ull + uint64_t(head[1]) * sizeof(RmshVertex) + uint64_t(head[2]) * 4 + uint64_t(head[3]) * 40;
        if (want != size || head[1] == 0 || head[2] == 0 || head[2] % 3 != 0 || head[3] == 0) { erro = ".rmsh cortado ou estragado"; return false; }
        out.Vertices.resize(head[1]);
        out.Indices.resize(head[2]);
        const uint8_t* p = data + 20;
        std::memcpy(out.Vertices.data(), p, size_t(head[1]) * sizeof(RmshVertex)); p += size_t(head[1]) * sizeof(RmshVertex);
        std::memcpy(out.Indices.data(), p, size_t(head[2]) * 4); p += size_t(head[2]) * 4;
        for (const RmshVertex& v : out.Vertices)
            for (float f : {v.Position[0], v.Position[1], v.Position[2], v.Normal[0], v.Normal[1], v.Normal[2], v.Uv0[0], v.Uv0[1], v.Uv1[0], v.Uv1[1]})
                if (!std::isfinite(f)) { erro = ".rmsh com numero invalido"; return false; }
        for (uint32_t i : out.Indices) if (i >= head[1]) { erro = ".rmsh com indice fora da lista"; return false; }
        uint64_t covered = 0;
        for (uint32_t k = 0; k < head[3]; k++, p += 40)
        {
            RmshSection s;
            std::memcpy(&s.First, p, 4); std::memcpy(&s.Count, p + 4, 4);
            const char* name = reinterpret_cast<const char*>(p + 8);
            s.Material.assign(name, strnlen(name, 32));
            if (s.First != covered || s.Count == 0 || s.Count % 3 != 0) { erro = ".rmsh com secao errada"; return false; }
            covered += s.Count;
            out.Sections.push_back(s);
        }
        if (covered != head[2]) { erro = ".rmsh com triangulos sem secao"; return false; }
        return true;
    }
};
}
