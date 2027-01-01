#include "RallyPrecipitation.h"

#include "Engine/StaticMesh.h"
#include "Materials/MaterialInterface.h"
#include "UObject/ConstructorHelpers.h"

namespace
{
// Caixa de pingos em volta da camera, em cm.
const FVector DropBox(2600.0, 2600.0, 1100.0);
constexpr float SplashShare = 0.16f; // parte do orcamento usada nos respingos do chao

double Wrap(double V, double Size)
{
	V = FMath::Fmod(V, Size);
	return V < 0.0 ? V + Size : V;
}
}

URallyPrecipitation::URallyPrecipitation()
{
	static ConstructorHelpers::FObjectFinder<UStaticMesh> Quad(TEXT("/Engine/BasicShapes/Plane.Plane"));
	if (Quad.Succeeded()) SetStaticMesh(Quad.Object);
	SetMobility(EComponentMobility::Movable);
	SetCollisionEnabled(ECollisionEnabled::NoCollision);
	SetGenerateOverlapEvents(false);
	SetCanEverAffectNavigation(false);
	SetCastShadow(false);
	bReceivesDecals = false;
	NumCustomDataFloats = 5;
	PrimaryComponentTick.bCanEverTick = false;
	SetUsingAbsoluteLocation(true);
	SetUsingAbsoluteRotation(true);
	SetUsingAbsoluteScale(true);
}

void URallyPrecipitation::SetBudget(int32 Most)
{
	Most = FMath::Clamp(Most, 0, 4000);
	if (Most == Budget && Drops.Num() == Budget) return;
	Budget = Most;
	Prepare();
}

void URallyPrecipitation::Prepare()
{
	ClearInstances();
	SetNumCustomDataFloats(5);
	Painted = -1;
	FRandomStream Random(7351);
	Drops.SetNum(Budget);
	for (FDrop& D : Drops)
	{
		D.Seed = FVector3f(Random.FRand(), Random.FRand(), Random.FRand());
		D.Speed = Random.FRandRange(0.88f, 1.12f);
		D.Size = Random.FRandRange(0.7f, 1.3f);
	}
	Places.Init(FTransform(FQuat::Identity, FVector::ZeroVector, FVector::ZeroVector), Budget);
	if (Budget > 0) AddInstances(Places, false, true, false);
}

void URallyPrecipitation::Step(float Dt, const FVector& Eye, const FVector& EyeVelocity, const FVector& Look, float Rain, float Snow, float Gust, float Ground)
{
	const float Amount = FMath::Clamp(FMath::Max(Rain, Snow), 0.f, 1.f);
	if (Amount < 0.01f || Budget == 0)
	{
		if (!bHidden) SetVisibility(false);
		bHidden = true;
		return;
	}
	if (Drops.Num() != Budget) Prepare();
	if (bHidden) SetVisibility(true);
	bHidden = false;

	const bool bSnow = Snow > Rain;
	const int32 Splashes = bSnow ? 0 : FMath::RoundToInt(Budget * SplashShare);
	if (Painted != int32(bSnow))
	{
		// As cores so mudam quando troca de chuva para neve.
		Painted = int32(bSnow);
		static const float Flake[5] = {0.95f, 0.97f, 1.f, 0.85f, 3.f}, Streak[5] = {0.72f, 0.78f, 0.86f, 0.28f, 1.f}, Ring[5] = {0.75f, 0.80f, 0.86f, 0.45f, 2.f};
		for (int32 I = 0; I < Budget; ++I) SetCustomData(I, TArrayView<const float>(bSnow ? Flake : I < Splashes ? Ring : Streak, 5), false);
	}

	Clock += Dt;
	const FVector Wind(Gust * 160.0, 90.0 + Gust * 260.0, 0.0);
	const FVector Fall = Wind * (bSnow ? 1.0 : 1.6) + FVector(0.0, 0.0, bSnow ? -150.0 : -1700.0);
	Drift += Fall * Dt;

	// A caixa vai um pouco a frente de quem olha.
	const FVector Center = Eye + FVector(Look.X, Look.Y, 0.0).GetSafeNormal() * 900.0 + FVector(0.0, 0.0, 150.0);
	const FVector Low = Center - DropBox * 0.5;
	const FVector Seen = Fall - EyeVelocity * 0.35;
	const FVector Along = Seen.GetSafeNormal();
	const float Length = FMath::Clamp(float(Seen.Size()) * 0.016f, 22.f, 75.f);

	for (int32 I = 0; I < Budget; ++I)
	{
		const FDrop& D = Drops[I];
		FTransform& T = Places[I];
		// Chuva fraca: os ultimos de cada grupo somem.
		const bool bUse = I < Splashes ? I < Splashes * Amount : I - Splashes < (Budget - Splashes) * Amount;
		if (!bUse) { T.SetScale3D(FVector::ZeroVector); continue; }

		if (I < Splashes)
		{
			// Argola que abre e some; cada ciclo escolhe outro lugar.
			const float Cycle = Clock * 3.2f * D.Speed + D.Seed.Z * 7.f, Age = FMath::Frac(Cycle);
			const double Turn = FMath::FloorToDouble(Cycle);
			const double X = Wrap(D.Seed.X * 977.0 + Turn * 0.618, 1.0), Y = Wrap(D.Seed.Y * 977.0 + Turn * 0.755, 1.0);
			T.SetTranslation(FVector(Center.X + (X - 0.5) * 1700.0, Center.Y + (Y - 0.5) * 1700.0, Ground + 2.5));
			T.SetRotation(FQuat::Identity);
			T.SetScale3D(Age < 0.92f ? FVector((0.03f + 0.11f * Age) * D.Size) : FVector::ZeroVector);
			continue;
		}

		FVector P;
		for (int32 A = 0; A < 3; ++A) P[A] = Low[A] + Wrap(double(D.Seed[A]) * DropBox[A] + Drift[A] * D.Speed - Low[A], DropBox[A]);
		if (bSnow) P += FVector(FMath::Sin(Clock * 1.3f + D.Seed.X * 40.f), FMath::Cos(Clock * 1.1f + D.Seed.Y * 40.f), 0.0) * 22.0;
		const FVector Away = Eye - P;
		// Nada colado na lente nem dentro do carro.
		if (Away.SizeSquared() < 230.0 * 230.0 || P.Z < Ground) { T.SetScale3D(FVector::ZeroVector); continue; }
		const FVector Face = Away.GetSafeNormal();
		T.SetTranslation(P);
		if (bSnow)
		{
			T.SetRotation(FRotationMatrix::MakeFromZ(Face).ToQuat());
			T.SetScale3D(FVector(0.035f * D.Size));
		}
		else
		{
			// O V da malha corre no eixo Y: e ele que segue a queda.
			T.SetRotation(FRotationMatrix::MakeFromYZ(Along, Face).ToQuat());
			T.SetScale3D(FVector(0.011f * D.Size, Length * 0.01f * D.Size, 1.f));
		}
	}
	BatchUpdateInstancesTransforms(0, Places, true, true, true);
}
