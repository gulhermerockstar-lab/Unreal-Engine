using System.Collections.Generic;
using System.Linq;
using RallyCar;
using UnityEngine;

public static class Carros
{
    public static void Exportar(int part, int parts)
    {
        for (int i = part; i < CarSpec.All.Length; i += parts)
        {
            CarSpec s = CarSpec.All[i];
            CarLook look = CarLook.For(s);
            CarMeshes near = new CarMeshes(s, look, true), far = new CarMeshes(s, look, false);
            // So as janelas da versao de perto viram vidro transparente, como em CarModels.Glazed.
            float glass = s.Model != null ? CarMeshes.Glass : CarMeshes.Canopy;
            MeshBuilder body = near.Body();
            string dir = "Cars/" + s.Key;
            new Malha().Juntar(body, v => body.Uvs[v].y == glass ? "Vidro" : "Carro").Gravar(dir + "_Body");
            new Malha().Juntar(far.Body(), "Carro").Gravar(dir + "_BodyLod");
            new Malha().Juntar(near.Wheel(-1), "Carro").Gravar(dir + "_WheelL");
            new Malha().Juntar(near.Wheel(1), "Carro").Gravar(dir + "_WheelR");
            new Malha().Juntar(far.Wheel(-1), "Carro").Gravar(dir + "_WheelLLod");
            new Malha().Juntar(far.Wheel(1), "Carro").Gravar(dir + "_WheelRLod");
            new Malha().Juntar(near.Interior(), "Interior").Gravar(dir + "_Interior");
            new Malha().Juntar(CarMeshes.SteeringWheel(CarMeshes.WheelOf(s)), "Interior").Gravar(dir + "_SteeringWheel");
        }
        if (part == 0) new Malha().Juntar(CarMeshes.Driver(), "Interior").Gravar("Cars/Piloto");
    }
}
