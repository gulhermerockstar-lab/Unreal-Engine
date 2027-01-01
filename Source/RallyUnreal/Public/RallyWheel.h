#pragma once

#include "CoreMinimal.h"
#include "ChaosVehicleWheel.h"
#include "ChaosWheeledVehicleMovementComponent.h"
#include "RallyWheel.generated.h"

/** Roda base: todos os numeros de cada carro entram por URallyMovement, e nao por esta classe. Dono: fisica. */
UCLASS()
class RALLYUNREAL_API URallyWheel : public UChaosVehicleWheel
{
	GENERATED_BODY()
public:
	URallyWheel(const FObjectInitializer& Init);
};

/** Medidas de uma roda. Comprimentos em cm; mola e amortecedor em N/m e N.s/m, que no Chaos tem o mesmo valor em (kg.cm/s2)/cm. */
struct FRallyWheelSetup
{
	FVector Hub = FVector::ZeroVector; // centro da roda com o carro parado, no espaco do chassi
	float Radius = 33.f, Spring = 29000.f, Damper = 3600.f, Raise = 14.f, Drop = 10.f;
};

/** O que o CarControl manda para cada roda a cada quadro. */
struct FRallyWheelCommand
{
	float Drive = 0.f, Brake = 0.f;  // N.m
	float Steer = 0.f;               // graus
	float Grip = 1.f;                // aderencia total: forca = carga * Grip
	float Stiffness = 60000.f;       // N por radiano de escorregamento lateral
	float Slide = 1.f;               // quanto da aderencia sobra arrastando
	float Radius = 33.f;             // cm; menor com pneu furado
};

/**
 * Movimento do Chaos com raiz comum (caixa), sem malha com ossos.
 *
 * Conferido no codigo da Unreal 5.9:
 *  - as configuracoes de roda e suspensao do Chaos apontam para o objeto padrao da classe da roda, que seria o mesmo para todos os carros.
 *    Aqui cada carro tem as suas copias;
 *  - SetSuspensionParams so serve com malha com ossos: ele le uma lista de restricoes que nao existe com uma caixa. Por isso nao e usado;
 *  - sem essas restricoes, a mola so empurra o carro com p.Vehicle.DisableConstraintSuspension = 1. UseForceSuspension liga isso;
 *  - o nome do osso nao pode ser vazio, mas sem malha com ossos ele so e conferido, e nao procurado.
 */
UCLASS()
class RALLYUNREAL_API URallyMovement : public UChaosWheeledVehicleMovementComponent
{
	GENERATED_BODY()
public:
	URallyMovement(const FObjectInitializer& Init);

	/** Cabin: segunda caixa de batida, soldada na raiz. Troca massa, centro de massa, inercia (kg.m2, eixos da Unreal) e rodas, e monta o veiculo de novo. */
	void Rebuild(float MassKg, const FVector& CenterOfMass, const FVector& Inertia, const FRallyWheelSetup (&Setup)[4], UPrimitiveComponent* Cabin);
	void Command(const FRallyWheelCommand (&Orders)[4]);
	/** rad/s, positivo para a frente. */
	float WheelSpin(int32 Wheel) const;
	static void UseForceSuspension();

	virtual void SetupVehicle(TUniquePtr<Chaos::FSimpleWheeledVehicle>& PVehicle) override;

private:
	void ApplyMass(FBodyInstance* Chassis);

	FVector TensorWanted = FVector::OneVector; // kg.cm2
	FRallyWheelSetup Measures[4];
	Chaos::FSimpleWheelConfig WheelData[4];
	Chaos::FSimpleSuspensionConfig SuspensionData[4];
};
