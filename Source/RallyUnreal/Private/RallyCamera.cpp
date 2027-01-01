#include "RallyCamera.h"

#include "Camera/CameraComponent.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
#include "Kismet/GameplayStatics.h"
#include "RallyCar.h"
#include "RallyPlayerController.h"

namespace
{
constexpr float LookHold = 2.5f; // segundos ate a camera voltar sozinha para tras
float CamEase(float Rate, float Dt) { return 1.f - FMath::Exp(-Rate * Dt); }
FVector CamBlend(const FVector& A, const FVector& B, float T) { return FVector::SlerpNormals(A.GetSafeNormal(), B.GetSafeNormal(), double(T)); }
/** Perlin da Unreal vai de -1 a 1; o do original, de 0 a 1. */
float CamNoise(float X, float Y) { return FMath::PerlinNoise2D(FVector2D(X, Y)) * 0.5f; }
}

ARallyCamera::ARallyCamera(const FObjectInitializer& Init) : Super(Init)
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.TickGroup = TG_PostPhysics; // depois que o corpo do carro andou
	UCameraComponent* Lens = GetCameraComponent();
	Lens->SetConstraintAspectRatio(false);
	// SetFieldOfView recebe o angulo horizontal: sem isto, a janela poderia trocar o eixo que vale.
	Lens->bOverrideAspectRatioAxisConstraint = true;
	Lens->SetAspectRatioAxisConstraint(AspectRatio_MaintainXFOV);
}

void ARallyCamera::EndPlay(const EEndPlayReason::Type Reason)
{
	if (Car) Car->OnImpact.Remove(ImpactHandle);
	Super::EndPlay(Reason);
}

void ARallyCamera::Follow(ARallyCar* Target)
{
	if (Car == Target) return;
	if (Car) { Car->OnImpact.Remove(ImpactHandle); RemoveTickPrerequisiteActor(Car); }
	Car = Target;
	if (Car)
	{
		ImpactHandle = Car->OnImpact.AddUObject(this, &ARallyCamera::Impact);
		AddTickPrerequisiteActor(Car);
	}
	Snap();
}

void ARallyCamera::Impact(float Speed, const FVector&) { Bump = FMath::Max(Bump, FMath::Clamp(Speed / 14.f, 0.f, 1.f)); }

void ARallyCamera::SetView(int32 Which)
{
	Current = static_cast<ERallyView>(FMath::Clamp(Which, 0, 3));
	Snap();
}

void ARallyCamera::Next()
{
	SetView(static_cast<int32>(Current == ERallyView::Chase ? ERallyView::Far : Current == ERallyView::Far ? ERallyView::Bonnet : Current == ERallyView::Bonnet ? ERallyView::Interior : ERallyView::Chase));
}

void ARallyCamera::Snap()
{
	if (!Car) return;
	const FVector F = Car->GetActorForwardVector();
	Heading = Aim = F.GetSafeNormal2D(UE_SMALL_NUMBER, FVector::ForwardVector);
	RideHeight = Car->FromCar(rally::Vec3()).Z;
	Climb = 0.0;
	Pace = Car->SpeedKmh();
	Reach = (Current == ERallyView::Far ? 7.9f : 5.2f) + 0.4f;
	Level = Car->GetActorUpVector();
	Nod = F.Z;
	Bump = Yaw = Pitch = 0.f;
	Rest = LookHold;
	bCentering = false;
	Car->SetCockpitView(Current == ERallyView::Interior && !bOrbit);
}

/** Do dedo, a camera fica onde foi deixada ate dois toques; do analogico, andando, volta sozinha. */
void ARallyCamera::Look(float Dt)
{
	ARallyPlayerController* Player = Cast<ARallyPlayerController>(UGameplayStatics::GetPlayerController(this, 0));
	if (!Player) return;
	const FVector2D Move = Player->TakeLook();
	if (Player->TakeRecenter()) bCentering = true;
	if (Player->IsFrontView())
	{
		bCentering = false;
		Yaw += FMath::FindDeltaAngleDegrees(Yaw, 180.f) * CamEase(12.f, Dt);
		Pitch = FMath::Lerp(Pitch, 0.f, CamEase(12.f, Dt));
		Rest = LookHold - 0.2f;
		return;
	}
	const bool bMoved = !Move.IsNearlyZero();
	if (bMoved)
	{
		Rest = 0.f;
		bCentering = false;
		Yaw = FRotator::NormalizeAxis(Yaw + static_cast<float>(Move.X));
		Pitch = FMath::Clamp(Pitch - static_cast<float>(Move.Y) * 0.5f, -22.f, 50.f);
	}
	else Rest += Dt;
	if (!Outside()) Yaw = FMath::Clamp(Yaw, -140.f, 140.f);
	if (bMoved || !(bCentering || (!Player->IsLooking() && Rest > LookHold && Car->SpeedKmh() > 8.f && !Car->Damage().Wrecked))) return;
	const float K = CamEase(bCentering ? 9.f : 4.f, Dt);
	Yaw = FMath::Abs(Yaw) < 0.1f ? 0.f : FMath::Lerp(Yaw, 0.f, K);
	Pitch = FMath::Abs(Pitch) < 0.1f ? 0.f : FMath::Lerp(Pitch, 0.f, K);
	if (Yaw == 0.f && Pitch == 0.f) bCentering = false;
}

