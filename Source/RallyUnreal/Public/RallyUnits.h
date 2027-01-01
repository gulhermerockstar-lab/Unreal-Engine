#pragma once

#include "CoreMinimal.h"
#include "Rally/Types.h"

/** Unica ponte entre os eixos do nucleo (metros, Y para cima) e os da Unreal (centimetros, Z para cima). */
namespace RallyUnits
{
	FORCEINLINE FVector ToUE(const rally::Vec3& V) { return FVector(V.z, V.x, V.y) * 100.0; }
	FORCEINLINE FVector DirToUE(const rally::Vec3& V) { return FVector(V.z, V.x, V.y); }
	FORCEINLINE rally::Vec3 FromUE(const FVector& V) { return rally::Vec3(float(V.Y * 0.01), float(V.Z * 0.01), float(V.X * 0.01)); }
	FORCEINLINE rally::Vec3 DirFromUE(const FVector& V) { return rally::Vec3(float(V.Y), float(V.Z), float(V.X)); }
}
