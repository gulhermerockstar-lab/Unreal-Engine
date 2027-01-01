using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;
using RallyCar;
using UnityEngine;

/// <summary>Grava .rtrk na ordem em que Source/RallyCore/Rally/Track.h le, e os gabaritos que o teste em C++ confere.</summary>
public static class Trilha
{
    const float NoWater = -1.0e9f, Region = 24f;

    static void Path_(BinaryWriter w, RoadPath p)
    {
        w.Write(p.Closed ? 1u : 0u); w.Write(p.Length); w.Write(p.Step); w.Write(p.Start); w.Write(p.Wide);
        w.Write((uint)p.Samples.Length);
        foreach (RoadPath.Sample s in p.Samples) { w.Write(s.Position.x); w.Write(s.Position.y); w.Write(s.Position.z); w.Write(s.Forward.x); w.Write(s.Forward.z); w.Write(s.Curvature); }
    }
    static void List(BinaryWriter w, float[] v) { w.Write((uint)v.Length); foreach (float f in v) w.Write(f); }

    public static void Gravar(TrackLayout t, WorldTiles tiles, string path)
    {
        MapInfo map = t.Map;
        MemoryStream s = new MemoryStream();
        BinaryWriter w = new BinaryWriter(s);
        w.Write(Encoding.ASCII.GetBytes("RTRK")); w.Write(1u);
        byte[] key = Encoding.UTF8.GetBytes(map.Key);
        w.Write((uint)key.Length); w.Write(key);
        Path_(w, t);
        TrackLayout.Rain = 0f;
        RacingLine line = new RacingLine(t);
        List(w, line.Offsets); List(w, line.Speeds); List(w, t.Checkpoints);
        int chunks = WorldTiles.ChunksOf(t);
        w.Write((uint)chunks);
        for (int i = 0; i < chunks; i++) w.Write((byte)t.ChunkSurface(i));
        w.Write((byte)map.Ground); w.Write((byte)map.Patch); w.Write(map.PatchFrom); w.Write(map.PatchTo); w.Write(map.Berm);
        w.Write(map.CityMin.x); w.Write(map.CityMin.y); w.Write(t.HasCity ? t.CitySize : 0f);
        w.Write(map.Sea ? 1u : 0u); w.Write(map.CoastLine); w.Write(map.Offset); w.Write(map.Sea ? t.SeaLevel : NoWater);
        w.Write(map.Lake ? 1u : 0u); w.Write(map.Water ? 1u : 0u); w.Write(map.Lake ? t.LakeLevel : NoWater);
        Vector4[] pools = map.Lake ? new[] { new Vector4(map.LakeCenter.x, map.LakeCenter.y, map.LakeRadius.x, map.LakeRadius.y) }.Concat(map.Ponds).ToArray() : new Vector4[0];
        w.Write((uint)pools.Length);
        foreach (Vector4 p in pools) { w.Write(p.x); w.Write(p.y); w.Write(p.z); w.Write(p.w); }
        w.Write((uint)t.Extra.Length);
        foreach (SideRoad r in t.Extra) { w.Write((byte)r.Surface); Path_(w, r); }
        float x0 = map.Center.x - map.HalfX, z0 = map.Center.y - map.HalfZ;
        uint columns = 0, rows = 0;
        if (t.Biomes != null) { columns = (uint)Mathf.CeilToInt(map.HalfX * 2f / Region); rows = (uint)Mathf.CeilToInt(map.HalfZ * 2f / Region); }
        w.Write(x0); w.Write(z0); w.Write(Region); w.Write(columns); w.Write(rows); w.Write(columns * rows);
        for (uint j = 0; j < rows; j++) for (uint i = 0; i < columns; i++) w.Write((byte)t.Biomes.Sheets[t.Biomes.At(x0 + (i + 0.5f) * Region, z0 + (j + 0.5f) * Region)].Ground);
        Programa.Gravar(path, s.ToArray());
    }

    /// <summary>Respostas do codigo original em pontos espalhados, para o C++ provar que da as mesmas.</summary>
    public static void Gabarito(TrackLayout t, string path)
    {
        MapInfo m = t.Map;
        System.Random dice = new System.Random(7);
        List<float> at = new List<float>(), project = new List<float>(), line = new List<float>();
        RacingLine ideal = new RacingLine(t);
        for (int i = 0; i < 400; i++)
        {
            float d = (float)(dice.NextDouble() * 2.5 - 0.5) * t.Length;
            RoadPath.Sample s = t.At(d);
            at.AddRange(new[] { d, s.Position.x, s.Position.y, s.Position.z, s.Forward.x, s.Forward.z, s.Curvature });
        }
        for (int i = 0; i < 4000; i++)
        {
            // Metade perto da pista, onde o carro anda; metade em qualquer lugar do mapa.
            float x, z, d, l, h;
            if (i % 2 == 0)
            {
                RoadPath path_ = t.Extra.Length > 0 && i % 6 == 0 ? t.Extra[i / 6 % t.Extra.Length] : (RoadPath)t;
                RoadPath.Sample s = path_.At((float)dice.NextDouble() * path_.Length - path_.Start);
                Vector3 p = s.Position + s.Right * (float)(dice.NextDouble() * 30.0 - 15.0);
                x = p.x; z = p.z;
            }
            else { x = m.Center.x + (float)(dice.NextDouble() * 2.0 - 1.0) * m.HalfX; z = m.Center.y + (float)(dice.NextDouble() * 2.0 - 1.0) * m.HalfZ; }
            t.Project(x, z, out d, out l, out h);
            float water = t.WaterLevel(x, z);
            project.AddRange(new[] { x, z, d, l, h, (int)t.SurfaceAt(d, l, x, z), water == float.MinValue ? NoWater : water });
        }
        for (int i = 0; i < ideal.Offsets.Length; i += 37) line.AddRange(new[] { i * t.Step - t.Start, ideal.Offsets[i], ideal.Speeds[i] });
        new Texto().S("key", m.Key).F("length", t.Length).L("at", at).L("project", project).L("line", line).Gravar(path);
    }
}
