#include "RallyPlayerController.h"

#include "Framework/Application/SlateApplication.h"
#include "HAL/PlatformTime.h"
#include "InputCoreTypes.h"
#include "RallyCar.h"
#include "RallyProfile.h"
#include "RallySession.h"

ARallyPlayerController::ARallyPlayerController()
{
	bShowMouseCursor = true;
	PrimaryActorTick.bTickEvenWhenPaused = true;
	bShouldPerformFullTickWhenPaused = true;
}

void ARallyPlayerController::BeginPlay()
{
	Super::BeginPlay();
#if PLATFORM_ANDROID || PLATFORM_IOS
	bTouching = true;
#endif
	ReloadControls();
	SetMenuOpen(true);
}

void ARallyPlayerController::ReloadControls()
{
	if (const URallyProfile* Profile = URallyProfile::Get(this))
	{
		Options = Profile->Data.Options();
		Layout.Load(Profile->Data.Controls());
	}
	Pad.Reset();
	TiltAsked = FPlatformTime::Seconds();
}

int32 ARallyPlayerController::Steering() const
{
	// Aparelho sem sensor: o volante aparece na tela. Da dois segundos para a primeira leitura chegar.
	return Options.Steering == 2 && !bTiltReady && FPlatformTime::Seconds() - TiltAsked > 2.0 ? 0 : Options.Steering;
}

void ARallyPlayerController::SetMenuOpen(bool bOpen)
{
	bMenu = bOpen;
	Pad.Reset();
	KeySteer = KeyGas = KeyBrake = 0.f;
	TiltAsked = FPlatformTime::Seconds();
	FlushPressedKeys();
	FInputModeGameAndUI Mode;
	Mode.SetLockMouseToViewportBehavior(EMouseLockMode::DoNotLock);
	Mode.SetHideCursorDuringCapture(false);
	SetInputMode(Mode);
	if (!bOpen && FSlateApplication::IsInitialized()) FSlateApplication::Get().SetAllUserFocusToGameViewport();
}

void ARallyPlayerController::TogglePause()
{
	URallySession* Session = URallySession::Get(this);
	if (!Session) return;
	if (Session->State() == ERallyState::Racing || Session->State() == ERallyState::Countdown) Session->SetPaused(true);
	else if (Session->State() == ERallyState::Paused) Session->SetPaused(false);
}

void ARallyPlayerController::TouchButton(int32 Id)
{
	URallySession* Session = URallySession::Get(this);
	if (!Session) return;
	ARallyCar* Car = Session->Player();
	switch (Id)
	{
	case rally::TouchLayout::GearUp: if (Car) Car->ShiftUp(); break;
	case rally::TouchLayout::GearDown: if (Car) Car->ShiftDown(); break;
	case rally::TouchLayout::Pause: TogglePause(); break;
	case rally::TouchLayout::Camera: Session->NextCamera(); break;
	case rally::TouchLayout::Track: Session->Respawn(); break;
	case rally::TouchLayout::Level: LevelTilt(); break;
	default: break;
	}
}

void ARallyPlayerController::ReadTilt()
{
	// Com Android.UnifyMotionSpace=1 (padrao), Gravity vem em g, ja virada com a tela: Y para a direita, Z para o alto dela,
	// e aponta para cima com o aparelho parado. Girar para a direita leva o vetor para a esquerda da tela.
	FVector Lean, Rotation, Gravity, Acceleration;
	GetInputMotionState(Lean, Rotation, Gravity, Acceleration);
	if (Gravity.IsNearlyZero(0.01)) return;
	bTiltReady = true;
	// Quase deitado na mesa: nao da para saber o giro; volta ao centro devagar.
	if (FMath::Square(Gravity.Y) + FMath::Square(Gravity.Z) < 0.0625) Tilt *= 0.9f;
	else Tilt = static_cast<float>(FMath::RadiansToDegrees(FMath::Atan2(-Gravity.Y, Gravity.Z)));
}

void ARallyPlayerController::LevelTilt()
{
	if (URallyProfile* Profile = URallyProfile::Get(this)) Profile->Data.SetTiltLevel(Tilt);
}

FVector2D ARallyPlayerController::TakeLook()
{
	const FVector2D Out = Look + FVector2D(Pad.LookX, Pad.LookY);
	Look = FVector2D::ZeroVector;
	Pad.LookX = Pad.LookY = 0.f;
	return Out;
}

bool ARallyPlayerController::TakeRecenter()
{
	const bool bOut = Pad.CenterLook;
	Pad.CenterLook = false;
	return bOut;
}

