#pragma once

#include "CoreMinimal.h"
#include "Components/SceneComponent.h"
#include "Rally/CarLook.h"
#include "Rally/CarSpec.h"
#include "RallyCarEffects.generated.h"

class ARallyCar;
class ARallyWorld;
class UInstancedStaticMeshComponent;
class UMaterialInstanceDynamic;
class USpotLightComponent;

/** Poeira, lama, neve, spray, fumaca, faiscas e fogo do escape com particulas instanciadas em CPU, rastros, e sujeira/amassado na lataria. Dono: graficos. */
UCLASS()
class RALLYUNREAL_API URallyCarEffects : public USceneComponent
{
	GENERATED_BODY()
public:
	URallyCarEffects();
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;
	virtual void TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction) override;

	/**
	 * Veste o carro: cria os materiais dinamicos das malhas do dono e passa medidas, cores e adesivo.
	 * ARallyCar chama em Configure e ApplyLook, depois de trocar as malhas.
	 */
	void Dress(const rally::CarSpec& Spec, const rally::CarLook& Look);
	/** Ponteiros do painel, de 0 a 1. */
	void SetGauges(float Rpm, float Speed);
	/** Carro inteiro e limpo, sem particulas (nova largada). */
	void Clear();
	/** Labareda nas ponteiras, forca de 0 a 1: o som do estouro chama junto. */
	void Backfire(float Strength);
	/** Limite de particulas conforme a qualidade. */
	void SetBudget(int32 Most);
	/** 0 limpo, 1 coberto: vai para o material do carro. */
	float Dirt() const { return DirtAmount; }

private:
	struct FPuff
	{
		FVector Position = FVector::ZeroVector, Velocity = FVector::ZeroVector;
		float Age = 0.f, Life = 0.f, Size = 0.f, Grow = 0.f, Gravity = 0.f, Turn = 0.f, Kind = 0.f;
		FLinearColor Color = FLinearColor::White;
	};
	struct FDent { FVector At = FVector::ZeroVector, Into = FVector::ZeroVector; float Radius = 1.f, Depth = 0.f; };

	void Prepare();
	void Puff(const FVector& At, const FVector& Velocity, float Size, float Grow, const FLinearColor& Color, float Life, float Gravity, float Kind);
	void Spray(int32 I, float Dt);
	void Mark(int32 I);
	void Smoke(float Dt);
	void Crash(const FVector& Point, const FVector& Into, float Change);
	void Draw(float Dt, const FVector& Eye, const FQuat& View);
	void PushDents();
	void Set(FName Name, float Value);
	void Set(FName Name, const FLinearColor& Value);
	ARallyCar* Car() const;

	TArray<FPuff> Puffs;
	TArray<FTransform> Places;
	FDent Dents[4];
	FVector LastMark[4] = {FVector::ZeroVector, FVector::ZeroVector, FVector::ZeroVector, FVector::ZeroVector};
	float DirtAmount = 0.f, Emit[4] = {0.f, 0.f, 0.f, 0.f}, Airborne[4] = {0.f, 0.f, 0.f, 0.f};
	float ShownDirt = -1.f, ShownBrake = -1.f, ShownBurn = -1.f, ShownRe = -1.f, ShownLamp = -1.f, SmokeDebt = 0.f;
	int32 Budget = 160, NextPuff = 0, NextMark = 0, Living = 0;
	bool bMarking[4] = {false, false, false, false};
	FDelegateHandle CrashHandle;
	TArray<FVector> Pipes; // ponteiras, no espaco do carro (cm)
	FVector PipeWay = FVector::BackwardVector;
	TWeakObjectPtr<ARallyWorld> Scenery;

	UPROPERTY() TObjectPtr<UInstancedStaticMeshComponent> Cloud;
	UPROPERTY() TObjectPtr<UInstancedStaticMeshComponent> Trail;
	UPROPERTY() TObjectPtr<USpotLightComponent> Lamp;
	UPROPERTY() TArray<TObjectPtr<UMaterialInstanceDynamic>> Skins;
};
