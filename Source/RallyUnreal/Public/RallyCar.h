#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Pawn.h"
#include "Rally/CarSpec.h"
#include "Rally/CarLook.h"
#include "Rally/CarControl.h"
#include "Rally/Track.h"
#include "RallyCar.generated.h"

class UBoxComponent;
class UStaticMeshComponent;
class UPhysicalMaterial;
class ARallyWorld;
class URallyMovement;
class URallyCarAudio;
class URallyCarEffects;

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
DECLARE_MULTICAST_DELEGATE_TwoParams(FRallyImpact, float /*Speed m/s*/, const FVector& /*Point*/);
DECLARE_MULTICAST_DELEGATE_OneParam(FRallyExplosion, class ARallyCar*);

/**
 * Carro com Chaos Vehicles: jogador e adversarios usam a mesma classe. Dono: fisica.
 * O Chaos cuida do corpo, das molas e do contato dos pneus; rally::CarControl decide torque, freio, direcao e aderencia.
 * A origem do ator e o centro da caixa de batida, e nao o chao: use FromCar para pontos medidos no carro.
 */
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
	/** Conserta e limpa; nao muda o lugar. */
	void Mend();
	/** Sai andando (m/s) depois de voltar a pista. */
	void Roll(float Speed);
	/** Empurrao de uma explosao por perto, em m/s. */
	void Shove(const FVector& Change);
	/** Atravessa os outros carros em vez de bater. */
	void SetGhost(bool bOn);
	/** Ponto medido no carro (m, origem no chao) para o mundo (cm). */
	FVector FromCar(const rally::Vec3& P) const;

	rally::DriveInput DriveInput;
	/** Ligado depois da chegada: quem dirige e AutoInput, e nao o controle do jogador. */
	bool bAutopilot = false;
	rally::DriveInput AutoInput;
	bool bEngaged = false;   // falso na largada e na chegada
	bool bManual = false;
	float Rain = 0.f, Draft = 0.f;  // 0 a 1, escritos pela corrida
	TWeakObjectPtr<ARallyWorld> Scenery;
	void ShiftUp();
	void ShiftDown();

	const rally::CarSpec& Spec() const { return Control.Spec(); }
	const rally::Damage& Damage() const { return Control.Hurt; }
	const FRallyWheelState& Wheel(int32 I) const { return WheelStates[I]; }
	float SpeedKmh() const { return FMath::Abs(Control.ForwardSpeed) * 3.6f; }
	float GetForwardSpeed() const { return Control.ForwardSpeed; } // m/s
	float SlipAngle() const { return Control.SlipAngle; }               // graus
	float Rpm() const { return Control.DisplayRpm(bEngaged); }
	int32 Gear() const { return Control.Motor.Gear(); }             // -1 re, 0 neutro, 1..6
	float Throttle() const { return Control.Throttle; }
	float Brake() const { return Control.Brake; }
	float RoadDistance() const { return Distance; }
	float RoadLateral() const { return Lateral; }
	int32 GroundedWheels() const { return Control.Grounded; }
	float SteerAngle() const { return (Steered[0] + Steered[1]) * 0.5f; } // graus, das rodas da frente
	bool IsPlayer() const { return bIsPlayer; }

	FRallyCrash OnCrash;          // amassou: mudanca de velocidade que o carro sofreu
	FRallyImpact OnImpact;        // encostou: velocidade do encontro, mesmo sem amassar
	FRallyExplosion OnExplode;

	UStaticMeshComponent* BodyMesh() const { return Body; }
	/** Pontos de camera no espaco do carro (cm). */
	FVector DriverEye() const;
	FVector BonnetEye() const;
	void SetCockpitView(bool bInside);

protected:
	UPROPERTY(VisibleAnywhere) TObjectPtr<UBoxComponent> Chassis;      // raiz fisica
	UPROPERTY(VisibleAnywhere) TObjectPtr<UBoxComponent> Cabin;        // segunda caixa, soldada na raiz
	UPROPERTY(VisibleAnywhere) TObjectPtr<UStaticMeshComponent> Body;
	UPROPERTY(VisibleAnywhere) TObjectPtr<UStaticMeshComponent> BodyFar;
	UPROPERTY(VisibleAnywhere) TObjectPtr<UStaticMeshComponent> Interior;
	UPROPERTY(VisibleAnywhere) TObjectPtr<UStaticMeshComponent> SteeringWheel;
	UPROPERTY(VisibleAnywhere) TArray<TObjectPtr<UStaticMeshComponent>> WheelMeshes;
	UPROPERTY(VisibleAnywhere) TArray<TObjectPtr<UStaticMeshComponent>> WheelsFar;
	UPROPERTY(VisibleAnywhere) TObjectPtr<URallyMovement> Movement;
	UPROPERTY(VisibleAnywhere) TObjectPtr<URallyCarAudio> Audio;
	UPROPERTY(VisibleAnywhere) TObjectPtr<URallyCarEffects> Effects;
	UPROPERTY() TObjectPtr<UPhysicalMaterial> Slippery;

	UFUNCTION() void HandleHit(UPrimitiveComponent* HitComponent, AActor* Other, UPrimitiveComponent* OtherComponent, FVector NormalImpulse, const FHitResult& Hit);

private:
	void Shape();                     // caixas de batida, encurtadas pelos amassados
	void Simulate(float Dt);
	void ShowWheels(float Dt);
	void Dent(const FVector& Point, FVector Into, float Change);
	void Settle(const FVector& Ground, const FQuat& Turn);

	rally::CarControl Control;
	TSharedPtr<const rally::Track> Track;
	FRallyWheelState WheelStates[4];
	FVector Centre = FVector::ZeroVector;   // centro da caixa, no espaco do carro (cm)
	FVector Hubs[4];                        // centro das rodas com o carro parado, no espaco do carro (cm)
	FVector VelocityBefore = FVector::ZeroVector; // antes do passo da fisica: a batida precisa dela
	TMap<TWeakObjectPtr<UPrimitiveComponent>, double> Touching; // ultima vez que encostou em cada coisa
	float Raise = 0.f, Rise = 0.f, Drop = 0.f, Steered[2] = {0.f, 0.f}, WheelDrop[4] = {0.f, 0.f, 0.f, 0.f};
	float Distance = 0.f, Lateral = 0.f;
	double Scraped = 0.0;
	bool bIsPlayer = false, bBelly = false, bInside = false;
};
