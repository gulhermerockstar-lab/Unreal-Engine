using System.Collections.Generic;
using System.IO;
using System.Linq;
using RallyCar;
using UnityEngine;

/// <summary>cars.json e maps.json. Os nomes dos campos sao os de CarSpec.h e MapInfo.h.</summary>
public static class Fichas
{
    public static void Exportar()
    {
        new Texto().O("cars", CarSpec.All.Select(Carro)).Gravar(Path.Combine(Programa.Dados, "cars.json"));
        HashSet<string> done = new HashSet<string>((System.Environment.GetEnvironmentVariable("MAPAS") ?? "").Split(' '));
        new Texto().O("maps", MapInfo.All.Select(m => Mapa(m, done.Contains(m.Key)))).Gravar(Path.Combine(Programa.Dados, "maps.json"));
        Gabarito();
        string fonts = Path.Combine(Programa.Jogo, "Assets/RallyCar/Fontes");
        foreach (string f in Directory.GetFiles(fonts).Where(f => f.EndsWith(".ttf") || f.EndsWith("OFL.txt")))
            Programa.Copiar(f, Path.Combine(Programa.Dados, "Fontes", Path.GetFileName(f)));
        Programa.Copiar(Path.Combine(Programa.Jogo, "CREDITOS.md"), Path.Combine(Programa.Dados, "CREDITOS.md"));
    }

    /// <summary>O que o C++ calcula a partir da ficha e das formulas de som tem de dar o mesmo que aqui.</summary>
    static void Gabarito()
    {
        float[] steps = { 0f, 0.25f, 0.6f, 1f };
        List<float> mix = new List<float>();
        foreach (float a in steps) foreach (float b in steps) foreach (float c in steps)
            mix.AddRange(new[] { a, b, c, EngineMix.Open(a), EngineMix.Shut(a), EngineMix.Strength(a, b, c > 0.5f), EngineMix.Intake(a, b, c), EngineMix.Mechanical(a, b, c), SoundMix.Wind(a, b, c), SoundMix.Turbo(a),
                SoundMix.Asphalt(a, b, c), SoundMix.Loose(a, c), SoundMix.Squeal(a, b, c), SoundMix.Crash(a * 15f), SoundMix.Duck(a * 20f), SoundMix.Under(a, b), SoundMix.Outside(c) });
        new Texto().L("mix", mix).O("cars", CarSpec.All.Select(s =>
        {
            float[] rpms = Sons.Giros(s);
            return new Texto().S("Key", s.Key).I("Horsepower", s.Horsepower).F("TopSpeedKmh", s.TopSpeedKmh).V("BonnetEye", s.BonnetEye)
                .F("SpeedScore", s.SpeedScore).F("PowerScore", s.PowerScore).F("GripScore", s.GripScore).F("OffRoadScore", s.OffRoadScore)
                .L("weights", Enumerable.Range(0, 60).SelectMany(i => Enumerable.Range(0, rpms.Length).Select(k => EngineMix.Weight(rpms, k, 800f + i * 130f))));
        })).Gravar(Path.Combine(Programa.Arte, "Gabaritos", "fichas.json"));
    }