/** Altura do carro sem os pulinhos da suspensao. Acompanha ladeiras sem atraso, porque tambem aprende a velocidade de subida. */
double ARallyCamera::Ride(double Height, float Dt)
{
	constexpr double Quick = 6.0;
	RideHeight += Climb * Dt;
	const double Miss = Height - RideHeight;
	RideHeight += Miss * (1.0 - FMath::Exp(-2.0 * Quick * Dt));
	Climb += Miss * Quick * Quick * Dt;
	RideHeight = FMath::Clamp(RideHeight, Height - 50.0, Height + 50.0);
	return RideHeight;
}

double ARallyCamera::Floor(const FVector& At) const
{
	FHitResult Hit;
	const FCollisionQueryParams Params(SCENE_QUERY_STAT(RallyCameraFloor), false, this);
	return GetWorld()->LineTraceSingleByObjectType(Hit, At + FVector(0.0, 0.0, 400.0), At - FVector(0.0, 0.0, 400.0), FCollisionObjectQueryParams(ECC_WorldStatic), Params) ? Hit.ImpactPoint.Z : -UE_BIG_NUMBER;
}

float ARallyCamera::Aspect() const
{
	int32 X = 0, Y = 0;
	if (const APlayerController* Player = UGameplayStatics::GetPlayerController(this, 0)) Player->GetViewportSize(X, Y);
	return X > 0 && Y > 0 ? static_cast<float>(X) / static_cast<float>(Y) : 1.7778f;
}

