#include "RallyCar.h"

#include "Components/BoxComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "PhysicalMaterials/PhysicalMaterial.h"
#include "RallyCarAudio.h"
#include "RallyCarEffects.h"
#include "RallyContent.h"
#include "RallyUnits.h"
#include "RallyUnreal.h"
#include "RallyWheel.h"
#include "RallyWorld.h"

namespace
{
constexpr float CarFarAway = 4500.f; // cm: dai em diante, a malha leve
/** Newtons e newton-metros para as unidades da Unreal (kg.cm/s2 e kg.cm2/s2). */
constexpr double ForceToUE = 100.0, TorqueToUE = 10000.0;
}

ARallyCar::ARallyCar()
{
	PrimaryActorTick.bCanEverTick = true;
	PrimaryActorTick.TickGroup = TG_PrePhysics;
	AutoPossessAI = EAutoPossessAI::Disabled;

	const auto Solid = [](UBoxComponent* Box)
	{
		Box->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
		Box->SetCollisionObjectType(ECC_Vehicle);
		Box->SetCollisionResponseToAllChannels(ECR_Block);
		Box->SetCollisionResponseToChannel(ECC_Camera, ECR_Ignore);
		Box->SetCollisionResponseToChannel(ECC_Visibility, ECR_Ignore);
		Box->SetNotifyRigidBodyCollision(true);
		Box->SetGenerateOverlapEvents(false);
		Box->SetCanEverAffectNavigation(false);
	};
	Chassis = CreateDefaultSubobject<UBoxComponent>(TEXT("Chassi"));
	Solid(Chassis);
	Chassis->SetSimulatePhysics(true);
	Chassis->SetUseCCD(true);
	Chassis->SetLinearDamping(0.f);
	Chassis->SetAngularDamping(0.05f);
	RootComponent = Chassis;
	Cabin = CreateDefaultSubobject<UBoxComponent>(TEXT("Cabine"));
	Solid(Cabin);
	Cabin->SetupAttachment(Chassis);

	const auto Part = [this](const TCHAR* Name, USceneComponent* Parent)
	{
		UStaticMeshComponent* C = CreateDefaultSubobject<UStaticMeshComponent>(Name);
		C->SetupAttachment(Parent);
		C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		C->SetGenerateOverlapEvents(false);
		C->SetCanEverAffectNavigation(false);
		return C;
	};
	Body = Part(TEXT("Carroceria"), Chassis);
	BodyFar = Part(TEXT("CarroceriaLonge"), Body);
	Interior = Part(TEXT("Interior"), Body);
	SteeringWheel = Part(TEXT("Volante"), Body);
	Body->SetCullDistance(CarFarAway);
	BodyFar->MinDrawDistance = CarFarAway;
	Interior->SetCastShadow(false);
	Interior->SetVisibility(false);
	SteeringWheel->SetCastShadow(false);
	SteeringWheel->SetVisibility(false);
	for (int32 I = 0; I < 4; ++I)
	{
		WheelMeshes.Add(Part(*FString::Printf(TEXT("Roda%d"), I), Body));
		WheelsFar.Add(Part(*FString::Printf(TEXT("RodaLonge%d"), I), WheelMeshes[I]));
		WheelMeshes[I]->SetCullDistance(CarFarAway);
		WheelsFar[I]->MinDrawDistance = CarFarAway;
	}

	Movement = CreateDefaultSubobject<URallyMovement>(TEXT("Movimento"));
	Movement->UpdatedComponent = Chassis;
	Audio = CreateDefaultSubobject<URallyCarAudio>(TEXT("Som"));
	Audio->SetupAttachment(Body);
	Effects = CreateDefaultSubobject<URallyCarEffects>(TEXT("Efeitos"));
	Effects->SetupAttachment(Body);
}

void ARallyCar::BeginPlay()
{
	Super::BeginPlay();
	// A batida vem da caixa que encostou, e nao sempre da raiz.
	Chassis->OnComponentHit.AddDynamic(this, &ARallyCar::HandleHit);
	Cabin->OnComponentHit.AddDynamic(this, &ARallyCar::HandleHit);
	// O atrito padrao (0,7) prenderia a lataria na mureta.
	Slippery = NewObject<UPhysicalMaterial>(this);
	Slippery->Friction = 0.2f;
	Slippery->Restitution = 0.1f;
	Slippery->bOverrideFrictionCombineMode = true;
	Slippery->FrictionCombineMode = EFrictionCombineMode::Min;
	Chassis->SetPhysMaterialOverride(Slippery);
	Cabin->SetPhysMaterialOverride(Slippery);
}

