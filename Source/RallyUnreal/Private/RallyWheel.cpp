#include "RallyWheel.h"
#include "Components/PrimitiveComponent.h"
#include "Chaos/ChaosEngineInterface.h"
#include "HAL/IConsoleManager.h"
#include "PhysicalMaterials/PhysicalMaterial.h"
#include "Physics/PhysicsInterfaceCore.h"
#include "PhysicsEngine/BodyInstance.h"
#include "PhysicsPublic.h"
#include "RallyUnreal.h"

URallyWheel::URallyWheel(const FObjectInitializer& Init) : Super(Init)
{
	AxleType = EAxleType::Undefined;
	bAffectedBySteering = true; // as de tras recebem angulo zero
	bAffectedByBrake = true;
	bAffectedByHandbrake = bAffectedByEngine = false;
	bABSEnabled = bTractionControlEnabled = false; // os do jogo ficam no CarControl
	ExternalTorqueCombineMethod = ETorqueCombineMethod::Override;
	WheelLoadRatio = 1.f; // aderencia segue o peso de verdade em cada roda
	RollbarScaling = 0.f; // a barra estabilizadora tambem e do CarControl
	SuspensionSmoothing = 0;
	SweepShape = ESweepShape::Raycast;
	SweepType = ESweepType::SimpleSweep;
	MaxWheelspinRotation = 60.f;
}

URallyMovement::URallyMovement(const FObjectInitializer& Init) : Super(Init)
{
	bMechanicalSimEnabled = false; // motor e cambio sao do Drivetrain
	bReverseAsBrake = false;
	bLegacyWheelFrictionPosition = false;
	SetRequiresControllerForInputs(false); // os adversarios nao tem controlador
	DragCoefficient = DownforceCoefficient = 0.f;
	SleepThreshold = 0.f;
	// O angulo de cada roda vem pronto: curva plana e comando sempre em 1.
	SteeringSetup.SteeringType = ESteeringType::SingleAngle;
	FRichCurve* Curve = SteeringSetup.SteeringCurve.GetRichCurve();
	Curve->Reset();
	Curve->AddKey(0.f, 1.f);
	Curve->AddKey(1000.f, 1.f);
	SteeringInputRate.RiseRate = SteeringInputRate.FallRate = 1000.f;
	WheelSetups.SetNum(4);
	for (FChaosWheelSetup& W : WheelSetups)
	{
		W.WheelClass = URallyWheel::StaticClass();
		W.BoneName = TEXT("Roda");
	}
}

void URallyMovement::UseForceSuspension()
{
	if (IConsoleVariable* V = IConsoleManager::Get().FindConsoleVariable(TEXT("p.Vehicle.DisableConstraintSuspension"))) V->Set(1, ECVF_SetByCode);
	else UE_LOG(LogRally, Error, TEXT("p.Vehicle.DisableConstraintSuspension nao existe nesta versao da Unreal: a suspensao nao vai segurar o carro."));
}

void URallyMovement::Rebuild(float MassKg, const FVector& CenterOfMass, const FVector& Inertia, const FRallyWheelSetup (&Setup)[4], UPrimitiveComponent* Cabin)
{
	UseForceSuspension();
	Mass = MassKg;
	bEnableCenterOfMassOverride = true;
	CenterOfMassOverride = CenterOfMass;
	TensorWanted = Inertia * 10000.0;
	for (int32 I = 0; I < 4; ++I)
	{
		Measures[I] = Setup[I];
		WheelSetups[I].AdditionalOffset = Setup[I].Hub;
	}
	RecreatePhysicsState();
	// Refazer a fisica da raiz solta as caixas soldadas nela.
	if (Cabin) Cabin->WeldTo(UpdatedComponent);
	if (FBodyInstance* Chassis = UpdatedPrimitive ? UpdatedPrimitive->GetBodyInstance() : nullptr)
	{
		// O Chaos registra de novo o seu ajuste de massa a cada montagem e multiplica a inercia; o nosso a define, e uma vez so.
		Chassis->OnRecalculatedMassProperties().RemoveAll(this);
		Chassis->OnRecalculatedMassProperties().AddUObject(this, &URallyMovement::ApplyMass);
		ApplyMass(Chassis);
	}
	SetSteeringInput(1.f);
}

