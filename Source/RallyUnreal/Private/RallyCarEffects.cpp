#include "RallyCarEffects.h"

#include "Camera/PlayerCameraManager.h"
#include "Components/InstancedStaticMeshComponent.h"
#include "Components/SpotLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/StaticMesh.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "GameFramework/PlayerController.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Rally/Quality.h"
#include "RallyCar.h"
#include "RallyContent.h"
#include "RallyGraphics.h"
#include "RallyUnits.h"
#include "RallyWorld.h"
#include "UObject/ConstructorHelpers.h"

namespace
{
constexpr int32 MarkCount = 420;     // trechos de rastro guardados por carro
constexpr float MarkStep = 45.f;     // cm entre um trecho e o outro
constexpr float FarAway = 9000.f;    // alem daqui so a fumaca do proprio jogador

// Desenhos de M_Particula.
constexpr float CloudKind = 0.f, FireKind = 4.f;

FLinearColor LookLinear(const rally::Vec3& C) { return FLinearColor(FMath::Pow(FMath::Max(C.x, 0.f), 2.2f), FMath::Pow(FMath::Max(C.y, 0.f), 2.2f), FMath::Pow(FMath::Max(C.z, 0.f), 2.2f), 1.f); }
FLinearColor LookLinear(const rally::Rgb& C) { return LookLinear(rally::Vec3(C.r, C.g, C.b)); }
FLinearColor Four(float X, float Y, float Z, float W) { return FLinearColor(X, Y, Z, W); }
FLinearColor Blend(const FLinearColor& A, const FLinearColor& B, float T) { return A + (B - A) * T; }

bool OneOf(const std::string& Key, std::initializer_list<const char*> List)
{
	for (const char* K : List) if (Key == K) return true;
	return false;
}

/** Feitio da carroceria, que cars.json nao traz (Fleet.cs do original). */
struct FShape
{
	explicit FShape(const rally::CarSpec& S)
		: bBed(OneOf(S.Key, {"carregatudo", "bichao"}))
		, bBoxy(bBed || OneOf(S.Key, {"familia", "madame", "touroalto", "quadradao", "cabrito"}))
		, bFourDoors(bBoxy || OneOf(S.Key, {"compacto", "sedanovo", "noturno", "patraofino", "hatchveloz"}))
		, bRound(S.Key == "classico") {}
	bool bBed, bBoxy, bFourDoors, bRound;
};
}

URallyCarEffects::URallyCarEffects()
{
	PrimaryComponentTick.bCanEverTick = true;
	PrimaryComponentTick.TickGroup = TG_PostPhysics;
	// Presa aqui para o empacotador levar a malha da engine.
	static ConstructorHelpers::FObjectFinder<UStaticMesh> Quad(TEXT("/Engine/BasicShapes/Plane.Plane"));
}

ARallyCar* URallyCarEffects::Car() const { return Cast<ARallyCar>(GetOwner()); }

void URallyCarEffects::BeginPlay()
{
	Super::BeginPlay();
	AActor* Owner = GetOwner();
	UStaticMesh* Quad = LoadObject<UStaticMesh>(nullptr, TEXT("/Engine/BasicShapes/Plane.Plane"));
	URallyContent* Content = URallyContent::Get(this);
	const auto Make = [&](const TCHAR* Material, int32 Floats)
	{
		UInstancedStaticMeshComponent* C = NewObject<UInstancedStaticMeshComponent>(Owner);
		C->SetMobility(EComponentMobility::Movable);
		C->SetupAttachment(this);
		C->SetUsingAbsoluteLocation(true);
		C->SetUsingAbsoluteRotation(true);
		C->SetUsingAbsoluteScale(true);
		C->SetStaticMesh(Quad);
		C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		C->SetCanEverAffectNavigation(false);
		C->SetCastShadow(false);
		C->RegisterComponent();
		C->SetNumCustomDataFloats(Floats);
		if (UMaterialInterface* M = Content ? Content->Material(Material) : nullptr) C->SetMaterial(0, M);
		return C;
	};
	Cloud = Make(TEXT("M_Particula"), 5);
	Trail = Make(TEXT("M_Rastro"), 4);
	Trail->SetTranslucentSortPriority(-1);

	Lamp = NewObject<USpotLightComponent>(Owner);
	Lamp->SetMobility(EComponentMobility::Movable);
	Lamp->SetupAttachment(this);
	Lamp->IntensityUnits = ELightUnits::Candelas;
	Lamp->SetCastShadows(false);
	Lamp->RegisterComponent();
	Lamp->SetAttenuationRadius(6500.f);
	Lamp->SetOuterConeAngle(34.f);
	Lamp->SetInnerConeAngle(12.f);
	Lamp->SetVisibility(false);

	if (const URallyGraphics* Graphics = URallyGraphics::Get(this)) Budget = rally::QualityOf(int32(Graphics->Tier())).Puffs;
	Prepare();
	if (ARallyCar* C = Car()) CrashHandle = C->OnCrash.AddUObject(this, &URallyCarEffects::Crash);
}