void ARallyCamera::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);
	if (!Car || DeltaSeconds <= 0.f) return;
	const float Dt = FMath::Min(DeltaSeconds, 0.1f), Wide = Aspect(), Time = static_cast<float>(FMath::Fmod(GetWorld()->GetTimeSeconds(), 1000.0));
	const rally::CarSpec& Spec = Car->Spec();
	const FQuat Pose = Car->GetActorQuat();
	const FVector Front = Pose.GetAxisX(), Top = Pose.GetAxisZ(), Speed = Car->GetVelocity();
	FVector At = Car->FromCar(rally::Vec3());
	float Fov = 58.f;

	// So as pancadas e as quedas balancam a camera.
	Bump = FMath::Max(0.f, Bump - Dt * 2.2f);
	if (Car->GroundedWheels() > 0 && Speed.Z - LastVertical > 300.0) Bump = FMath::Max(Bump, 0.35f);
	LastVertical = Speed.Z;
	const float Strength = Bump * (Outside() ? 7.f : 10.f), Beat = Time * (Outside() ? 11.f : 23.f); // cm
	const FVector Shake(0.0, CamNoise(Beat, 0.37f) * Strength, CamNoise(0.37f, Beat) * Strength);

	if (!bOrbit) Look(Dt);
	Pace = FMath::Lerp(Pace, Car->SpeedKmh(), CamEase(6.f, Dt));
	const float Rush = FMath::Clamp(Pace / 190.f, 0.f, 1.f);
	FVector Place;
	FQuat Gaze;
	if (bOrbit)
	{
		if (Spin != 0.f) Tail = 0.f;
		Tail = FMath::Max(0.f, Tail - Dt);
		if (Tail > 0.f) OrbitAngle += FMath::FindDeltaAngleDegrees(OrbitAngle, static_cast<float>(Car->GetActorRotation().Yaw) + 212.f) * CamEase(5.f, Dt);
		else OrbitAngle += Spin == 0.f ? Dt * 9.f : Spin;
		OrbitAngle = FRotator::NormalizeAxis(OrbitAngle);
		Spin = 0.f;
		const FVector Middle = At + FVector(0.0, 0.0, 75.0);
		Place = Middle + FRotator(0.0, OrbitAngle, 0.0).RotateVector(FVector((5.6 + (Spec.NoseZ() - Spec.TailZ()) * 0.2) * 100.0, 0.0, 75.0));
		Place.Z = FMath::Max(Place.Z, Floor(Place) + 50.0);
		Fov = 42.f;
		const float Half = FMath::RadiansToDegrees(FMath::Atan(FMath::Tan(FMath::DegreesToRadians(Fov * 0.5f)) * Wide));
		Gaze = FQuat(FVector::ZAxisVector, FMath::DegreesToRadians(-Half * Shift)) * FRotationMatrix::MakeFromXZ(Middle - Place, FVector::UpVector).ToQuat();
	}
	else if (Outside())
	{
		const bool bFar = Current == ERallyView::Far;
		// Segue a direcao do movimento: no drift da para ver o carro de lado.
		const FVector Flat = Front.GetSafeNormal2D(UE_SMALL_NUMBER, Heading), Going(Speed.X, Speed.Y, 0.0);
		const FVector Want = Going.Size() > 400.0 && Car->GetForwardSpeed() > 0.f ? CamBlend(Flat, Going, 0.45f) : Flat;
		const float Soft = CamEase(13.f, Dt);
		Aim = CamBlend(Aim, Want, Soft);
		Heading = CamBlend(Heading, Aim, Soft);
		At.Z = Ride(At.Z, Dt);
		Reach = FMath::Lerp(Reach, (bFar ? 7.9f : 5.2f) + FMath::Max(0.f, -2.08f - Spec.TailZ()) + Pace * 0.0075f, CamEase(3.f, Dt));
		float High = (bFar ? 3.35f : 2.5f) + (Spec.Cabin[7] + Spec.Lift - 1.425f) * 0.8f, Back = Reach;
		FVector Side = Heading;
		// Girada, a camera passa a olhar para o carro, e nao para a estrada na frente dele.
		const float Turned = FMath::Clamp(FMath::Abs(Yaw) / 45.f + FMath::Abs(Pitch) / 25.f, 0.f, 1.f);
		if (Turned > 0.f)
		{
			Side = Heading.RotateAngleAxis(Yaw, FVector::UpVector);
			const float Radius = FMath::Sqrt(Back * Back + High * High), Angle = FMath::DegreesToRadians(FMath::Clamp(FMath::RadiansToDegrees(FMath::Atan2(High, Back)) + Pitch, 3.f, 74.f));
			Back = FMath::Cos(Angle) * Radius;
			High = FMath::Sin(Angle) * Radius;
		}
		Place = At - Side * (Back * 100.0) + FVector(0.0, 0.0, High * 100.0);
		Place.Z = FMath::Max(Place.Z, Floor(Place) + 80.0);
		const FVector To = At + FVector(0.0, 0.0, 100.0 - 25.0 * Turned) + Side * (500.0 * (1.0 - Turned)) - Place;
		Gaze = FRotationMatrix::MakeFromXZ(To, FVector::UpVector).ToQuat();
		Place += Shake;
		Fov = (bFar ? 54.f : 58.f) + FMath::Clamp(Pace / 170.f, 0.f, 1.f) * (bFar ? 12.f : 16.f) + Car->Draft * 4.f;
	}
	else
	{
		const bool bBonnet = Current == ERallyView::Bonnet;
		// Olha um pouco para dentro da curva, como um piloto.
		const float Curve = FMath::Clamp(Car->SteerAngle() * 0.22f, -7.f, 7.f), Neck = CamEase(bBonnet ? 9.f : 14.f, Dt);
		// O pescoco amortece: a cabeca acompanha ladeiras e curvas, mas nao cada buraco que a suspensao sente.
		Level = CamBlend(Level, Top, Neck);
		Nod = FMath::Lerp(Nod, Front.Z, static_cast<double>(Neck));
		FQuat Head = FVector::DotProduct(Level, Top) > 0.5 ? FRotationMatrix::MakeFromXZ(FVector(Front.X, Front.Y, Nod), Level).ToQuat() : Pose; // capotando, vai junto
		// De dentro, o painel esta a um palmo do rosto: meio caminho entre o carro e o horizonte, para nenhum dos dois sacudir.
		if (!bBonnet) Head = FQuat::Slerp(Pose, Head, 0.5);
		Gaze = Head * FQuat(FVector::ZAxisVector, FMath::DegreesToRadians(Curve + Yaw)) * FQuat(FVector::YAxisVector, FMath::DegreesToRadians((bBonnet ? 4.f : 3.f) + Pitch * 0.6f));
		Place = Car->GetActorTransform().TransformPosition(bBonnet ? Car->BonnetEye() : Car->DriverEye()) + Pose.RotateVector(Shake * 0.5);
		Fov = (bBonnet ? 66.f : 64.f) + Rush * (bBonnet ? 11.f : 8.f) + Car->Draft * 2.f;
	}
	SetActorLocationAndRotation(Place, Gaze);
	// O original fala do angulo vertical; telas mais estreitas que 16:9 abrem um pouco.
	const float Tall = FMath::Min(Fov * FMath::Clamp(1.7778f / FMath::Max(Wide, 0.6f), 1.f, 1.5f), 95.f);
	GetCameraComponent()->SetFieldOfView(FMath::RadiansToDegrees(2.f * FMath::Atan(FMath::Tan(FMath::DegreesToRadians(Tall * 0.5f)) * Wide)));
}