void URallyMovement::ApplyMass(FBodyInstance* Chassis)
{
	if (!Chassis || !Chassis->IsValidBodyInstance()) return;
	FPhysicsCommand::ExecuteWrite(Chassis->GetPhysicsActor(), [&](const FPhysicsActorHandle& Actor)
	{
		FPhysicsInterface::SetComLocalPose_AssumesLocked(Actor, FTransform(CenterOfMassOverride));
		FPhysicsInterface::SetMassSpaceInertiaTensor_AssumesLocked(Actor, TensorWanted);
		FPhysicsInterface::SetMass_AssumesLocked(Actor, Mass);
	});
}

void URallyMovement::SetupVehicle(TUniquePtr<Chaos::FSimpleWheeledVehicle>& PVehicle)
{
	Super::SetupVehicle(PVehicle);
	for (int32 I = 0; I < 4 && I < PVehicle->Wheels.Num(); ++I)
	{
		const FRallyWheelSetup& M = Measures[I];
		Chaos::FSimpleWheelSim& Wheel = PVehicle->Wheels[I];
		WheelData[I] = Wheel.Setup();
		WheelData[I].WheelRadius = M.Radius;
		Wheel.SetupPtr = &WheelData[I];
		Wheel.SetWheelRadius(M.Radius);
		Wheel.Inertia = 0.5f * WheelData[I].WheelMass * M.Radius * M.Radius;
		Wheel.MaxSteeringAngle = 0.f;

		Chaos::FSimpleSuspensionSim& Spring = PVehicle->Suspension[I];
		Chaos::FSimpleSuspensionConfig& S = SuspensionData[I];
		S = Spring.Setup();
		S.SpringRate = M.Spring;
		S.SpringPreload = 0.f;
		S.CompressionDamping = S.ReboundDamping = M.Damper;
		S.SetSuspensionMaxRaise(M.Raise);
		S.SetSuspensionMaxDrop(M.Drop);
		S.RaycastSafetyMargin = 30.f; // comeca acima do cubo: no fim do curso o raio nao nasce embaixo do chao
		S.RestingForce = Mass * 980.f / 4.f;
		S.WheelLoadRatio = 1.f;
		Spring.SetupPtr = &S;
	}
}

void URallyMovement::Command(const FRallyWheelCommand (&Orders)[4])
{
	FBodyInstance* Chassis = UpdatedPrimitive ? UpdatedPrimitive->GetBodyInstance() : nullptr;
	if (!Chassis || !Chassis->IsValidBodyInstance()) return;
	float Ground[4];
	for (int32 I = 0; I < 4; ++I)
	{
		// O Chaos multiplica pela aderencia do material fisico do chao; a nossa ja conta o piso.
		const UPhysicalMaterial* M = Wheels.IsValidIndex(I) ? GetWheelState(I).PhysMaterial.Get() : nullptr;
		Ground[I] = M ? FMath::Max(0.05f, M->Friction) : 1.f;
	}
	FPhysicsCommand::ExecuteWrite(Chassis->GetPhysicsActor(), [&](const FPhysicsActorHandle&)
	{
		if (!VehicleSimulationPT || !VehicleSimulationPT->PVehicle) return;
		TArray<Chaos::FSimpleWheelSim>& Sims = VehicleSimulationPT->PVehicle->Wheels;
		for (int32 I = 0; I < 4 && I < Sims.Num(); ++I)
		{
			const FRallyWheelCommand& O = Orders[I];
			Chaos::FSimpleWheelSim& W = Sims[I];
			// No Chaos, ou a roda freia ou ela puxa: aqui vai a diferenca.
			const float Net = FMath::Abs(O.Drive) - O.Brake;
			W.SetDriveTorqueOverride(Net > 0.f ? FMath::Sign(O.Drive) * Net * 10000.f : 0.f);
			W.SetBrakeTorqueOverride(Net < 0.f ? -Net * 10000.f : 0.f);
			W.MaxSteeringAngle = O.Steer;
			W.FrictionMultiplier = O.Grip / Ground[I];
			W.CorneringStiffness = O.Stiffness * 100.f;
			W.SetWheelRadius(FMath::Max(5.f, O.Radius));
			WheelData[I].SideSlipModifier = O.Slide;
		}
	});
}

float URallyMovement::WheelSpin(int32 Wheel) const
{
	return PVehicleOutput && PVehicleOutput->Wheels.IsValidIndex(Wheel) ? PVehicleOutput->Wheels[Wheel].AngularVelocity : 0.f;
}