void URallyCarEffects::EndPlay(const EEndPlayReason::Type Reason)
{
	if (ARallyCar* C = Car()) C->OnCrash.Remove(CrashHandle);
	Super::EndPlay(Reason);
}

void URallyCarEffects::SetBudget(int32 Most)
{
	Most = FMath::Clamp(Most, 0, 600);
	if (Most == Budget) return;
	Budget = Most;
	if (Cloud) Prepare();
}

void URallyCarEffects::Prepare()
{
	const FTransform Nowhere(FQuat::Identity, GetComponentLocation(), FVector::ZeroVector);
	Puffs.Reset();
	Puffs.SetNum(Budget);
	NextPuff = Living = 0;
	// A ultima instancia e a sombra de contato embaixo do carro.
	Places.Init(Nowhere, Budget + 1);
	Cloud->ClearInstances();
	Cloud->AddInstances(Places, false, true, false);
	const float Shade[5] = {0.f, 0.f, 0.f, 0.75f, 3.f};
	Cloud->SetCustomData(Budget, TArrayView<const float>(Shade, 5), true);
	NextMark = 0;
	Trail->ClearInstances();
}

// ------------------------------------------------------------ lataria

void URallyCarEffects::Set(FName Name, float Value) { for (UMaterialInstanceDynamic* M : Skins) if (M) M->SetScalarParameterValue(Name, Value); }
void URallyCarEffects::Set(FName Name, const FLinearColor& Value) { for (UMaterialInstanceDynamic* M : Skins) if (M) M->SetVectorParameterValue(Name, Value); }

