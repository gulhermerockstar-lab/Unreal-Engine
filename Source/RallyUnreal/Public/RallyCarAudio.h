#pragma once

#include "CoreMinimal.h"
#include "Components/SceneComponent.h"
#include "Rally/CarSpec.h"
#include "RallyCarAudio.generated.h"

class UAudioComponent;
class ARallyCar;

/** Motor em camadas (giro x carga), turbo, pneus por piso, vento e batidas. Dono: migracao/som. */
UCLASS()
class RALLYUNREAL_API URallyCarAudio : public USceneComponent
{
	GENERATED_BODY()
public:
	URallyCarAudio();
	void Configure(const rally::CarSpec& Spec, bool bPlayer);
	virtual void TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction) override;
	void Crash(const FVector& Point, float Change, bool bWood);
	void SetInside(bool bInside) { bCabin = bInside; }

private:
	struct FLayer { float Rpm = 0.f; bool bLoad = false; int32 Kind = 0; };
	UPROPERTY() TArray<TObjectPtr<UAudioComponent>> EngineLayers;
	UPROPERTY() TObjectPtr<UAudioComponent> Turbo;
	UPROPERTY() TObjectPtr<UAudioComponent> Rolling;
	UPROPERTY() TObjectPtr<UAudioComponent> Sliding;
	UPROPERTY() TObjectPtr<UAudioComponent> Wind;
	TArray<FLayer> Layers;
	bool bCabin = false, bIsPlayer = false;
};