    static Texto Carro(CarSpec s)
    {
        Vector3 way;
        Vector3[] pipes = s.Pipes(out way);
        Kit k = Kit.Of(s);
        return new Texto().S("Key", s.Key).S("Brand", s.Brand).S("Name", s.Name).S("Kind", s.Kind).S("Summary", s.Summary).I("Price", s.Price)
            .F("Mass", s.Mass).F("Torque", s.Torque).F("Redline", s.Redline).F("FinalDrive", s.FinalDrive).L("Ratios", s.Ratios).F("Front", s.Front).F("Grip", s.Grip).F("Brakes", s.Brakes)
            .F("SteerSlow", s.SteerSlow).F("SteerFast", s.SteerFast).F("Spring", s.Spring).F("Damper", s.Damper).F("Travel", s.Travel).F("AntiRoll", s.AntiRoll).F("MassHeight", s.MassHeight)
            .F("OffRoad", s.OffRoad).B("Diesel", s.Diesel).B("RearEngine", s.RearEngine).F("Drag", s.Drag).F("Downforce", s.Downforce)
            .I("Cylinders", s.Cylinders).F("Depth", s.Depth).F("Rough", s.Rough).F("Turbo", s.Turbo).F("Loud", s.Loud).L("VoiceRpm", Sons.Giros(s)).F("IntakeRpm", Sons.Admissao(s).Rpm).F("MechanicalRpm", Sons.Mecanica(s).Rpm)
            .F("Flames", s.Flames).F("ShiftTime", s.ShiftTime).F("Spool", s.Spool).F("PipeSize", s.PipeSize).B("AntiLag", s.AntiLag).I("Armor", s.Armor).I("Spikes", s.Spikes).F("Tough", s.Tough)
            .F("WheelRadius", s.WheelRadius).F("TyreWidth", s.TyreWidth).F("HalfTrack", s.HalfTrack).F("FrontAxle", s.FrontAxle).F("RearAxle", s.RearAxle).F("Arch", s.Arch).F("Lift", s.Lift)
            .L("Keys", s.Keys.SelectMany(r => r)).L("Cabin", s.Cabin).B("Open", s.Open).B("Low", s.Low).B("Street", s.Street).B("Fixed", s.Fixed)
            .L("Look", s.Look.Select(v => (float)v)).I("Wing", s.Wing).L("Exhausts", pipes.SelectMany(p => new[] { p.x, p.y, p.z })).V("ExhaustWay", way)
            .V("Eye", CarMeshes.Eye(s)).V("SteeringPivot", CarMeshes.WheelPivot(s))
            .O("Way", new Texto().F("Balance", k.Balance).F("Inertia", k.Inertia).F("Bite", k.Bite).F("Slide", k.Slide).F("BrakeFront", k.BrakeFront).F("Nose", k.Nose).F("Engine", k.Engine).F("Turbo", k.Turbo)
                .F("Tyres", k.Tyres).F("Weight", k.Weight).S("Swap1", k.Swap1).S("Swap2", k.Swap2).I("Cyl1", k.Cyl1).I("Cyl2", k.Cyl2).F("Force1", k.Force1).F("Force2", k.Force2));
    }

    static Texto Mapa(MapInfo m, bool exported)
    {
        float length = new TrackLayout(m).Length;
        return new Texto().S("Key", m.Key).S("Name", m.Name).S("Summary", m.Summary).I("Price", m.Price).I("Laps", m.Laps).I("Checkpoints", m.Checkpoints).F("Reward", m.Reward).F("Length", length)
            .B("Explore", m.Explore).B("Exported", exported).B("Snows", m.Snowfall).I("Hour", m.Hour).B("Cycle", m.Cycle).B("Neon", m.Neon).F("Wet", m.Wet).F("FogDensity", m.FogDensity)
            .C("Fog", m.Fog).C("FogSun", m.FogSun).C("Dust", m.Dust).I("Road", (int)m.Road).I("Ground", (int)m.Ground).I("Patch", (int)m.Patch).I("Blend", (int)m.Blend)
            .C("LooseA", m.LooseA).C("LooseB", m.LooseB).C("RoadA", m.RoadA).C("RoadB", m.RoadB).C("PatchA", m.PatchA).C("PatchB", m.PatchB).C("BlendA", m.BlendA).C("BlendB", m.BlendB)
            .C("AltA", m.AltA).C("AltB", m.AltB).C("RockTop", m.RockTop).C("Mountain", m.Mountain).C("Stone", m.Stone).C("Leaf", m.Leaf).C("ShrubLeaf", m.ShrubLeaf).C("GrassLeaf", m.GrassLeaf)
            .F("Strata", m.Strata).F("Snow", m.Snow).F("RockCover", m.RockCover).F("MountainCover", m.MountainCover).F("Grass", m.Grass).I("Trees", (int)m.Trees)
            .B("Lake", m.Lake).B("Water", m.Water).B("Sea", m.Sea)
            .L("Area", new[] { m.Center.x - m.HalfX, m.Center.y - m.HalfZ, m.Center.x + m.HalfX, m.Center.y + m.HalfZ });
    }
}
