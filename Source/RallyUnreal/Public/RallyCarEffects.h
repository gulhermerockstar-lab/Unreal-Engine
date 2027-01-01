#pragma once

#include "CoreMinimal.h"
#include "Components/SceneComponent.h"
#include "RallyCarEffects.generated.h"

class UInstancedStaticMeshComponent;

/** Poeira, lama, neve, spray, fumaca e fogo do escape com particulas instanciadas em CPU, e sujeira/amassado na lataria. Dono: graficos. */
UCLASS()
class RALLYUNREAL_API URallyCarEffects : public USceneComponent
{
	GENERATED_BODY()
public:
	URallyCarEffects();
	virtual void TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction) override;
	void Clear();
	/** Limite de particulas conforme a qualidade. */
	void SetBudget(int32 Most);
	/** 0 limpo, 1 coberto: vai para o material do carro. */
	float Dirt() const { return DirtAmount; }

private:
	struct FPuff { FVector Position, Velocity; float Age, Life, Size, Grow; FLinearColor Color; };
	TArray<FPuff> Puffs;
	UPROPERTY() TObjectPtr<UInstancedStaticMeshComponent> Cloud;
	float DirtAmount = 0.f, Emit[4] = {0.f, 0.f, 0.f, 0.f};
	int32 Budget = 160;
};
