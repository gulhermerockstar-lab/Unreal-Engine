#pragma once

#include "CoreMinimal.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "Tickable.h"
#include "Rally/RaceProgress.h"
#include "Rally/DriftScore.h"
#include "Rally/AiDriver.h"
#include "RallySession.generated.h"

class ARallyCar;
class ARallyWorld;
class ARallyCamera;

UENUM()
enum class ERallyState : uint8 { Loading, Menu, Countdown, Racing, Paused, Finished };

DECLARE_MULTICAST_DELEGATE(FRallyEvent);
DECLARE_MULTICAST_DELEGATE_OneParam(FRallyText, const FString&);

/** Regras da corrida e ciclo de vida: menu, carga, largada, corrida, chegada. Dono: fisica/corrida. */
UCLASS()
class RALLYUNREAL_API URallySession : public UGameInstanceSubsystem, public FTickableGameObject
{
	GENERATED_BODY()
public:
	static URallySession* Get(const UObject* WorldContext);

	// Comandos (interface -> corrida).
	void ShowMenu();                 // mostra o carro escolhido parado na largada do mapa escolhido
	void StartRace(bool bFreeRoam);  // usa mapa, carro, voltas, rivais e dificuldade do URallyProfile
	void Restart();
	void SetPaused(bool bPaused);
	void Respawn();                  // volta a pista com o carro inteiro
	void ToggleGearbox();
	void NextCamera();
	void RefreshCar();               // pintura ou pecas mudaram na garagem

	// Estado (corrida -> interface).
	ERallyState State() const { return CurrentState; }
	float LoadingProgress() const { return Loading; }
	float Countdown() const { return CountdownLeft; }
	bool IsFreeRoam() const { return bFree; }
	int32 Position() const { return PlayerPosition; }
	int32 Racers() const { return Cars.Num(); }
	int32 Laps() const { return LapCount; }
	ARallyCar* Player() const;
	ARallyCar* Car(int32 I) const;
	const rally::RaceProgress* Progress(int32 I) const;
	FString NameOf(int32 I) const;
	TArray<int32> Standing() const;  // indices dos carros, do primeiro ao ultimo
	const rally::DriftScore& Drift() const { return DriftPoints; }
	float Draft() const { return PlayerDraft; }
	int32 Earned() const { return EarnedCoins; }
	bool NewRecord() const { return bRecord; }
	bool NeedsHelp() const { return bHelp; }
	bool WrongWay() const;
	ARallyWorld* Scenery() const;

	FRallyEvent OnStateChanged;
	FRallyText OnMessage;

	virtual void Deinitialize() override;
	virtual void Tick(float DeltaSeconds) override;
	virtual TStatId GetStatId() const override;
	virtual bool IsTickable() const override { return !IsTemplate(); }
	virtual UWorld* GetTickableGameObjectWorld() const override { return GetWorld(); }

private:
	struct FRacer { TUniquePtr<rally::RaceProgress> Progress; TUniquePtr<rally::AiDriver> Driver; FString Name; float Stuck = 0.f; float Hold = 0.f; };

	UPROPERTY() TArray<TObjectPtr<ARallyCar>> Cars;
	UPROPERTY() TObjectPtr<ARallyWorld> World;
	UPROPERTY() TObjectPtr<ARallyCamera> Camera;
	TArray<FRacer> Racers_;
	TSharedPtr<const rally::Track> Track;
	rally::DriftScore DriftPoints;
	ERallyState CurrentState = ERallyState::Loading;
	float Loading = 0.f, CountdownLeft = 0.f, PlayerDraft = 0.f;
	int32 PlayerPosition = 1, LapCount = 1, EarnedCoins = 0;
	bool bFree = false, bRecord = false, bHelp = false;

	void SetState(ERallyState Next);
	void SpawnCars(int32 Rivals, bool bMenu);
	void TickRace(float Dt);
	void TickContacts(float Dt);
	void Finish();
};