void URallyCarEffects::Dress(const rally::CarSpec& Spec, const rally::CarLook& Look)
{
	Skins.Reset();
	TInlineComponentArray<UStaticMeshComponent*> Parts(GetOwner());
	for (UStaticMeshComponent* C : Parts)
	{
		if (C == Cloud || C == Trail || !C->GetStaticMesh()) continue;
		for (int32 I = 0; I < C->GetNumMaterials(); ++I)
		{
			UMaterialInterface* M = C->GetMaterial(I);
			if (!M) continue;
			UMaterialInstanceDynamic* Mid = Cast<UMaterialInstanceDynamic>(M);
			if (!Mid) Mid = C->CreateDynamicMaterialInstance(I, M);
			Skins.AddUnique(Mid);
		}
	}

	// Janelas, portas e tampas sao desenhadas no material a partir destas medidas (metros, eixos do nucleo).
	const FShape S(Spec);
	const auto& C = Spec.Cabin;
	const int32 Keys = int32(Spec.Keys.size());
	const float Pillar = FMath::Lerp(C[3], C[4], S.bBed ? (S.bFourDoors ? 0.44f : 0.9f) : S.bFourDoors ? 0.36f : 0.42f);
	Set(TEXT("Cabine0"), Four(C[0], C[1], C[2], C[6] + Spec.Lift - 0.03f));
	Set(TEXT("Cabine1"), Four(C[3], C[4], C[5], C[7] + Spec.Lift));
	Set(TEXT("Colunas"), Four(FMath::Min(0.36f, 0.13f * (C[0] - C[1])), Pillar, S.bBoxy && !S.bBed ? FMath::Lerp(C[3], C[4], 0.72f) : -99.f, S.bRound ? 0.06f : 0.035f));
	if (Spec.Fixed || Keys < 4)
	{
		Set(TEXT("Portas"), Four(-99.f, -99.f, -99.f, 0.f));
		Set(TEXT("Tampas"), Four(99.f, 99.f, -99.f, 0.5f));
	}
	else
	{
		const float Front = FMath::Min(C[0] - 0.16f, Spec.FrontAxle - Spec.Arch - 0.10f);
		Set(TEXT("Portas"), Four(Front, Pillar - 0.02f, S.bBed ? C[1] - 0.02f : S.bFourDoors ? Spec.RearAxle + Spec.Arch + 0.02f : -99.f, 0.34f + Spec.Lift * 1.4f));
		Set(TEXT("Tampas"), Four(Spec.Keys.back()[0] - 0.17f, C[0] + 0.05f, C[1] - Spec.Keys[0][0] > 0.35f && !S.bBed ? C[1] - 0.04f : -99.f, Spec.Keys[size_t(Keys - 4)][3] * 0.80f));
	}
	Set(TEXT("Pintura"), LookLinear(Look.PaintColor()));
	Set(TEXT("CorAdesivo"), LookLinear(Look.DecalTint()));
	Set(TEXT("CorRoda"), LookLinear(Look.RimColor()));
	Set(TEXT("CorFarol"), LookLinear(Look.LightColor()));
	Set(TEXT("Adesivo"), float(Look.Decal));
	Set(TEXT("Acabamento"), float(Look.Finish));
	if (Lamp)
	{
		Lamp->SetLightColor(LookLinear(Look.LightColor()), false);
		Lamp->SetRelativeLocationAndRotation(FVector(Spec.NoseZ() * 100.f - 15.f, 0.f, 75.f), FRotator(-5.0, 0.0, 0.0));
	}
	Pipes.Reset();
	for (const rally::Vec3& P : Spec.Exhausts) Pipes.Add(RallyUnits::ToUE(P));
	PipeWay = RallyUnits::DirToUE(Spec.ExhaustWay).GetSafeNormal(UE_SMALL_NUMBER, FVector::BackwardVector);
	ShownDirt = ShownBrake = ShownBurn = ShownRe = ShownLamp = -1.f; // material novo: manda tudo de novo
	PushDents();
}

void URallyCarEffects::SetGauges(float Rpm, float Speed)
{
	Set(TEXT("Painel"), Four(FMath::Clamp(Rpm, 0.f, 1.f), FMath::Clamp(Speed, 0.f, 1.f), 0.f, 0.f));
}

void URallyCarEffects::PushDents()
{
	static const FName At[4] = {TEXT("Amassado0"), TEXT("Amassado1"), TEXT("Amassado2"), TEXT("Amassado3")};
	static const FName Into[4] = {TEXT("Empurrao0"), TEXT("Empurrao1"), TEXT("Empurrao2"), TEXT("Empurrao3")};
	for (int32 I = 0; I < 4; ++I)
	{
		const FDent& D = Dents[I];
		Set(At[I], Four(float(D.At.X), float(D.At.Y), float(D.At.Z), D.Radius));
		Set(Into[I], Four(float(D.Into.X), float(D.Into.Y), float(D.Into.Z), D.Depth));
	}
}

void URallyCarEffects::Clear()
{
	for (FDent& D : Dents) D = FDent();
	PushDents();
	DirtAmount = 0.f;
	for (FPuff& P : Puffs) P.Life = 0.f;
	for (int32 I = 0; I < 4; ++I) { Emit[I] = Airborne[I] = 0.f; bMarking[I] = false; }
	if (Trail) Trail->ClearInstances();
	NextMark = 0;
}

