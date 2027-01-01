using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Text;
using RallyCar;

/// <summary>Sons sintetizados pelo jogo original, em WAV de 16 bits. Nomes que comecam em "L_" tocam em laco.</summary>
public static class Sons
{
    /// <summary>Giros gravados de cada motor, em partes do giro maximo (CarAudio.Voice, versao do celular).</summary>
    static readonly float[] At = { 0.20f, 0.50f, 0.86f };

    public static float[] Giros(CarSpec s) { return At.Select(a => SoundFactory.Engine(s, s.Redline * a, 1f).Rpm).ToArray(); }
    public static SoundFactory.EngineLoop Admissao(CarSpec s) { return EngineSynth.Intake(s, s.Redline * 0.62f); }
    public static SoundFactory.EngineLoop Mecanica(CarSpec s) { return EngineSynth.Mechanical(s, s.Redline * 0.42f); }

    public static void Exportar(int part, int parts)
    {
        for (int i = part; i < CarSpec.All.Length; i += parts)
        {
            CarSpec s = CarSpec.All[i];
            for (int k = 0; k < At.Length; k++)
            {
                Wav("L_Motor_" + s.Key + "_" + k + "_On", SoundFactory.Engine(s, s.Redline * At[k], 1f).Data);
                Wav("L_Motor_" + s.Key + "_" + k + "_Off", SoundFactory.Engine(s, s.Redline * At[k], 0f).Data);
            }
            Wav("L_Motor_" + s.Key + "_Admissao", Admissao(s).Data);
            Wav("L_Motor_" + s.Key + "_Mecanica", Mecanica(s).Data);
        }
        if (part != 0) return;
        Wav("L_Turbo", SoundFactory.Turbo()); Wav("L_Engrenagens", SoundFactory.Gears()); Wav("L_Vento", SoundFactory.Wind());
        Wav("L_Asfalto", RoadSounds.Asphalt()); Wav("L_AsfaltoMolhado", RoadSounds.WetRoad()); Wav("L_Cantada", RoadSounds.Squeal()); Wav("L_Raspar", RoadSounds.Scrape());
        foreach (RoadSounds.Loose k in Enum.GetValues(typeof(RoadSounds.Loose))) { Wav("L_Rolar_" + k, RoadSounds.Rolling(k)); Wav("L_Derrapar_" + k, RoadSounds.Sliding(k)); }
        Wav("Alivio", SoundFactory.BlowOff()); Wav("Marcha", SoundFactory.Shift()); Wav("Bipe", SoundFactory.Beep(620f, 0.16f)); Wav("Largada", SoundFactory.Beep(1040f, 0.5f)); Wav("Moeda", SoundFactory.Beep(1560f, 0.12f));
        for (int k = 1; k <= 3; k++) Wav("Estouro_" + k, SoundFactory.Pop(k));
        Wav("PneuEstoura", SoundFactory.Tyre()); Wav("Explosao", SoundFactory.Boom()); Wav("Suspensao", RoadSounds.Thump()); Wav("Trovao", SoundFactory.Thunder());
        foreach (RoadSounds.Hit k in Enum.GetValues(typeof(RoadSounds.Hit))) for (int take = 0; take < 2; take++) Wav("Batida_" + k + "_" + take, RoadSounds.Crash(k, take));
        Wav("L_Chuva", SoundFactory.Rain()); Wav("L_ChuvaNoTeto", RoadSounds.Roof());
        Wav("L_Cidade", NatureSounds.City()); Wav("L_Folhas", NatureSounds.Leaves()); Wav("L_Mar", NatureSounds.Sea()); Wav("L_Brisa", NatureSounds.Breeze()); Wav("L_Grilos", NatureSounds.Crickets());
        for (int k = 0; k < 4; k++) Wav("Passaro_" + k, NatureSounds.Bird(k));
        Wav("Buzina", NatureSounds.Horn());
    }

    static void Wav(string name, float[] data)
    {
        MemoryStream s = new MemoryStream();
        BinaryWriter w = new BinaryWriter(s);
        int bytes = data.Length * 2;
        w.Write(Encoding.ASCII.GetBytes("RIFF")); w.Write(36 + bytes); w.Write(Encoding.ASCII.GetBytes("WAVEfmt ")); w.Write(16); w.Write((short)1); w.Write((short)1);
        w.Write(SoundFactory.Rate); w.Write(SoundFactory.Rate * 2); w.Write((short)2); w.Write((short)16); w.Write(Encoding.ASCII.GetBytes("data")); w.Write(bytes);
        foreach (float f in data)
        {
            if (float.IsNaN(f)) throw new Exception("som com numero invalido: " + name);
            w.Write((short)Math.Round(Math.Clamp(f, -1f, 1f) * 32767f));
        }
        Programa.Gravar(Path.Combine(Programa.Arte, "Audio", name + ".wav"), s.ToArray());
    }
}
