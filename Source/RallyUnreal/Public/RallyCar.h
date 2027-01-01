#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Pawn.h"
#include "Rally/CarSpec.h"
#include "Rally/CarLook.h"
#include "Rally/Damage.h"
#include "Rally/Tyre.h"
#include "Rally/Track.h"
#include "RallyCar.generated.h"

class UBoxComponent;
class UStaticMeshComponent;
class UChaosWheeledVehicleMovementComponent;
class URallyCarAudio;
class URallyCarEffects;
class UMaterialInstanceDynamic;

/** Estado de uma roda, lido pelos efeitos, sons e rastros. Ordem: frente-esq, frente-dir, tras-esq, tras-dir. */
struct FRallyWheelState
{
	bool bGrounded = false;
	FVector Point = FVector::ZeroVector;
	FVector Normal = FVector::UpVector;
	float Slide = 0.f;      // m/s de escorregamento no chao
	float Skid = 0.f;       // 0 agarrado, 1 arrastando
	float Load = 1.f;       // 1 = peso parado
	float Compression = 0.5f; // 0 solta, 1 no batente
	float SpinDegrees = 0.f;
	rally::Surface Surface = rally::Surface::Dirt;
};

DECLARE_MULTICAST_DELEGATE_ThreeParams(FRallyCrash, const FVector& /*Point*/, const FVector& /*Into*/, float /*Change m/s*/);

/** Carro com Chaos Vehicles: jogador e adversarios usam a mesma classe. Dono: fisica. */
UCLASS()
class RALLYUNREAL_API ARallyCar : public APawn
{
	GENERATED_BODY()
public:
	ARallyCar();
	virtual void BeginPlay() override;
	virtual void Tick(float DeltaSeconds) override;

	/** Monta malhas, massa, rodas e motor. Chamar antes de Place. */
	void Configure(const rally::CarSpec& Spec, const rally::CarLook& Look, TSharedPtr<const rally::Track> Track, bool bPlayer);
	void ApplyLook(const rally::CarLook& Look);
	void Place(float Distance, float Lateral);
	void PlaceFree(const FTransform& Where);
	void Mend();

	rally::DriveInput DriveInput;
	bool bEngaged = false;   // falso na largada e na chegada
	bool bManual = false;
	void ShiftUp();
	void ShiftDown();

	const rally::CarSpec& Spec() const { return CarSpec; }
	const rally::Damage& Damage() const { return CarDamage; }
	const FRallyWheelState& Wheel(int32 I) const { return WheelStates[I]; }
	float SpeedKmh() const { return FMath::Abs(ForwardSpeed) * 3.6f; }
	float GetForwardSpeed() const { return ForwardSpeed; } // m/s
	float SlipAngle() const { return Slip; }               // graus
	float Rpm() const { return EngineRpm; }
	int32 Gear() const { return CurrentGear; }             // -1 re, 0 neutro, 1..6
	float Throttle() const { return EffectiveThrottle; }
	float Brake() const { return EffectiveBrake; }
	float RoadDistance() const { return Distance; }
	float RoadLateral() const { return Lateral; }
	int32 GroundedWheels() const;
	bool IsPlayer() const { return bIsPlayer; }

	FRallyCrash OnCrash;

	UStaticMeshComponent* BodyMesh() const { return Body; }
	/** Pontos de camera no espaco do carro (cm). */
	FVector DriverEye() const;
	FVector BonnetEye() const;
	void SetCockpitView(bool bInside);

protected:
	UPROPERTY(VisibleAnywhere) TObjectPtr<UBoxComponent> Chassis;      // raiz fisica
	UPROPERTY(VisibleAnywhere) TObjectPtr<UStaticMeshComponent> Body;
	UPROPERTY(VisibleAnywhere) TObjectPtr<UStaticMeshComponent> Interior;
	UPROPERTY(VisibleAnywhere) TObjectPtr<UStaticMeshComponent> SteeringWheel;
	UPROPERTY(VisibleAnywhere) TArray<TObjectPtr<UStaticMeshComponent>> WheelMeshes;
	UPROPERTY(VisibleAnywhere) TObjectPtr<UChaosWheeledVehicleMovementComponent> Movement;
	UPROPERTY(VisibleAnywhere) TObjectPtr<URallyCarAudio> Audio;
	UPROPERTY(VisibleAnywhere) TObjectPtr<URallyCarEffects> Effects;
	UPROPERTY() TArray<TObjectPtr<UMaterialInstanceDynamic>> Paint;

	UFUNCTION() void HandleHit(UPrimitiveComponent* HitComponent, AActor* Other, UPrimitiveComponent* OtherComponent, FVector NormalImpulse, const FHitResult& Hit);

	rally::CarSpec CarSpec;
	rally::Damage CarDamage;
	rally::TyreSet Tyres;
	TSharedPtr<const rally::Track> Track;
	FRallyWheelState WheelStates[4];
	float ForwardSpeed = 0.f, Slip = 0.f, EngineRpm = 900.f, EffectiveThrottle = 0.f, EffectiveBrake = 0.f, Distance = 0.f, Lateral = 0.f;
	int32 CurrentGear = 0;
	bool bIsPlayer = false;
};