void URallyCarEffects::Crash(const FVector& Point, const FVector& Into, float Change)
{
	const ARallyCar* C = Car();
	if (!C) return;
	// Poeira e faiscas no ponto da batida.
	const FVector Drift = C->GetVelocity() * 0.4f;
	const FLinearColor Dust = Scenery.IsValid() && Scenery->Map() ? LookLinear(Scenery->Map()->Dust) : FLinearColor(0.5f, 0.45f, 0.4f);
	const int32 Many = FMath::RoundToInt(FMath::Clamp(Change * 1.6f, 2.f, 18.f) * Budget / 160.f);
	for (int32 I = 0; I < Many; ++I) Puff(Point, Drift + FMath::VRand() * Change * 35.f + FVector(0.0, 0.0, 200.0), FMath::FRandRange(40.f, 110.f), 1.f, Dust * FLinearColor(1.f, 1.f, 1.f, 0.55f), 1.f, 400.f, CloudKind);
	if (Change > 3.f)
		for (int32 I = 0; I < Many; ++I) Puff(Point, Drift + FMath::VRand() * 420.f + FVector(0.0, 0.0, 150.0), FMath::FRandRange(3.f, 7.f), 0.f, FLinearColor(4.f, 1.7f, 0.35f, 1.f), FMath::FRandRange(0.15f, 0.45f), 980.f, FireKind);

	// Crumple.DepthOf do original, em metros; quatro batidas guardadas, ficam as maiores.
	const float Depth = FMath::Clamp((Change - 0.4f) * 0.034f, 0.f, 0.46f) * 100.f;
	if (Depth < 0.6f) return;
	const FTransform Where = C->BodyMesh() ? C->BodyMesh()->GetComponentTransform() : C->GetActorTransform();
	FDent New;
	New.At = Where.InverseTransformPosition(Point);
	New.Into = Where.InverseTransformVectorNoScale(Into).GetSafeNormal();
	New.Depth = Depth;
	New.Radius = 38.f + Depth * 2.1f;
	int32 Slot = 0;
	for (int32 I = 0; I < 4; ++I)
	{
		// Batida repetida no mesmo lugar aprofunda a que ja existe.
		if (Dents[I].Depth > 0.f && FVector::DistSquared(Dents[I].At, New.At) < 45.0 * 45.0)
		{
			Dents[I].Depth = FMath::Min(46.f, FMath::Max(Dents[I].Depth, Depth) + 0.35f * FMath::Min(Dents[I].Depth, Depth));
			Dents[I].Radius = 38.f + Dents[I].Depth * 2.1f;
			PushDents();
			return;
		}
		if (Dents[I].Depth < Dents[Slot].Depth) Slot = I;
	}
	if (Dents[Slot].Depth >= New.Depth) return;
	Dents[Slot] = New;
	PushDents();
}

// ------------------------------------------------------------ particulas

void URallyCarEffects::Puff(const FVector& At, const FVector& Velocity, float Size, float Grow, const FLinearColor& Color, float Life, float Gravity, float Kind)
{
	if (Puffs.Num() == 0) return;
	FPuff& P = Puffs[NextPuff];
	NextPuff = (NextPuff + 1) % Puffs.Num();
	P.Position = At;
	P.Velocity = Velocity;
	P.Age = 0.f;
	P.Life = FMath::Max(Life, 0.03f);
	P.Size = Size;
	P.Grow = Grow;
	P.Color = Color;
	P.Gravity = Gravity;
	P.Kind = Kind;
	P.Turn = FMath::FRand() * UE_TWO_PI;
}

void URallyCarEffects::Backfire(float Strength)
{
	const ARallyCar* C = Car();
	if (!C) return;
	const FTransform Where = GetComponentTransform();
	const FVector Way = Where.TransformVectorNoScale(PipeWay), Drift = C->GetVelocity();
	const int32 Tongue = FMath::RoundToInt(FMath::Lerp(4.f, 9.f, Strength));
	for (const FVector& Pipe : Pipes)
	{
		const FVector From = Where.TransformPosition(Pipe);
		for (int32 I = Tongue - 1; I >= 0; --I)
		{
			const float T = (I + 0.5f) / Tongue;
			const FVector Side = FMath::VRand() * (7.f * T);
			const FLinearColor Heat = Blend(FLinearColor(2.6f, 2.2f, 2.4f, 0.9f), FLinearColor(3.0f, 0.75f, 0.08f, 0.7f), T);
			Puff(From + Way * (3.f + T * (18.f + 52.f * Strength)) + Side, Drift + Way * (100.f + 500.f * T * Strength) + Side * 10.f, (27.f * FMath::Pow(1.f - T, 0.6f) + 13.f) * (0.7f + 0.6f * Strength), 0.f, Heat, FMath::FRandRange(0.08f, 0.17f), 0.f, FireKind);
		}
		Puff(From + Way * 30.f, Drift * 0.6f + Way * 150.f + FVector(0.0, 0.0, 80.0), 28.f + 20.f * Strength, 1.f, FLinearColor(0.03f, 0.03f, 0.032f, 0.22f), 0.7f, -60.f, CloudKind);
	}
}

