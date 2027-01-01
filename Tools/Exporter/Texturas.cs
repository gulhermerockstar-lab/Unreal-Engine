using System;
using System.Collections.Generic;
using System.IO;
using System.IO.Compression;
using System.Linq;
using RallyCar;
using UnityEngine;

/// <summary>Fotos copiadas como estao e texturas que o original gera por codigo, em PNG.</summary>
public static class Texturas
{
    public static void Exportar()
    {
        string from = Path.Combine(Programa.Jogo, "Assets/RallyCar/Fotos"), to = Path.Combine(Programa.Arte, "Textures");
        foreach (string f in Directory.GetFiles(from).Where(f => f.EndsWith(".jpg") || f.EndsWith(".png"))) Programa.Copiar(f, Path.Combine(to, Path.GetFileName(f)));
        foreach (string f in Directory.GetFiles(Path.Combine(Programa.Jogo, "Assets/StreamingAssets/Ceus"), "*.jpg")) Programa.Copiar(f, Path.Combine(to, "Ceu_" + Path.GetFileName(f)));
        int w, h, lw, lh;
        Color[] branch = Ler(Path.Combine(from, "Galho.png"), out w, out h), leaves = Ler(Path.Combine(from, "Folhas.png"), out lw, out lh);
        Png(Path.Combine(to, "ArvoresAoLonge.png"), TreeCards.Width, TreeCards.Height, TreeCards.Atlas(branch, w, leaves, lw));
        Png(Path.Combine(to, "Neve.png"), 512, 512, TextureFactory.Snow(512));
        Png(Path.Combine(to, "Gelo.png"), 512, 512, TextureFactory.Ice(512));
        Png(Path.Combine(to, "Banda.png"), 128, 256, TextureFactory.Tread(128, 256));
        Png(Path.Combine(to, "Nuvem.png"), 128, 128, TextureFactory.Puff(128));
        Png(Path.Combine(to, "Floco.png"), 32, 32, TextureFactory.Flake(32));
    }

    static int Int(byte[] b, int at) { return b[at] << 24 | b[at + 1] << 16 | b[at + 2] << 8 | b[at + 3]; }

    /// <summary>PNG de 8 bits RGBA sem entrelacamento (o formato das fotos do jogo), com a primeira linha embaixo, como na Unity.</summary>
    public static Color[] Ler(string path, out int w, out int h)
    {
        byte[] b = File.ReadAllBytes(path);
        w = Int(b, 16); h = Int(b, 20);
        if (b[24] != 8 || b[25] != 6 || b[28] != 0) throw new Exception("PNG em formato inesperado: " + path);
        MemoryStream packed = new MemoryStream();
        for (int at = 8; at < b.Length;)
        {
            int n = Int(b, at);
            if (b[at + 4] == 'I' && b[at + 5] == 'D' && b[at + 6] == 'A' && b[at + 7] == 'T') packed.Write(b, at + 8, n);
            at += n + 12;
        }
        packed.Position = 0;
        MemoryStream open = new MemoryStream();
        using (ZLibStream z = new ZLibStream(packed, CompressionMode.Decompress)) z.CopyTo(open);
        byte[] raw = open.ToArray(), now = new byte[w * 4], last = new byte[w * 4];
        Color[] o = new Color[w * h];
        for (int y = 0; y < h; y++)
        {
            int at = y * (w * 4 + 1), filter = raw[at++];
            for (int x = 0; x < w * 4; x++)
            {
                int a = x >= 4 ? now[x - 4] : 0, up = last[x], c = x >= 4 ? last[x - 4] : 0, add;
                if (filter == 0) add = 0; else if (filter == 1) add = a; else if (filter == 2) add = up; else if (filter == 3) add = (a + up) / 2;
                else { int p = a + up - c, pa = Math.Abs(p - a), pb = Math.Abs(p - up), pc = Math.Abs(p - c); add = pa <= pb && pa <= pc ? a : pb <= pc ? up : c; }
                now[x] = (byte)(raw[at + x] + add);
            }
            for (int x = 0; x < w; x++) o[(h - 1 - y) * w + x] = new Color(now[x * 4] / 255f, now[x * 4 + 1] / 255f, now[x * 4 + 2] / 255f, now[x * 4 + 3] / 255f);
            byte[] t = last; last = now; now = t;
        }
        return o;
    }

    static readonly uint[] table = Enumerable.Range(0, 256).Select(n => { uint c = (uint)n; for (int k = 0; k < 8; k++) c = (c & 1) != 0 ? 0xEDB88320u ^ (c >> 1) : c >> 1; return c; }).ToArray();

    static void Chunk(Stream s, string kind, byte[] data)
    {
        byte[] body = System.Text.Encoding.ASCII.GetBytes(kind).Concat(data).ToArray();
        uint crc = 0xFFFFFFFFu;
        foreach (byte x in body) crc = table[(crc ^ x) & 255] ^ (crc >> 8);
        Big(s, (uint)data.Length); s.Write(body, 0, body.Length); Big(s, ~crc);
    }
    static void Big(Stream s, uint v) { s.WriteByte((byte)(v >> 24)); s.WriteByte((byte)(v >> 16)); s.WriteByte((byte)(v >> 8)); s.WriteByte((byte)v); }

    static void Png(string path, int w, int h, Color[] pixels)
    {
        byte[] raw = new byte[h * (w * 4 + 1)];
        for (int y = 0; y < h; y++)
            for (int x = 0; x < w; x++)
            {
                Color32 c = pixels[(h - 1 - y) * w + x];
                int at = y * (w * 4 + 1) + 1 + x * 4;
                raw[at] = c.r; raw[at + 1] = c.g; raw[at + 2] = c.b; raw[at + 3] = c.a;
            }
        MemoryStream packed = new MemoryStream(), o = new MemoryStream(), head = new MemoryStream();
        using (ZLibStream z = new ZLibStream(packed, CompressionLevel.Optimal, true)) z.Write(raw, 0, raw.Length);
        o.Write(new byte[] { 137, 80, 78, 71, 13, 10, 26, 10 }, 0, 8);
        Big(head, (uint)w); Big(head, (uint)h); head.Write(new byte[] { 8, 6, 0, 0, 0 }, 0, 5);
        Chunk(o, "IHDR", head.ToArray()); Chunk(o, "IDAT", packed.ToArray()); Chunk(o, "IEND", new byte[0]);
        Programa.Gravar(path, o.ToArray());
    }
}