// ------------------------------------------------------------ montagem

void ARallyCar::Configure(const rally::CarSpec& InSpec, const rally::CarLook& Look, TSharedPtr<const rally::Track> InTrack, bool bPlayer)
{
	Track = InTrack;
	bIsPlayer = bPlayer;
	Control.Configure(InSpec);
	Raise = Look.Raise();
	const rally::CarSpec& S = Control.Spec();

	if (URallyContent* Content = URallyContent::Get(this))
	{
		const FString Base = TEXT("Cars/SM_") + FString(UTF8_TO_TCHAR(S.Key.c_str()));
		const auto Wear = [Content, &Base](UStaticMeshComponent* C, const TCHAR* Part)
		{
			UStaticMesh* Mesh = Content->Mesh(Base + Part);
			if (C->GetStaticMesh() == Mesh) return;
			C->EmptyOverrideMaterials(); // as do carro anterior podem estar em outra ordem
			C->SetStaticMesh(Mesh);
		};
		Wear(Body, TEXT("_Body"));
		Wear(BodyFar, TEXT("_BodyLod"));
		for (int32 I = 0; I < 4; ++I)
		{
			Wear(WheelMeshes[I], I % 2 == 0 ? TEXT("_WheelL") : TEXT("_WheelR"));
			Wear(WheelsFar[I], I % 2 == 0 ? TEXT("_WheelLLod") : TEXT("_WheelRLod"));
		}
		if (bPlayer)
		{
			Wear(Interior, TEXT("_Interior"));
			Wear(SteeringWheel, TEXT("_SteeringWheel"));
			SteeringWheel->SetRelativeLocation(RallyUnits::ToUE(S.SteeringPivot()));
		}
	}

	Shape();
	const auto& C = S.Cabin;
	const float Belt = C[6] + S.Lift, Roof = C[7] + S.Lift;
	Cabin->SetBoxExtent(FVector(FMath::Max(0.8f, C[3] - C[4] + 0.5f) * 50.f, C[5] * 105.f, FMath::Max(0.1f, Roof - Belt + 0.15f) * 50.f), false);
	Cabin->SetRelativeLocation(RallyUnits::ToUE(rally::Vec3(0.f, (Belt - 0.15f + Roof) * 0.5f, (C[3] + C[4]) * 0.5f)) - Centre);
	Body->SetRelativeLocation(-Centre);
	// Curso: parado, a mola ja esta encolhida pelo peso. O que falta para o fim e a folga para cima.
	FRallyWheelSetup Setup[4];
	for (int32 I = 0; I < 4; ++I)
	{
		const float Spring = Control.SpringRate(I), Sunk = S.Mass * 9.81f * 0.25f / Spring;
		Drop = FMath::Clamp(Sunk, 0.02f, S.Travel * 0.8f) * 100.f;
		Rise = FMath::Max(4.f, S.Travel * 100.f - Drop);
		Hubs[I] = RallyUnits::ToUE(rally::Vec3((I % 2 == 0 ? -1.f : 1.f) * S.HalfTrack, S.WheelRadius - Raise, I < 2 ? S.FrontAxle : S.RearAxle));
		Setup[I].Hub = Hubs[I] - Centre;
		Setup[I].Radius = S.WheelRadius * 100.f;
		Setup[I].Spring = Spring;
		Setup[I].Damper = Control.DamperRate(I);
		Setup[I].Raise = Rise;
		Setup[I].Drop = Drop;
		WheelDrop[I] = 0.f;
	}

	// Resistencia a girar: a das duas caixas inteiras, vezes o temperamento do carro. Nao muda com os amassados.
	const float Long = (S.NoseZ() - S.TailZ()) * 0.95f, Wide = S.HalfTrack * 2.05f, Low = FMath::Max(0.3f, C[6] - 0.44f), High = C[7] - C[6] + 0.15f;
	const float Deep = FMath::Max(0.8f, C[3] - C[4] + 0.5f), Cab = C[5] * 2.1f;
	const float V1 = Long * Wide * Low, V2 = Deep * Cab * High, M1 = S.Mass * V1 / FMath::Max(0.01f, V1 + V2), M2 = S.Mass - M1;
	const float Y1 = 0.36f + Low * 0.5f - S.MassHeight, Y2 = C[6] + High * 0.5f - S.MassHeight;
	const float Pitch = M1 * ((Long * Long + Low * Low) / 12.f + Y1 * Y1) + M2 * ((Deep * Deep + High * High) / 12.f + Y2 * Y2);
	const float Yaw = (M1 * (Long * Long + Wide * Wide) + M2 * (Deep * Deep + Cab * Cab)) / 12.f * S.Way.Inertia;
	const float Roll = M1 * ((Wide * Wide + Low * Low) / 12.f + Y1 * Y1) + M2 * ((Cab * Cab + High * High) / 12.f + Y2 * Y2);
	const rally::Vec3 Heavy(0.f, S.MassHeight, (S.FrontAxle + S.RearAxle) * 0.5f + S.Way.Balance);
	Movement->Rebuild(S.Mass, RallyUnits::ToUE(Heavy) - Centre, FVector(Roll, Pitch, Yaw), Setup, Cabin);

	Audio->Configure(S, bPlayer);
	Effects->Dress(S, Look);
}

