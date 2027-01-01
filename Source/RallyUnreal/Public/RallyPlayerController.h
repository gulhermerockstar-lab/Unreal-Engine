#pragma once

#include "CoreMinimal.h"
#include "GameFramework/PlayerController.h"
#include "Rally/TouchLayout.h"
#include "RallyPlayerController.generated.h"

/** Le toque (varios dedos), inclinacao, teclado e controle e entrega tudo em ARallyCar::DriveInput. Dono: interface. */
UCLASS()
class RALLYUNREAL_API ARallyPlayerController : public APlayerController
{
	GENERATED_BODY()
public:
	ARallyPlayerController();
	virtual void BeginPlay() override;
	virtual void PlayerTick(float DeltaTime) override;

	/** Para a camera: graus arrastados desde a ultima chamada (X guinada, Y inclinacao), do dedo e do analogico direito. */
	FVector2D TakeLook();
	/** Ha um giro em andamento: a camera fica onde a pessoa deixou, ate TakeRecenter. */
	bool IsLooking() const { return Pad.Parked || bStickLook; }
	/** Dois toques na tela: volta para tras do carro. */
	bool TakeRecenter();
	/** Segurado (V ou analogico direito): ver a frente do carro. */
	bool IsFrontView() const { return bFront; }

	// Usados pela interface.
	rally::TouchPad Pad;
	rally::TouchLayout Layout;
	rally::ControlOptions Options;
	float ThrottleLimit = 1.f;
	/** O ultimo aparelho usado foi a tela: mostra os botoes. */
	bool bTouching = false;
	/** Ha volante na tela, setas ou sensor: o tipo de direcao que vale agora. */
	int32 Steering() const;
	void TouchButton(int32 Id);
	void ReloadControls();
	/** Um menu abriu ou fechou: muda o foco e solta os pedais. */
	void SetMenuOpen(bool bOpen);
	void LevelTilt();
	void TogglePause();

private:
	void ReadTilt();
	void Shake(float Health);

	FVector2D Look = FVector2D::ZeroVector;
	float KeySteer = 0.f, KeyGas = 0.f, KeyBrake = 0.f, Tilt = 0.f, LastHealth = 1.f;
	bool bMenu = true, bFront = false, bStickLook = false, bTiltReady = false;
	double TiltAsked = 0.0;
};
