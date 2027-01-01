#pragma once

#include "CoreMinimal.h"
#include "Components/SceneComponent.h"
#include "Rally/CarSpec.h"
#include "RallyCarAudio.generated.h"

class UAudioComponent;
class USoundAttenuation;
class USoundWave;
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
	/** Sons continuos alem do motor. Cada um tem volume que anda aos poucos e para sozinho quando fica mudo. */
	enum ELoop : int32 { Turbo, Gears, Wind, Hard, Soft, Squeal, Slide, Scrape, LoopCount };
	struct FLayer { float Rpm = 1.f; bool bLoad = false; int32 Kind = 0; }; // Kind: 0 escape, 1 admissao, 2 mecanica

	UAudioComponent* NewVoice();
	void Engine(const ARallyCar& Car, float Dt);
	void Road(const ARallyCar& Car, float Dt);
	void SetLoop(ELoop Which, USoundWave* Sound, float Volume, float Pitch, float Dt, float Quick = 10.f);
	void OneShot(const TCHAR* Name, float Volume, float Pitch, const FVector* Point = nullptr);
	void Silence();
	float EngineMaster() const;

	UPROPERTY() TArray<TObjectPtr<UAudioComponent>> EngineLayers;
	UPROPERTY() TArray<TObjectPtr<UAudioComponent>> Loops;
	/** Alcance dos sons que tem lugar no mundo (adversarios). */
	UPROPERTY() TObjectPtr<USoundAttenuation> Hearing;
	TArray<FLayer> Layers;
	std::vector<float> Rpms;
	float LoopVolume[LoopCount] = {};
	float Load = 0.f, Boost = 0.f, Dip = 0.f, Fade = 0.f, Inside = 0.f, Duck = 0.f, LastThrottle = 0.f, LastFall = 0.f, Thumped = 0.f, HitWait = 0.f;
	int32 LastGear = 0, LastTyres = 0;
	bool bCabin = false, bIsPlayer = false, bRunning = false;
};