void ARallyCar::ApplyLook(const rally::CarLook& Look)
{
	Effects->Dress(Control.Spec(), Look);
	// A altura muda o curso das rodas: remonta.
	if (!FMath::IsNearlyEqual(Look.Raise(), Raise)) Configure(rally::CarSpec(Control.Spec()), Look, Track, bIsPlayer);
}

void ARallyCar::Shape()
{
	const rally::CarSpec& S = Control.Spec();
	const float Front = Control.Hurt.CrushFront, Rear = Control.Hurt.CrushRear;
	const float Low = 0.36f + S.Lift, Belt = S.Cabin[6] + S.Lift, Nose = S.NoseZ(), Tail = S.TailZ();
	const FVector Half(FMath::Max(0.5f, (Nose - Tail) * 0.95f - Front - Rear) * 50.f, (S.Open ? 1.3f : S.HalfTrack * 2.05f) * 50.f, FMath::Max(0.1f, Belt - 0.08f - Low) * 50.f);
	// O centro fica o da fabrica: mudar a origem do ator no meio da corrida daria um tranco. Por isso a caixa so encurta.
	if (Front + Rear <= 0.f) Centre = RallyUnits::ToUE(rally::Vec3(0.f, (Low + Belt - 0.08f) * 0.5f, (Nose + Tail) * 0.5f));
	Chassis->SetBoxExtent(Half, false);
}

void ARallyCar::SetCockpitView(bool bIn)
{
	bInside = bIn;
	Interior->SetVisibility(bIn);
	SteeringWheel->SetVisibility(bIn);
	Audio->SetInside(bIn);
}

FVector ARallyCar::FromCar(const rally::Vec3& P) const { return GetActorTransform().TransformPosition(RallyUnits::ToUE(P) - Centre); }
FVector ARallyCar::DriverEye() const { return RallyUnits::ToUE(Control.Spec().DriverEye()) - Centre; }
FVector ARallyCar::BonnetEye() const { return RallyUnits::ToUE(Control.Spec().BonnetEye()) - Centre; }

// ------------------------------------------------------------ lugar

void ARallyCar::Place(float At, float Side)
{
	if (!Track) return;
	const rally::Sample A = Track->At(At - 1.3f), B = Track->At(At + 1.3f), S = Track->At(At);
	const FQuat Turn = FRotationMatrix::MakeFromXZ(RallyUnits::DirToUE(B.Position - A.Position), FVector::UpVector).ToQuat();
	Settle(RallyUnits::ToUE(S.Position + S.Right * Track->OutMetres(Side)), Turn);
	Distance = rally::Repeat(At, Track->Length());
	Lateral = Side;
}