/** Cor e peso mudam com o piso; quantidade cresce com a velocidade e com o quanto o pneu escorrega (CarEffects.Spray do original). */
void URallyCarEffects::Spray(int32 I, float Dt)
{
	const ARallyCar* C = Car();
	const FRallyWheelState& W = C->Wheel(I);
	const ARallyWorld* World = Scenery.Get();
	const rally::MapInfo* Map = World ? World->Map() : nullptr;
	const float Wet = World ? World->Climate().Wet() : 0.f, Amount = Budget / 160.f;
	const FLinearColor Dust = Map ? LookLinear(Map->Dust) : FLinearColor(0.5f, 0.45f, 0.4f), Mud = Map ? LookLinear(Map->PatchA) : FLinearColor(0.1f, 0.07f, 0.04f);

	const auto Shot = [&](const FLinearColor& Color, float Opacity, float Size, float Life, float Up)
	{
		const FVector Back = C->GetVelocity() * FMath::FRandRange(0.25f, 0.55f);
		FLinearColor Shade = Color;
		Shade.A = Opacity;
		Puff(W.Point + FVector(0.0, 0.0, 12.0), Back + FVector(0.0, 0.0, FMath::FRandRange(80.f, 260.f) * Up) + FMath::VRand() * 90.f, Size, 1.f, Shade, Life, 410.f, CloudKind);
	};

	if (!W.bGrounded) { Airborne[I] += Dt; Emit[I] = 0.f; return; }
	if (Airborne[I] > 0.25f)
	{
		// Volta de um salto: espirra o que houver no piso.
		const int32 Many = FMath::RoundToInt(FMath::Clamp(Airborne[I] * 14.f, 4.f, 12.f) * Amount);
		for (int32 K = 0; K < Many; ++K) Shot(W.Surface == rally::Surface::Mud ? Mud : Dust, 0.5f, FMath::FRandRange(50.f, 120.f), 1.1f, 1.f);
	}
	Airborne[I] = 0.f;

	float Soft = 1.f, Dense = 1.f, Life = 1.f;
	FLinearColor Color = Dust;
	bool bClods = false;
	switch (W.Surface)
	{
	case rally::Surface::Ice: Soft = 0.15f; break;
	case rally::Surface::DeepSnow: Soft = 1.7f; break;
	case rally::Surface::Sand: Soft = 1.5f; Dense = 0.8f; break;
	case rally::Surface::Dirt: Soft = 1.25f; Dense = 0.85f; Life = 1.7f; break;
	case rally::Surface::Gravel: Soft = 0.85f; Dense = 0.7f; Life = 1.3f; break;
	case rally::Surface::Mud: Soft = 1.5f; Color = Mud; Dense = 1.25f; Life = 0.8f; bClods = true; break;
	case rally::Surface::Grass: Soft = 0.45f; Dense = 0.7f; break;
	case rally::Surface::Asphalt: Soft = 0.f; Color = FLinearColor(0.60f, 0.62f, 0.65f); Dense = 0.55f; Life = 1.6f; break;
	default: break;
	}
	const bool bSnow = W.Surface == rally::Surface::DeepSnow || W.Surface == rally::Surface::PackedSnow || W.Surface == rally::Surface::Ice;
	const bool bWater = Wet > 0.3f && !bSnow;
	if (bWater)
	{
		// Chao molhado: a poeira some e as rodas levantam uma nevoa de agua.
		const bool bEarth = W.Surface != rally::Surface::Asphalt;
		Soft = 1.25f * Wet;
		Life = 1.1f;
		Dense = bEarth ? 0.8f : 0.42f;
		Color = bEarth ? Blend(Mud, FLinearColor(0.45f, 0.48f, 0.52f), 0.45f) : FLinearColor(0.51f, 0.56f, 0.62f);
	}
	const bool bRubber = Soft == 0.f;
	const float Speed = FMath::Abs(C->GetForwardSpeed());
	const float Rub = bRubber ? W.Skid * FMath::Min(1.5f, W.Load) * FMath::Clamp((W.Slide - 1.5f) / 9.f, 0.f, 1.f) * 0.9f : FMath::Clamp((W.Slide - 1.f) / 10.f, 0.f, 1.f);
	if (bRubber) { Dense = FMath::Lerp(0.35f, 0.75f, Rub); Life = FMath::Lerp(1.1f, 2.f, Rub); }
	const float Rate = (FMath::Clamp((Speed - 5.f) / 30.f, 0.f, 1.f) * 20.f * Soft + Rub * 55.f * FMath::Max(Soft, 0.65f)) * Amount;
	Emit[I] = FMath::Min(Emit[I] + Rate * Dt, 6.f);
	for (; Emit[I] >= 1.f; Emit[I] -= 1.f)
	{
		Shot(Color, 0.42f * Dense, FMath::FRandRange(45.f, 105.f) * (bWater ? 0.8f : 1.f), Life * FMath::FRandRange(0.7f, 1.2f), 1.f);
		// Torroes de lama: pequenos, escuros e pesados.
		if (bClods && FMath::FRand() < 0.5f)
			Puff(W.Point, C->GetVelocity() * 0.5f - C->GetActorForwardVector() * 300.f + FVector(0.0, 0.0, FMath::FRandRange(250.f, 520.f)) + FMath::VRand() * 120.f, FMath::FRandRange(6.f, 14.f), 0.f, Mud * FLinearColor(0.7f, 0.7f, 0.7f, 1.f), 0.9f, 980.f, 3.f);
	}
}

