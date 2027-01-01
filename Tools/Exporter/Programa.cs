using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Linq;
using RallyCar;

/// <summary>Exportador do jogo original. Cada tarefa roda em um processo: o nucleo usa listas estaticas e nao aceita threads.</summary>
public static class Programa
{
    public static string Jogo, Arte, Dados;

    public static int Main(string[] args)
    {
        CultureInfo.CurrentCulture = CultureInfo.InvariantCulture;
        if (args.Length < 1) { Console.Error.WriteLine("uso: exporter fichas | carros <i> <n> | sons <i> <n> | texturas | mapa <chave>"); return 2; }
        Jogo = Need("JOGO"); Arte = Need("ARTE"); Dados = Need("DADOS");
        ModelFile.Read = n => File.ReadAllBytes(Path.Combine(Jogo, "Assets/RallyCar/Resources", n + ".bytes"));
        Stopwatch clock = Stopwatch.StartNew();
        switch (args[0])
        {
            case "fichas": Fichas.Exportar(); break;
            case "carros": Carros.Exportar(int.Parse(args[1]), int.Parse(args[2])); break;
            case "sons": Sons.Exportar(int.Parse(args[1]), int.Parse(args[2])); break;
            case "texturas": Texturas.Exportar(); break;
            case "mapa": Mapas.Exportar(args[1]); break;
            default: Console.Error.WriteLine("tarefa desconhecida: " + args[0]); return 2;
        }
        Console.WriteLine(string.Join(" ", args) + ": " + clock.Elapsed.TotalSeconds.ToString("0.0") + " s");
        return 0;
    }

    static string Need(string name)
    {
        string v = Environment.GetEnvironmentVariable(name);
        if (string.IsNullOrEmpty(v)) throw new Exception("falta a variavel " + name + "; use run.sh");
        return v;
    }

    /// <summary>Grava de uma vez so: dois processos podem gerar o mesmo arquivo.</summary>
    public static void Gravar(string path, byte[] data)
    {
        Directory.CreateDirectory(Path.GetDirectoryName(path));
        string temp = path + "." + Environment.ProcessId + ".tmp";
        File.WriteAllBytes(temp, data);
        File.Move(temp, path, true);
    }

    public static void Copiar(string from, string to) { Gravar(to, File.ReadAllBytes(from)); }
}