void ARallyCar::PlaceFree(const FTransform& Where)
{
	Settle(Where.GetLocation(), Where.GetRotation());
	float Height = 0.f;
	const rally::Vec3 P = RallyUnits::FromUE(Where.GetLocation());
	if (Track) Track->Project(P.x, P.z, Distance, Lateral, Height);
}

void ARallyCar::Settle(const FVector& Ground, const FQuat& Turn)
{
	// A malha da estrada tem calombos que a linha do tracado nao tem: confere o chao de verdade.
	FVector Floor = Ground;
	FHitResult Hit;
	FCollisionQueryParams Params(SCENE_QUERY_STAT(RallyPlace), false, this);
	if (GetWorld()->LineTraceSingleByObjectType(Hit, Ground + FVector(0.0, 0.0, 200.0), Ground - FVector(0.0, 0.0, 200.0), FCollisionObjectQueryParams(ECC_WorldStatic), Params)) Floor.Z = Hit.ImpactPoint.Z;
	const FVector At = Floor + FVector(0.0, 0.0, (0.18 + Raise) * 100.0) + Turn.RotateVector(Centre);
	SetActorLocationAndRotation(At, Turn, false, nullptr, ETeleportType::ResetPhysics);
	Mend();
	Chassis->SetPhysicsLinearVelocity(FVector::ZeroVector);
	Chassis->SetPhysicsAngularVelocityInRadians(FVector::ZeroVector);
	VelocityBefore = FVector::ZeroVector;
}

void ARallyCar::Mend()
{
	const bool bDented = Control.Hurt.CrushFront + Control.Hurt.CrushRear > 0.f;
	Control.Mend();
	if (bDented) Shape();
	for (int32 I = 0; I < 4; ++I)
	{
		WheelMeshes[I]->SetVisibility(true, true);
		WheelStates[I] = FRallyWheelState();
	}
	Touching.Reset();
	Scraped = 0.0;
	bBelly = false;
	Effects->Clear();
}

void ARallyCar::Roll(float Speed)
{
	VelocityBefore = GetActorForwardVector() * (Speed * 100.f);
	Chassis->SetPhysicsLinearVelocity(VelocityBefore);
}

void ARallyCar::SetGhost(bool bOn)
{
	const ECollisionResponse Answer = bOn ? ECR_Ignore : ECR_Block;
	Chassis->SetCollisionResponseToChannel(ECC_Vehicle, Answer);
	Cabin->SetCollisionResponseToChannel(ECC_Vehicle, Answer);
}

// Como no original, subir ou descer a marcha no cambio automatico nao faz nada.
void ARallyCar::ShiftUp() { if (bManual) Control.Motor.ShiftUp(); }
void ARallyCar::ShiftDown() { if (bManual) Control.Motor.ShiftDown(); }

// ------------------------------------------------------------ cada quadro

void ARallyCar::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);
	if (!Track || DeltaSeconds <= 0.f || IsHidden() || !Chassis->IsSimulatingPhysics()) return;
	Simulate(FMath::Min(DeltaSeconds, 0.05f));
	ShowWheels(DeltaSeconds);
	if (bInside)
	{
		const rally::CarSpec& S = Control.Spec();
		Effects->SetGauges(Rpm() / FMath::Max(1.f, S.Redline), SpeedKmh() / FMath::Max(1.f, S.TopSpeedKmh()));
		SteeringWheel->SetRelativeRotation(FQuat(FVector::YAxisVector, FMath::DegreesToRadians(18.0)) * FQuat(FVector::XAxisVector, FMath::DegreesToRadians(-SteerAngle() * 5.0)));
	}
}