/** Um trecho de rastro a cada MarkStep: borracha no asfalto, sulco na terra, na lama e na neve. */
void URallyCarEffects::Mark(int32 I)
{
	const ARallyCar* C = Car();
	const FRallyWheelState& W = C->Wheel(I);
	const bool bAsphalt = W.Surface == rally::Surface::Asphalt, bIce = W.Surface == rally::Surface::Ice;
	const float Strength = !W.bGrounded ? 0.f : bAsphalt || bIce ? FMath::Clamp((W.Skid - 0.25f) * 1.3f, 0.f, 0.8f) : FMath::Clamp(0.20f + 0.4f * W.Skid, 0.f, 0.6f);
	if (Strength < 0.04f) { bMarking[I] = false; return; }
	const FVector Here = W.Point + W.Normal * 1.6f;
	if (!bMarking[I]) { bMarking[I] = true; LastMark[I] = Here; return; }
	const FVector Step = Here - LastMark[I];
	const double Length = Step.Size();
	if (Length < MarkStep) return;
	const FVector Middle = (Here + LastMark[I]) * 0.5;
	LastMark[I] = Here;
	if (Length > 400.0) return; // teleporte
	const FTransform T(FRotationMatrix::MakeFromZY(W.Normal, Step).ToQuat(), Middle, FVector(C->Spec().TyreWidth, Length * 0.0104, 1.0));
	const rally::MapInfo* Map = Scenery.IsValid() ? Scenery->Map() : nullptr;
	const FLinearColor Base = bAsphalt ? FLinearColor(0.012f, 0.012f, 0.013f) : Map ? LookLinear(Map->RoadA) * 0.5f : FLinearColor(0.08f, 0.06f, 0.04f);
	const float Values[4] = {Base.R, Base.G, Base.B, Strength};
	int32 Index = NextMark;
	if (Trail->GetInstanceCount() < MarkCount) Index = Trail->AddInstance(T, true);
	else Trail->UpdateInstanceTransform(Index, T, true, false, true);
	Trail->SetCustomData(Index, TArrayView<const float>(Values, 4), true);
	NextMark = (Index + 1) % MarkCount;
}