void ARallyPlayerController::PlayerTick(float DeltaTime)
{
	Super::PlayerTick(DeltaTime);
	URallySession* Session = URallySession::Get(this);
	URallyProfile* Profile = URallyProfile::Get(this);
	ARallyCar* Car = Session ? Session->Player() : nullptr;
	if (!Car || !Profile) return;
	const ERallyState State = Session->State();
	// Com um menu aberto, a tecla de pausa e tratada por ele.
	if (bMenu || (State != ERallyState::Racing && State != ERallyState::Countdown))
	{
		if (State == ERallyState::Menu || State == ERallyState::Finished)
		{
			Car->DriveInput = rally::DriveInput();
			Car->DriveInput.Brake = 1.f;
		}
		return;
	}
	const float Dt = FMath::Min(DeltaTime, 0.1f);

	auto Down = [this](const FKey& Pressed) { return IsInputKeyDown(Pressed); };
	auto Hit = [this](const FKey& Pressed) { return WasInputKeyJustPressed(Pressed); };
	float Want = 0.f;
	if (Down(EKeys::A) || Down(EKeys::Left)) Want -= 1.f;
	if (Down(EKeys::D) || Down(EKeys::Right)) Want += 1.f;
	const bool bGas = Down(EKeys::W) || Down(EKeys::Up), bStop = Down(EKeys::S) || Down(EKeys::Down);
	if (Down(EKeys::Z)) ThrottleLimit = FMath::Max(0.2f, ThrottleLimit - Dt * 0.6f);
	if (Down(EKeys::X)) ThrottleLimit = FMath::Min(1.f, ThrottleLimit + Dt * 0.6f);
	const float Rate = rally::Lerp(4.4f, 2.3f, Car->SpeedKmh() / 130.f) * Options.Sensitivity;
	const bool bBack = Want == 0.f || Want * KeySteer < 0.f;
	KeySteer = rally::MoveTowards(KeySteer, Want, Dt * Rate * (bBack ? 1.9f : 0.72f + 0.55f * FMath::Abs(KeySteer)));
	KeyGas = rally::MoveTowards(KeyGas, bGas ? ThrottleLimit : 0.f, Dt * (bGas ? 3.2f : 7.f));
	KeyBrake = rally::MoveTowards(KeyBrake, bStop ? 1.f : 0.f, Dt * (bStop ? 3.5f : 8.f));

	rally::DriveInput Drive;
	Drive.Steer = KeySteer;
	Drive.Throttle = KeyGas;
	Drive.Brake = KeyBrake;
	Drive.Handbrake = Down(EKeys::SpaceBar) || Down(EKeys::Gamepad_FaceButton_Bottom) ? 1.f : 0.f;

	const float Stick = Options.Stick(GetInputAnalogKeyState(EKeys::Gamepad_LeftX));
	if (FMath::Abs(Stick) > FMath::Abs(Drive.Steer)) Drive.Steer = Stick;
	Drive.Throttle = FMath::Max(Drive.Throttle, rally::ControlOptions::Trigger(GetInputAnalogKeyState(EKeys::Gamepad_RightTriggerAxis)));
	Drive.Brake = FMath::Max(Drive.Brake, rally::ControlOptions::Trigger(GetInputAnalogKeyState(EKeys::Gamepad_LeftTriggerAxis)));
	const FVector2D Right(GetInputAnalogKeyState(EKeys::Gamepad_RightX), GetInputAnalogKeyState(EKeys::Gamepad_RightY));
	bStickLook = Right.SizeSquared() > 0.0225;
	if (bStickLook) Look += Right * (160.0 * Dt);
	bFront = Down(EKeys::V) || Down(EKeys::Gamepad_RightThumbstick);

	// Teclado ou controle em uso: os botoes da tela somem ate alguem tocar nela.
	if (Want != 0.f || bGas || bStop || FMath::Abs(Stick) > 0.3f || Drive.Throttle > 0.3f) bTouching = false;
	if (Options.Steering == 2) ReadTilt();
	Pad.Step(Dt, Steering(), Options.Sensitivity, FMath::FindDeltaAngleDegrees(Profile->Data.TiltLevel(), Tilt));
	if (bTouching)
	{
		if (FMath::Abs(Pad.Steer) > FMath::Abs(Drive.Steer)) Drive.Steer = Pad.Steer;
		Drive.Throttle = FMath::Max(Drive.Throttle, Pad.Gas);
		Drive.Brake = FMath::Max(Drive.Brake, Pad.Brake);
		Drive.Handbrake = FMath::Max(Drive.Handbrake, Pad.Hand);
	}
	Car->DriveInput = Drive;
	Shake(Car->Damage().Health);

	if (Hit(EKeys::E) || Hit(EKeys::Gamepad_RightShoulder)) Car->ShiftUp();
	if (Hit(EKeys::Q) || Hit(EKeys::Gamepad_LeftShoulder)) Car->ShiftDown();
	if (Hit(EKeys::T) || Hit(EKeys::Gamepad_DPad_Up)) Session->ToggleGearbox();
	if (Hit(EKeys::C) || Hit(EKeys::Gamepad_FaceButton_Top)) Session->NextCamera();
	if (Hit(EKeys::L) || Hit(EKeys::Gamepad_DPad_Left)) Profile->Data.SetLine(Profile->Data.Line() + 1);
	if (Hit(EKeys::R) || Hit(EKeys::Gamepad_Special_Left)) Session->Respawn();
	// Por ultimo: muda o estado da corrida.
	if (Hit(EKeys::Escape) || Hit(EKeys::P) || Hit(EKeys::Android_Back) || Hit(EKeys::Gamepad_Special_Right)) TogglePause();
}

void ARallyPlayerController::Shake(float Health)
{
	const float Lost = LastHealth - Health;
	LastHealth = Health;
	// Conserto sobe a saude: so a perda treme. No celular, o aparelho vibra a partir de Android.VibrationThreshold (0,3).
	if (Options.Rumble && Lost > 0.004f) PlayDynamicForceFeedback(FMath::Clamp(0.35f + Lost * 6.f, 0.f, 1.f), 0.18f, true, true, true, true);
}