void ARallyCar::Simulate(float Dt)
{
	const FTransform& Where = Chassis->GetComponentTransform();
	const FVector Ahead = Where.GetUnitAxis(EAxis::X), Aside = Where.GetUnitAxis(EAxis::Y), Up = Where.GetUnitAxis(EAxis::Z);
	const rally::CarSpec& S = Control.Spec();
	VelocityBefore = Chassis->GetPhysicsLinearVelocity();

	rally::CarInput In;
	In.Position = RallyUnits::FromUE(FromCar(rally::Vec3()));
	In.Velocity = RallyUnits::FromUE(VelocityBefore);
	In.Spin = RallyUnits::DirFromUE(Chassis->GetPhysicsAngularVelocityInRadians());
	In.Forward = RallyUnits::DirFromUE(Ahead);
	In.Right = RallyUnits::DirFromUE(Aside);
	In.Up = RallyUnits::DirFromUE(Up);
	In.Engaged = bEngaged;
	In.Rain = Rain;
	In.Draft = Draft;
	In.Belly = bBelly;
	In.Driver = bAutopilot ? AutoInput : DriveInput;
	bBelly = false;
	float Height = 0.f;
	Track->Project(In.Position.x, In.Position.z, Distance, Lateral, Height);
	In.RoadRight = Track->At(Distance).Right;
	In.RoadLateral = Lateral;

	FVector Touch[4];
	int32 Touches = 0;
	const bool bReady = Movement->Wheels.Num() == 4;
	for (int32 I = 0; I < 4; ++I)
	{
		In.Hubs[I] = RallyUnits::FromUE(FromCar(rally::Vec3((I % 2 == 0 ? -1.f : 1.f) * S.HalfTrack, S.WheelRadius + S.Travel * 0.5f - Raise, I < 2 ? S.FrontAxle : S.RearAxle)));
		rally::WheelInput& W = In.Wheels[I];
		FRallyWheelState& Seen = WheelStates[I];
		Seen.bGrounded = false;
		Seen.Compression = 0.f;
		if (!bReady) continue;
		const FWheelStatus& State = Movement->GetWheelState(I);
		W.Omega = Movement->WheelSpin(I);
		W.Extension = 1.f;
		W.Point = RallyUnits::FromUE(Where.TransformPosition(Hubs[I] - Centre));
		W.Velocity = RallyUnits::FromUE(Chassis->GetPhysicsLinearVelocityAtPoint(RallyUnits::ToUE(W.Point)));
		if (!State.bIsValid || !State.bInContact) continue;
		W.Grounded = true;
		W.Point = RallyUnits::FromUE(State.ContactPoint);
		W.Velocity = RallyUnits::FromUE(Chassis->GetPhysicsLinearVelocityAtPoint(State.ContactPoint));
		W.SpringForce = State.SpringForce / static_cast<float>(ForceToUE);
		W.Extension = FMath::Clamp(State.NormalizedSuspensionLength, 0.f, 1.f);
		float Along = 0.f, Out = 0.f;
		Track->Project(W.Point.x, W.Point.z, Along, Out, Height);
		W.Ground = Track->SurfaceAt(Along, Out, W.Point.x, W.Point.z);
		Seen.bGrounded = true;
		Seen.Point = State.ContactPoint;
		Seen.Compression = 1.f - W.Extension;
		Seen.Surface = W.Ground;
		Touch[Touches++] = State.ContactPoint;
	}
	// O Chaos nao devolve a inclinacao do chao: tres contatos bastam para ela.
	FVector Normal = FVector::UpVector;
	if (Touches >= 3)
	{
		Normal = FVector::CrossProduct(Touch[1] - Touch[0], Touch[2] - Touch[0]).GetSafeNormal(UE_SMALL_NUMBER, FVector::UpVector);
		if (Normal.Z < 0.0) Normal = -Normal;
	}
	for (int32 I = 0; I < 4; ++I)
	{
		In.Wheels[I].Normal = RallyUnits::DirFromUE(Normal);
		WheelStates[I].Normal = Normal;
	}

	Control.Motor.Mode = bManual ? rally::GearboxMode::Manual : rally::GearboxMode::Automatic;
	const float OldSteer[2] = {Steered[0], Steered[1]};
	const rally::CarOutput Out = Control.Step(Dt, In);
	Steered[0] = Out.Steer[0];
	Steered[1] = Out.Steer[1];

	FRallyWheelCommand Orders[4];
	for (int32 I = 0; I < 4; ++I)
	{
		const rally::TyreGrip& G = Out.Grip[I];
		const rally::WheelInput& W = In.Wheels[I];
		FRallyWheelCommand& O = Orders[I];
		WheelStates[I].Slide = Out.Wheels[I].Slide;
		WheelStates[I].Skid = Out.Wheels[I].Skid;
		WheelStates[I].Load = Out.Wheels[I].Load;
		O.Drive = Out.Drive[I];
		O.Brake = Out.Brake[I];
		O.Steer = I < 2 ? Out.Steer[I] : 0.f;
		O.Radius = Control.WheelRadius(I) * 100.f;
		// O pneu do Chaos tem uma aderencia so para os dois sentidos: vale a do sentido em que a roda escorrega.
		const float Angle = I < 2 ? FMath::DegreesToRadians(OldSteer[I]) : 0.f, Cos = FMath::Cos(Angle), Sin = FMath::Sin(Angle);
		const float Run = rally::Dot(W.Velocity, In.Forward * Cos + In.Right * Sin), Across = rally::Dot(W.Velocity, In.Right * Cos - In.Forward * Sin), Base = FMath::Max(3.f, FMath::Abs(Run));
		const float A = (W.Omega * Control.WheelRadius(I) - Run) / (Base * G.PeakAlong), B = Across / (Base * G.PeakSide), Both = A * A + B * B;
		const float ToSide = Both > 0.0001f ? B * B / Both : 0.5f;
		O.Grip = FMath::Sqrt(FMath::Lerp(G.Along * G.Along, G.Across * G.Across, ToSide));
		O.Slide = FMath::Lerp(1.f, FMath::Lerp(G.SlideAlong, G.SlideSide, ToSide), Out.Wheels[I].Skid);
		// Inclinacao da curva do pneu: 1,5 vez a reta ate o pico, que e por onde a curva original passa antes de dobrar.
		O.Stiffness = FMath::Max(W.SpringForce, S.Mass * 0.5f) * G.Across * 1.5f / G.PeakSide;
	}
	Movement->Command(Orders);

	Chassis->AddForce(RallyUnits::DirToUE(Out.Force) * ForceToUE);
	Chassis->AddTorqueInRadians(RallyUnits::DirToUE(Out.Torque) * TorqueToUE);
	for (const rally::CarOutput::Push& P : Out.Pushes) Chassis->AddForceAtLocation(RallyUnits::DirToUE(P.Force) * ForceToUE, RallyUnits::ToUE(P.Point));
}