/** Motor machucado: vapor quando ferve, fumaca escura quando esta perto do fim. */
void URallyCarEffects::Smoke(float Dt)
{
	const ARallyCar* C = Car();
	const rally::Damage& D = C->Damage();
	const float Bad = D.Wrecked ? 1.f : FMath::Clamp((0.55f - D.Health) / 0.55f, 0.f, 1.f), Steam = D.Overheat > 0.5f ? FMath::Clamp((D.Overheat - 0.5f) * 2.f, 0.f, 1.f) : 0.f;
	if (Bad <= 0.f && Steam <= 0.f) return;
	SmokeDebt = FMath::Min(SmokeDebt + Dt * (4.f + 14.f * FMath::Max(Bad, Steam)) * Budget / 160.f, 4.f);
	const float Nose = C->Spec().RearEngine ? -160.f : C->Spec().NoseZ() * 100.f - 60.f;
	for (; SmokeDebt >= 1.f; SmokeDebt -= 1.f)
	{
		const FVector At = GetComponentTransform().TransformPosition(FVector(Nose, FMath::FRandRange(-35.f, 35.f), 95.f));
		const float Gray = Bad > 0.f ? FMath::Lerp(0.20f, 0.02f, Bad) : 0.75f;
		Puff(At, C->GetVelocity() * 0.55f + FVector(0.0, 0.0, 150.0) + FMath::VRand() * 40.f, FMath::FRandRange(40.f, 75.f), 1.6f, FLinearColor(Gray, Gray, Gray, 0.30f + 0.25f * Bad), 1.6f, -70.f, CloudKind);
		if (D.Wrecked && FMath::FRand() < 0.6f) Puff(At, C->GetVelocity() + FVector(0.0, 0.0, 180.0), FMath::FRandRange(40.f, 80.f), 0.f, FLinearColor(3.f, 0.9f, 0.12f, 0.8f), 0.45f, -100.f, FireKind);
	}
}

void URallyCarEffects::Draw(float Dt, const FVector& Eye, const FQuat& View)
{
	const int32 Before = Living;
	Living = 0;
	const FQuat Face = FRotationMatrix::MakeFromZX(-View.GetForwardVector(), View.GetRightVector()).ToQuat();
	for (int32 I = 0; I < Puffs.Num(); ++I)
	{
		FPuff& P = Puffs[I];
		FTransform& T = Places[I];
		if (P.Life <= 0.f) continue;
		P.Age += Dt;
		const float K = P.Age / P.Life;
		if (K >= 1.f) { P.Life = 0.f; T.SetScale3D(FVector::ZeroVector); T.SetTranslation(GetComponentLocation()); continue; }
		++Living;
		P.Velocity *= FMath::Exp(-(P.Kind < 0.5f ? 1.6f : 0.5f) * Dt);
		P.Velocity.Z -= P.Gravity * Dt * (P.Kind < 0.5f ? 0.6f : 1.f);
		P.Position += P.Velocity * Dt;
		// Cresce rapido no comeco e aparece e some aos poucos.
		const float Size = P.Size * (P.Grow > 0.f ? (0.35f + P.Grow * (K < 0.35f ? K / 0.35f * 0.5f : 0.5f + (K - 0.35f) / 0.65f * 0.5f)) : 1.f);
		const float Fade = P.Kind < 0.5f ? FMath::Min(K / 0.08f, 1.f) * (1.f - K) : FMath::Min(1.f, (1.f - K) * 2.5f);
		T = FTransform(Face * FQuat(FVector::UpVector, P.Turn), P.Position, FVector(Size * 0.01f));
		// Colada na camera vira uma parede branca: some antes.
		const float Near = FMath::Clamp(float(FVector::Dist(Eye, P.Position)) / 260.f - 0.4f, 0.f, 1.f);
		const float Values[5] = {P.Color.R, P.Color.G, P.Color.B, P.Color.A * Fade * Near, P.Kind};
		Cloud->SetCustomData(I, TArrayView<const float>(Values, 5), false);
	}

	// Sem sombra em tempo real o carro parece flutuar: mancha escura no chao.
	FTransform& Shade = Places[Budget];
	const URallyGraphics* Graphics = URallyGraphics::Get(this);
	const ARallyCar* C = Car();
	const bool bShade = Graphics && rally::QualityOf(int32(Graphics->Tier())).ShadowDistance <= 0.f && C->GroundedWheels() > 2;
	if (bShade)
	{
		FVector Middle = FVector::ZeroVector, Up = FVector::ZeroVector;
		for (int32 I = 0; I < 4; ++I) { Middle += C->Wheel(I).Point * 0.25; Up += C->Wheel(I).bGrounded ? C->Wheel(I).Normal : FVector::UpVector; }
		Shade = FTransform(FRotationMatrix::MakeFromZX(Up.GetSafeNormal(), C->GetActorForwardVector()).ToQuat(), Middle + FVector(0.0, 0.0, 2.5), FVector(4.9, 2.5, 1.0));
	}
	else Shade.SetScale3D(FVector::ZeroVector);
	if (Living > 0 || Before > 0 || bShade) Cloud->BatchUpdateInstancesTransforms(0, Places, true, true, true);
}

