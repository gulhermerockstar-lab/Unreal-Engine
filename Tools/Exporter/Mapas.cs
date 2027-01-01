using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;
using RallyCar;
using UnityEngine;

/// <summary>Malhas, cenario (worlds/*.json), estrada (tracks/*.rtrk) e gabaritos de um mapa. Segue World.Load do original.</summary>
public static class Mapas
{
    static MapInfo map;
    static TrackLayout track;
    static WorldTiles tiles;
    static readonly List<Texto> pieces = new List<Texto>();

    public static void Exportar(string key)
    {
        map = MapInfo.All.FirstOrDefault(m => m.Key == key);
        if (map == null) throw new Exception("mapa desconhecido: " + key);
        string old = Path.Combine(Programa.Arte, "Meshes/Maps", key);
        if (Directory.Exists(old)) Directory.Delete(old, true);
        track = new TrackLayout(map);
        tiles = new WorldTiles(track, false);
        // Para antes da sombra do sol assada: na Unreal a luz e dinamica.
        IEnumerator<bool> plan = tiles.Prepare();
        while (tiles.Done < 0.75f && plan.MoveNext()) { }

        Trilha.Gravar(track, tiles, Path.Combine(Programa.Dados, "tracks", key + ".rtrk"));
        Trilha.Gabarito(track, Path.Combine(Programa.Arte, "Gabaritos", key + ".json"));

        List<Breakable> weak = new List<Breakable>();
        List<int> owner = new List<int>();
        List<Props.Solid> solids = new List<Props.Solid>();

        Peca("Mountains", "mountains", tiles.Mountains(), "Montanha", 0f);
        if (map.Lake) for (int i = 0; i <= map.Ponds.Length; i++) Peca("Water_" + i, "water", tiles.Lake(i), "Agua", 0f);
        if (map.Sea) Peca("Water_Sea", "water", tiles.Sea(), "Agua", 0f);
        MeshBuilder streets = tiles.Streets();
        if (streets != null) Peca("Streets", "street", streets, "Estrada", 0f, null, Surface.Asphalt);
        for (int p = -1; p < track.Extra.Length; p++)
        {
            RoadPath path = p < 0 ? (RoadPath)track : track.Extra[p];
            for (int c = 0; c < WorldTiles.ChunksOf(path); c++)
                Peca("R_" + (p + 1) + "_" + c, "road", tiles.Road(path, c, false), "Estrada", 0f, tiles.Road(path, c, true), p < 0 ? track.ChunkSurface(c) : track.Extra[p].Surface);
        }
        for (int i = 0; !map.Explore && i < track.Checkpoints.Length; i++) Peca("Gate_" + i, "gate", Signs.GateMesh(track, i), "Objeto", 620f);
        for (float d = 0f; d < track.Length; d += 100f)
        {
            float to = Mathf.Min(d + 100f, track.Length);
            MeshBuilder signs = Signs.Roadside(track, d, to, weak);
            Dono(weak, owner);
            if (signs.Vertices.Count > 0) Peca("S_" + (int)(d / 100f), "signs", signs, "Objeto", 300f);
            MeshBuilder rails = new MeshBuilder();
            Props.Roadside(tiles, d, to, rails, solids, weak);
            Dono(weak, owner);
            if (rails.Vertices.Count > 0) Peca("F_" + (int)(d / 100f), "rails", rails, "Objeto", 330f);
        }
        foreach (WorldTiles.Tile t in tiles.Tiles)
        {
            string name = "T_" + t.X + "_" + t.Z + "_";
            Peca(name + "Ground", "ground", tiles.Terrain(t, 1), "Chao", 0f, tiles.Terrain(t, 2));
            MeshBuilder city = tiles.City(t), rocks = tiles.Rocks(t);
            if (city != null) Peca(name + "City", "city", city, "Predio", 0f);
            if (rocks != null) Peca(name + "Rocks", "rocks", rocks, "Rocha", 420f);
            MeshBuilder small = Props.Build(tiles, t, weak, 2);
            Dono(weak, owner);
            if (small != null) Peca(name + "Street", "props", small, "Objeto", 260f);
            MeshBuilder props = Props.Build(tiles, t, weak, 1);
            Dono(weak, owner);
            if (props != null) Peca(name + "Props", "props", props, "Objeto", map.Explore ? 1100f : map.Neon ? 900f : map.Sea ? 620f : 430f);
            foreach (Props.Item item in t.Items) if (Breakable.For(item) == null) Props.Solids(item, solids);
        }

        new Texto().S("key", key).O("pieces", pieces).O("plants", Plantas()).L("solids", solids.SelectMany(Caixa))
            .O("breakables", weak.Select((b, i) => Quebravel(b, owner[i])))
            .L("lamps", Props.Lamps(tiles).SelectMany(l => new[] { l.Position.x, l.Position.y, l.Position.z, l.Color.r, l.Color.g, l.Color.b, l.Radius, l.Power }))
            .Gravar(Path.Combine(Programa.Dados, "worlds", key + ".json"));
        Console.WriteLine("  " + key + ": " + pieces.Count + " malhas, " + tiles.Tiles.Sum(t => t.Trees.Count) + " plantas, " + weak.Count + " quebraveis, " + solids.Count + " solidos");
    }