void ARallyCar::ShowWheels(float Dt)
{
	const float Soft = 1.f - FMath::Exp(-30.f * Dt);
	for (int32 I = 0; I < 4; ++I)
	{
		FRallyWheelState& W = WheelStates[I];
		const rally::TyreState Tyre = Control.Hurt.Tyre(I);
		if (Tyre == rally::TyreState::Lost) { WheelMeshes[I]->SetVisibility(false, true); continue; }
		W.SpinDegrees = FMath::Fmod(W.SpinDegrees + FMath::RadiansToDegrees(Movement->WheelSpin(I)) * Dt, 360.f);
		// Comprimida, a roda sobe ate Rise; solta, desce ate Drop.
		WheelDrop[I] = FMath::Lerp(WheelDrop[I], W.Compression * (Rise + Drop) - Drop, Soft);
		const bool bFlat = Tyre == rally::TyreState::Burst, bLeft = I % 2 == 0;
		const float Lean = Control.Hurt.BendDegrees(I) + (bFlat ? 4.f * FMath::Sin(FMath::DegreesToRadians(W.SpinDegrees)) : 0.f), Turn = I < 2 ? Steered[I] : 0.f;
		const FQuat Q = FQuat(FVector::ZAxisVector, FMath::DegreesToRadians(Turn + Lean * (bLeft ? -0.4f : 0.4f))) * FQuat(FVector::XAxisVector, FMath::DegreesToRadians(Lean * (bLeft ? 1.f : -1.f)))
			* FQuat(FVector::YAxisVector, FMath::DegreesToRadians(W.SpinDegrees));
		WheelMeshes[I]->SetRelativeTransform(FTransform(Q, Hubs[I] + FVector(0.0, 0.0, WheelDrop[I]), bFlat ? FVector(0.92, 1.14, 0.92) : FVector::OneVector));
	}
}

// ------------------------------------------------------------ batidas

