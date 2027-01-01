#pragma once

#include "CoreMinimal.h"

/**
 * Materiais mestres em /Game/Gerado/Materials/M_<nome>. Implementado em RallyMaterials.cpp (graficos).
 *
 * O commandlet RallyContent importa as texturas ANTES de chamar BuildAll e as malhas DEPOIS, para cada secao achar o seu material.
 * Se M_<nome> nao existir, ele tenta o nome sem o que vem depois de "_" (Planta_Galho -> Planta) e avisa no log.
 *
 * Nomes que aparecem nas secoes das malhas exportadas, e o que cada vertice traz (cor do vertice ja e o valor cru/linear):
 *  Carro            uv0.x: 0 cor propria, 1 recebe a pintura, 2 recebe a cor das rodas; uv0.y: codigo do material (CarMeshes.cs).
 *  Interior         cabine, volante e piloto: mesmos dados, mais os codigos 9 forro, 10 mostradores, 11 espelho, 12 tela, 13 couro.
 *  Vidro            mesmos dados; so as janelas da carroceria de perto.
 *  Chao             terreno. cor: R gelo/lama, G oclusao, B pista batida, A primeiro chao (1-A = segundo, Blend*). uv0 = (x, z) em metros.
 *  Estrada          igual ao Chao, com uv0 = (afastamento lateral, distancia) em metros. Ruas da cidade tambem usam este.
 *  Planta_Galho     coniferas, palmeira e cacto: textura T Galho. cor RGB = tom, A = oclusao.
 *  Planta_Folhas    folhosas e moitas: textura T Folhas.
 *  Planta_Capim     capim: textura T Capim.
 *  Planta_Cartao    arvore ao longe (LOD2): textura T ArvoresAoLonge.
 *  Rocha            cor RGB, A = oclusao.
 *  Objeto           enfeites, placas, cercas. uv0.x: -1 liso, -2 brilha sempre com forca uv0.y, -3 brilha so a noite. uv1.x = numero do quebravel (0 = nao quebra).
 *  Predio           predios e casas. uv0 >= 0: janelas (x) e andares (y); negativos como no Objeto; uv0.y < -2.5 = telha.
 *  Agua             cor R = quanto e raso. uv0 = (x, z) em metros.
 *  Montanha         cor RGB; uv0.x = quanto de pedra/neve aparece.
 */
namespace RallyMaterials
{
	void BuildAll();
}
