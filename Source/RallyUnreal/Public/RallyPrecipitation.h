#pragma once

#include "CoreMinimal.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "RallyPrecipitation.generated.h"

/** Chuva e neve em volta da camera: retangulos instanciados, calculados em CPU. Dono: graficos. */
UCLASS()
class RALLYUNREAL_API URallyPrecipitation : public UInstancedStaticMeshComponent
{
	GENERATED_BODY()
public:
	URallyPrecipitation();

	/** Limite de pingos ou flocos conforme a qualidade. */
	void SetBudget(int32 Most);
	/**
	 * Uma vez por quadro. Rain e Snow de 0 a 1; Gust de -1 a 1; Ground e a altura do chao sob a camera (cm).
	 * EyeVelocity em cm/s: os riscos inclinam contra o movimento do carro.
	 */
	void Step(float Dt, const FVector& Eye, const FVector& EyeVelocity, const FVector& Look, float Rain, float Snow, float Gust, float Ground);

private:
	struct FDrop { FVector3f Seed; float Speed, Size; };
	void Prepare();
	TArray<FDrop> Drops;
	TArray<FTransform> Places;
	FVector Drift = FVector::ZeroVector; // quanto a nuvem de pingos ja andou
	float Clock = 0.f;
	int32 Budget = 500, Painted = -1;
	bool bHidden = true;
};
