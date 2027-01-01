using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;
using System.Text;
using UnityEngine;

/// <summary>JSON na mao: poucas formas e sem dependencias.</summary>
public class Texto
{
    readonly StringBuilder b = new StringBuilder("{");
    bool first = true;

    static string N(float f)
    {
        if (float.IsNaN(f) || float.IsInfinity(f)) throw new Exception("numero invalido no JSON");
        return f.ToString("R", CultureInfo.InvariantCulture);
    }
    /// <summary>Com menos casas, para as listas grandes.</summary>
    public static float Curto(float f) { return (float)Math.Round(f, 3); }

    static string Q(string s)
    {
        StringBuilder o = new StringBuilder("\"");
        foreach (char c in s ?? "") { if (c == '"' || c == '\\') o.Append('\\').Append(c); else if (c < 32) o.Append("\\u").Append(((int)c).ToString("x4")); else o.Append(c); }
        return o.Append('"').ToString();
    }

    Texto Raw(string key, string value)
    {
        if (!first) b.Append(',');
        first = false;
        b.Append(Q(key)).Append(':').Append(value);
        return this;
    }
    public Texto S(string key, string v) { return Raw(key, Q(v)); }
    public Texto F(string key, float v) { return Raw(key, N(v)); }
    public Texto I(string key, int v) { return Raw(key, v.ToString(CultureInfo.InvariantCulture)); }
    public Texto B(string key, bool v) { return Raw(key, v ? "true" : "false"); }
    public Texto L(string key, IEnumerable<float> v) { return Raw(key, "[" + string.Join(",", v.Select(N)) + "]"); }
    public Texto V(string key, Vector3 v) { return L(key, new[] { v.x, v.y, v.z }); }
    public Texto C(string key, Color c) { return L(key, new[] { c.r, c.g, c.b, c.a }); }
    public Texto O(string key, Texto v) { return Raw(key, v.ToString()); }
    public Texto O(string key, IEnumerable<Texto> v) { return Raw(key, "[" + string.Join(",\n", v.Select(t => t.ToString())) + "]"); }
    public override string ToString() { return b + "}"; }
    public void Gravar(string path) { Programa.Gravar(path, new UTF8Encoding(false).GetBytes(ToString() + "\n")); }
}