void URallyCarEffects::TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction)
{
	Super::TickComponent(DeltaTime, TickType, ThisTickFunction);
	const ARallyCar* C = Car();
	if (!C || !Cloud) return;
	if (!Scenery.IsValid())
	{
		TActorIterator<ARallyWorld> It(GetWorld());
		if (It) Scenery = *It;
	}

	FVector Eye = GetComponentLocation();
	FQuat View = FQuat::Identity;
	if (const APlayerController* Player = GetWorld()->GetFirstPlayerController())
	{
		if (Player->PlayerCameraManager) { Eye = Player->PlayerCameraManager->GetCameraLocation(); View = Player->PlayerCameraManager->GetCameraRotation().Quaternion(); }
	}
	const bool bNear = C->IsPlayer() || FVector::DistSquared(Eye, GetComponentLocation()) < FarAway * FarAway;
	bool bMuddy = false;
	for (int32 I = 0; I < 4; ++I)
	{
		if (bNear) { Spray(I, DeltaTime); Mark(I); } else bMarking[I] = false;
		bMuddy |= C->Wheel(I).bGrounded && C->Wheel(I).Surface == rally::Surface::Mud;
	}
	if (bNear) Smoke(DeltaTime);
	Draw(DeltaTime, Eye, View);

	// So mexe no material quando o valor muda de verdade.
	const auto Push = [this](const TCHAR* Name, float& Shown, float Value, float Least) { if (FMath::Abs(Value - Shown) > Least) { Shown = Value; Set(Name, Value); } };
	const ARallyWorld* World = Scenery.Get();
	const float Rain = World ? World->Climate().Rain() : 0.f, Night = World ? World->Night() : 0.f;
	const float Driving = FMath::Clamp(C->SpeedKmh() / 60.f, 0.f, 1.f);
	DirtAmount = FMath::Clamp(DirtAmount + DeltaTime * ((bMuddy ? 0.03f : 0.004f) * Driving - 0.012f * Rain), 0.f, 0.9f);
	if (ShownDirt < 0.f && World && World->Map())
	{
		const rally::MapInfo& Map = *World->Map();
		Set(TEXT("CorSujeira"), Map.Snow > 0.5f ? FLinearColor(0.82f, 0.86f, 0.91f) : Blend(LookLinear(Map.PatchB), LookLinear(Map.Dust), 0.35f));
	}
	Push(TEXT("Sujeira"), ShownDirt, DirtAmount, 0.004f);
	Push(TEXT("Freio"), ShownBrake, C->Brake() > 0.05f && C->Gear() >= 0 ? 5.f : 0.4f, 0.01f);
	Push(TEXT("Re"), ShownRe, C->Gear() < 0 ? 1.5f : 0.f, 0.01f);
	Push(TEXT("Queimado"), ShownBurn, C->Damage().Wrecked ? 0.85f : 0.f, 0.01f);
	const float Beam = C->Damage().Wrecked ? 0.f : 1.f + 3.f * Night;
	Push(TEXT("Farol"), ShownLamp, Beam, 0.02f);
	// So o jogador ilumina a pista de verdade; nos rivais o farol brilha no material.
	const URallyGraphics* Graphics = URallyGraphics::Get(this);
	const bool bLamp = C->IsPlayer() && Night > 0.2f && Beam > 0.f && Graphics && Graphics->Tier() != ERallyTier::Low;
	if (Lamp->IsVisible() != bLamp) Lamp->SetVisibility(bLamp);
	if (bLamp) Lamp->SetIntensity(900.f * Night);
}