void ARallyCar::HandleHit(UPrimitiveComponent* HitComponent, AActor* Other, UPrimitiveComponent* OtherComponent, FVector NormalImpulse, const FHitResult& Hit)
{
	if (!Track || IsHidden() || Other == this) return;
	const double Now = GetWorld()->GetTimeSeconds();
	const rally::CarSpec& S = Control.Spec();
	const ARallyCar* Rival = Cast<ARallyCar>(Other);
	const FVector Pass = VelocityBefore - (Rival ? Rival->VelocityBefore : FVector::ZeroVector);
	const float Rub = static_cast<float>(Pass.Size()) * 0.01f, Change = static_cast<float>(NormalImpulse.Size()) / FMath::Max(1.f, S.Mass) * 0.01f;
	FVector Into = Hit.ImpactNormal;
	if (FVector::DotProduct(Into, Chassis->GetCenterOfMass() - Hit.ImpactPoint) < 0.0) Into = -Into;

	// O aviso se repete enquanto os dois estao encostados; batida mesmo e so a primeira.
	const double* Last = Touching.Find(OtherComponent);
	const bool bFresh = !Last || Now - *Last > 0.15;
	Touching.Add(OtherComponent, Now);
	if (Touching.Num() > 32) for (auto It = Touching.CreateIterator(); It; ++It) if (Now - It->Value > 1.0) It.RemoveCurrent();

	if (!Rival && Scenery.IsValid())
	{
		FHitResult Facing = Hit;
		Facing.ImpactNormal = Facing.Normal = Into;
		const float Lost = Scenery->TryBreak(Facing, VelocityBefore, S.Mass);
		if (Lost >= 0.f)
		{
			// Cedeu: a fisica ja parou o carro como se fosse firme. Devolve a velocidade, menos o que quebrar custou.
			const float Speed = static_cast<float>(VelocityBefore.Size()) * 0.01f;
			if (Lost > 0.f || bFresh) Chassis->SetPhysicsLinearVelocity(VelocityBefore * (Speed > 0.1f ? FMath::Clamp(1.f - Lost / Speed, 0.f, 1.f) : 1.f));
			if (Lost > 0.f)
			{
				OnImpact.Broadcast(Lost, Hit.ImpactPoint);
				Audio->Crash(Hit.ImpactPoint, Lost, true);
				Dent(Hit.ImpactPoint, Into, Lost);
			}
			return;
		}
	}
	// Assoalho apoiado com as rodas no ar: o CarControl alivia o peso para ele escorregar para fora.
	if (Into.Z > 0.6 && GetActorUpVector().Z > 0.6 && bEngaged && Rub < 2.f) bBelly = true;
	if (bFresh && Rub > 1.2f)
	{
		OnImpact.Broadcast(Rub, Hit.ImpactPoint);
		Audio->Crash(Hit.ImpactPoint, FMath::Max(Change, 0.3f), false);
	}
	if (Change >= rally::Damage::Scratch && (bFresh || Change > 3.f)) Dent(Hit.ImpactPoint, Into, Change);
	else if (!bFresh && Rub > 5.f && Now >= Scraped)
	{
		// Raspar na mureta vai achatando a lateral, sem estragar a mecanica.
		Scraped = Now + (bIsPlayer ? 0.5 : 1.6);
		Dent(Hit.ImpactPoint, Into, 1.1f);
	}
}

void ARallyCar::Dent(const FVector& Point, FVector Into, float Change)
{
	const FTransform& Where = GetActorTransform();
	const float Short = Control.Hurt.CrushFront + Control.Hurt.CrushRear;
	bool bExploded = false;
	Control.Hurt.Fragile = bIsPlayer ? 1.f : 0.5f;
	if (!Control.Hurt.Hit(Control.Spec(), RallyUnits::FromUE(Where.InverseTransformPosition(Point) + Centre), RallyUnits::DirFromUE(Where.InverseTransformVectorNoScale(Into)), Change, &bExploded)) return;
	if (Control.Hurt.CrushFront + Control.Hurt.CrushRear > Short + 0.03f) Shape();
	OnCrash.Broadcast(Point, Into, Change);
	if (bExploded) OnExplode.Broadcast(this);
}

void ARallyCar::Shove(const FVector& Change)
{
	Chassis->SetPhysicsLinearVelocity(Change * 100.0, true);
	const FVector Way = Change.GetSafeNormal();
	Dent(Chassis->GetCenterOfMass() - Way * 120.0, Way, static_cast<float>(Change.Size()));
}
