#pragma once

#include "CoreMinimal.h"
#include "Camera/CameraActor.h"
#include "RallyCamera.generated.h"

class ARallyCar;

/** O numero vai gravado no progresso do jogador: vista nova entra sempre no fim. */
UENUM()
enum class ERallyView : uint8 { Chase, Bonnet, Interior, Far };

/** Perseguicao perto e longe, capo e interior, mais a volta lenta em torno do carro no menu. Porte de CameraRig.cs. Dono: fisica. */
UCLASS()
class RALLYUNREAL_API ARallyCamera : public ACameraActor
{
	GENERATED_BODY()
public:
	ARallyCamera(const FObjectInitializer& Init);
	virtual void Tick(float DeltaSeconds) override;
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;

	void Follow(ARallyCar* Target);
	ERallyView View() const { return Current; }
	void SetView(int32 Which);
	/** De perto, de longe, capo e interior, nessa ordem. */
	void Next();
	/** Vai direto para tras do carro, sem transicao. */
	void Snap();
	/** Mostra a traseira por alguns segundos: e onde o fogo do escapamento aparece. */
	void ShowTail() { Tail = 3.5f; }
	/** Gira em torno do carro na garagem, em graus. */
	void Turn(float Degrees) { Spin += Degrees; }

	/** Ligada no menu e depois da chegada. */
	bool bOrbit = false;
	/** Desloca o centro da tela, de -1 a 1: o carro fica ao lado dos menus. */
	float Shift = 0.f;

private:
	bool Outside() const { return Current == ERallyView::Chase || Current == ERallyView::Far; }
	void Look(float Dt);
	double Ride(double Height, float Dt);
	double Floor(const FVector& At) const;
	float Aspect() const;
	void Impact(float Speed, const FVector& Point);

	UPROPERTY() TObjectPtr<ARallyCar> Car;
	FDelegateHandle ImpactHandle;
	ERallyView Current = ERallyView::Chase;
	FVector Heading = FVector::ForwardVector, Aim = FVector::ForwardVector, Level = FVector::UpVector;
	double RideHeight = 0.0, Climb = 0.0, LastVertical = 0.0; // cm e cm/s, ja filtrados: a camera de tras nao treme com a suspensao
	double Nod = 0.0;
	float Yaw = 0.f, Pitch = 0.f, Rest = 0.f, Pace = 0.f, Reach = 5.6f, Bump = 0.f, OrbitAngle = 205.f, Spin = 0.f, Tail = 0.f;
	bool bCentering = false;
};