    static void Peca(string name, string kind, MeshBuilder near, string material, float range, MeshBuilder far = null, Surface floor = Surface.Asphalt)
    {
        string file = "Maps/" + map.Key + "/" + name;
        Malha m = new Malha().Juntar(near, material);
        m.Gravar(file);
        if (far != null) new Malha().Juntar(far, material).Gravar(file + "_Lod");
        Texto t = new Texto().S("mesh", "Maps/" + map.Key + "/SM_" + name).S("kind", kind).V("center", Curto(m.Centro)).F("radius", Texto.Curto(m.Raio)).F("range", range);
        if (kind == "road" || kind == "street") t.I("floor", (int)floor);
        pieces.Add(t);
    }

    /// <summary>Os quebraveis novos pertencem a malha que vai ser gravada agora.</summary>
    static void Dono(List<Breakable> weak, List<int> owner) { while (owner.Count < weak.Count) owner.Add(pieces.Count); }

    static Vector3 Curto(Vector3 v) { return new Vector3(Texto.Curto(v.x), Texto.Curto(v.y), Texto.Curto(v.z)); }
    static IEnumerable<float> Caixa(Props.Solid s) { return new[] { s.Center.x, s.Center.y, s.Center.z, s.Size.x, s.Size.y, s.Size.z, s.Yaw * Mathf.Rad2Deg }.Select(Texto.Curto); }

    static readonly HashSet<string> modelos = new HashSet<string>();

    static Texto Quebravel(Breakable b, int piece)
    {
        if (b.Id < 1) throw new Exception("quebravel sem numero");
        string name;
        if (b.From == Breakable.Source.Item) name = b.Item.Kind + "_" + Props.Looks(b.Item.Kind, b.Item.Variant) + (map.Neon ? "_Neon" : "");
        else name = map.Key + "_" + b.From + (b.From == Breakable.Source.Chevron || b.From == Breakable.Source.Rail && map.Rail == Rail.Concrete ? b.Side > 0 ? "_D" : "_E" : "");
        // Cercas e placas iguais dividem a forma da primeira: so aparecem soltas, voando.
        if (modelos.Add(name)) new Malha().Juntar(b.Shape(tiles), "Objeto").Gravar("Props/" + name);
        return new Texto().I("id", b.Id).I("piece", piece).I("how", (int)b.How).F("strength", b.Strength).F("mass", b.Mass).I("pieces", b.Pieces).B("thin", b.Thin)
            .V("at", Curto(b.Position)).F("yaw", Texto.Curto(b.Yaw * Mathf.Rad2Deg)).F("size", Texto.Curto(b.Size)).S("model", "Props/SM_" + name).L("boxes", b.Boxes.SelectMany(Caixa));
    }

    static IEnumerable<Texto> Plantas()
    {
        int kinds = Vegetation.Variants + Vegetation.Shrubs + Vegetation.Tufts;
        WorldTiles.Tree[] all = tiles.Tiles.SelectMany(t => t.Trees).ToArray();
        for (int f = 0; f < tiles.Flora.Length; f++)
            for (int k = 0; k < kinds; k++)
            {
                WorldTiles.Tree[] mine = all.Where(t => t.Flora == f && t.Variant == k).ToArray();
                if (mine.Length == 0) continue;
                MapInfo sheet = tiles.Flora[f];
                bool tree = k < Vegetation.Variants;
                string name = map.Key + "_" + (tiles.Flora.Length > 1 ? f + "_" : "") + k;
                string material = tree ? TreeCards.Broad(sheet.Trees) ? "Planta_Folhas" : "Planta_Galho" : k < Vegetation.Variants + Vegetation.Shrubs ? "Planta_Folhas" : "Planta_Capim";
                new Malha().Juntar(Vegetation.Model(sheet, k, 2), material, true).Gravar("Plants/" + name);
                new Malha().Juntar(Vegetation.Model(sheet, k, 0), material, true).Gravar("Plants/" + name + "_Lod");
                if (tree)
                {
                    MeshBuilder card = new MeshBuilder();
                    Vegetation.Card(card, sheet.Trees, k, Vector3.zero, 0f, Vector3.one);
                    new Malha().Juntar(card, "Planta_Cartao", true).Gravar("Plants/" + name + "_Lod2");
                }
                yield return new Texto().S("mesh", "Plants/SM_" + name).B("tree", tree)
                    .L("items", mine.SelectMany(t => new[] { t.Position.x, t.Position.y, t.Position.z, t.Scale.x, t.Scale.y, t.Scale.z, t.Yaw * Mathf.Rad2Deg }).Select(Texto.Curto));
            }
    }
}
