#pragma once
// Arquivo de progresso: pares chave/valor com tipo, como o PlayerPrefs do original, e uma soma que denuncia arquivo cortado ou estragado.
#include <cstdint>
#include <cstdio>
#include <map>
#include <string>
#include "Rally/CarLook.h"

namespace rally
{
class Prefs
{
public:
    struct Value { char Kind = 's'; int I = 0; float F = 0.f; std::string S; };

    // Valor de outro tipo conta como ausente.
    int Int(const std::string& k, int d = 0) const { const Value* v = Find(k, 'i'); return v ? v->I : d; }
    float Float(const std::string& k, float d = 0.f) const { const Value* v = Find(k, 'f'); return v ? v->F : d; }
    std::string Text(const std::string& k, const std::string& d = "") const { const Value* v = Find(k, 's'); return v ? v->S : d; }
    void SetInt(const std::string& k, int v) { Value& x = All[k]; x = Value(); x.Kind = 'i'; x.I = v; }
    void SetFloat(const std::string& k, float v) { Value& x = All[k]; x = Value(); x.Kind = 'f'; x.F = v; }
    void SetText(const std::string& k, const std::string& v) { Value& x = All[k]; x = Value(); x.S = v; }
    bool Has(const std::string& k) const { return All.count(k) != 0; }
    void Erase(const std::string& k) { All.erase(k); }
    void Clear() { All.clear(); }
    size_t Size() const { return All.size(); }

    /// "RALLY1 <crc32 em hexadecimal> <tamanho>\n" e uma linha por valor.
    std::string Encode() const
    {
        std::string body;
        for (const auto& p : All)
        {
            body += p.second.Kind;
            body += Escape(p.first) + "=";
            if (p.second.Kind == 'i') body += std::to_string(p.second.I);
            else if (p.second.Kind == 'f') { char b[40]; std::snprintf(b, sizeof b, "%.9g", static_cast<double>(p.second.F)); body += b; }
            else body += Escape(p.second.S);
            body += '\n';
        }
        char head[48];
        std::snprintf(head, sizeof head, "RALLY1 %08x %zu\n", static_cast<unsigned>(Crc(body)), body.size());
        return head + body;
    }

    /// So troca o conteudo se o arquivo inteiro estiver certo.
    bool Decode(const std::string& file)
    {
        unsigned sum = 0;
        size_t size = 0;
        const size_t line = file.find('\n');
        if (line == std::string::npos || line > 40 || std::sscanf(file.substr(0, line).c_str(), "RALLY1 %8x %zu", &sum, &size) != 2) return false;
        const std::string body = file.substr(line + 1);
        if (body.size() != size || Crc(body) != sum) return false;
        std::map<std::string, Value> read;
        for (const std::string& l : text::Split(body, '\n'))
        {
            if (l.empty()) continue;
            const size_t cut = l.find('=');
            if (cut == std::string::npos || cut < 2) return false;
            Value v;
            v.Kind = l[0];
            const std::string raw = l.substr(cut + 1);
            if (v.Kind == 'i') { if (!text::Int(raw, v.I)) return false; }
            else if (v.Kind == 'f') { if (!text::Float(raw, v.F)) return false; }
            else if (v.Kind == 's') v.S = Unescape(raw);
            else return false;
            read[Unescape(l.substr(1, cut - 1))] = v;
        }
        All.swap(read);
        return true;
    }

    static uint32_t Crc(const std::string& s)
    {
        uint32_t c = 0xFFFFFFFFu;
        for (char ch : s)
        {
            c ^= static_cast<unsigned char>(ch);
            for (int k = 0; k < 8; ++k) c = (c >> 1) ^ (0xEDB88320u & (0u - (c & 1u)));
        }
        return ~c;
    }

private:
    std::map<std::string, Value> All;

    const Value* Find(const std::string& k, char kind) const
    {
        const auto at = All.find(k);
        return at != All.end() && at->second.Kind == kind ? &at->second : nullptr;
    }
    static std::string Escape(const std::string& s)
    {
        std::string o;
        for (char c : s) { if (c == '\\') o += "\\\\"; else if (c == '\n') o += "\\n"; else if (c == '=') o += "\\e"; else if (c == '\r') o += "\\r"; else o += c; }
        return o;
    }
    static std::string Unescape(const std::string& s)
    {
        std::string o;
        for (size_t i = 0; i < s.size(); ++i)
        {
            if (s[i] != '\\' || i + 1 == s.size()) { o += s[i]; continue; }
            const char c = s[++i];
            o += c == 'n' ? '\n' : c == 'e' ? '=' : c == 'r' ? '\r' : c;
        }
        return o;
    }
};
}
