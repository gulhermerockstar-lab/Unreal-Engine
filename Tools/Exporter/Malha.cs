using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;
using RallyCar;
using UnityEngine;

/// <summary>Grava .rmsh: eixos da Unreal, centimetros, triangulos invertidos e uma secao por material.</summary>
public class Malha
{
    readonly MemoryStream vertices = new MemoryStream();
    readonly BinaryWriter v;
    readonly SortedDictionary<string, List<uint>> secoes = new SortedDictionary<string, List<uint>>(StringComparer.Ordinal);
    uint count;
    Vector3 low = new Vector3(1e9f, 1e9f, 1e9f), high = new Vector3(-1e9f, -1e9f, -1e9f);

    public Malha() { v = new BinaryWriter(vertices); }
    public bool Vazia { get { return secoes.Count == 0; } }
    public Vector3 Centro { get { return (low + high) * 0.5f; } }
    public float Raio { get { return (high - low).magnitude * 0.5f; } }
    public uint Vertices { get { return count; } }

    static byte B(float f) { return (byte)Mathf.Clamp((int)(f * 255f + 0.5f), 0, 255); }

    /// <param name="material">Material de cada triangulo, pelo primeiro vertice dele.</param>
    /// <param name="foto">UV de textura: a Unreal conta o V de cima para baixo.</param>
    public Malha Juntar(MeshBuilder m, Func<int, string> material, bool foto = false)
    {
        bool ids = m.Ids.Count == m.Vertices.Count;
        uint first = count;
        for (int i = 0; i < m.Vertices.Count; i++)
        {
            Vector3 p = m.Vertices[i], n = m.Normals[i].normalized;
            if (n.sqrMagnitude < 0.5f) n = Vector3.up;
            low = Vector3.Min(low, p); high = Vector3.Max(high, p);
            v.Write(p.z * 100f); v.Write(p.x * 100f); v.Write(p.y * 100f);
            v.Write(n.z); v.Write(n.x); v.Write(n.y);
            v.Write(m.Uvs[i].x); v.Write(foto ? 1f - m.Uvs[i].y : m.Uvs[i].y);
            v.Write(ids ? m.Ids[i].x : 0f); v.Write(0f);
            Color c = m.Colors[i];
            v.Write(B(c.r)); v.Write(B(c.g)); v.Write(B(c.b)); v.Write(B(c.a));
        }
        count += (uint)m.Vertices.Count;
        for (int t = 0; t + 2 < m.Triangles.Count; t += 3)
        {
            int a = m.Triangles[t], b = m.Triangles[t + 1], c = m.Triangles[t + 2];
            if (a == b || b == c || a == c) continue;
            string name = material(a);
            List<uint> list;
            if (!secoes.TryGetValue(name, out list)) secoes[name] = list = new List<uint>();
            list.Add(first + (uint)a); list.Add(first + (uint)c); list.Add(first + (uint)b);
        }
        return this;
    }

    public Malha Juntar(MeshBuilder m, string material, bool foto = false) { return Juntar(m, i => material, foto); }

    public void Gravar(string relative)
    {
        if (Vazia) throw new Exception("malha vazia: " + relative);
        MemoryStream all = new MemoryStream();
        BinaryWriter w = new BinaryWriter(all);
        w.Write(Encoding.ASCII.GetBytes("RMSH"));
        w.Write(1u); w.Write(count); w.Write((uint)secoes.Sum(s => s.Value.Count)); w.Write((uint)secoes.Count);
        w.Write(vertices.ToArray());
        foreach (List<uint> s in secoes.Values) foreach (uint i in s) w.Write(i);
        uint at = 0;
        foreach (KeyValuePair<string, List<uint>> s in secoes)
        {
            byte[] name = new byte[32];
            if (s.Key.Length > 31) throw new Exception("nome de material comprido: " + s.Key);
            Encoding.ASCII.GetBytes(s.Key).CopyTo(name, 0);
            w.Write(at); w.Write((uint)s.Value.Count); w.Write(name);
            at += (uint)s.Value.Count;
        }
        Programa.Gravar(Path.Combine(Programa.Arte, "Meshes", relative + ".rmsh"), all.ToArray());
    }
}
