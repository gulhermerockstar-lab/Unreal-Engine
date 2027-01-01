#include "RallyCarAudio.h"

#include "Camera/PlayerCameraManager.h"
#include "Components/AudioComponent.h"
#include "Engine/World.h"
#include "Kismet/GameplayStatics.h"
#include "Rally/EngineMix.h"
#include "RallyCar.h"
#include "RallyContent.h"
#include "RallyProfile.h"
#include "RallySession.h"
#include "RallyWorld.h"
#include "Sound/SoundAttenuation.h"
#include "Sound/SoundWave.h"

#include UE_INLINE_GENERATED_CPP_BY_NAME(RallyCarAudio)

namespace
{
/** Alem daqui um adversario nao gasta voz (cm). O desligar e um pouco depois do ligar, para nao piscar. */
constexpr float HearOn = 12500.f, HearOff = 13500.f;
const TCHAR* Loosely[] = {TEXT("Gravel"), TEXT("Snow"), TEXT("Soft"), TEXT("Ice")};
}

URallyCarAudio::URallyCarAudio()
{
	PrimaryComponentTick.bCanEverTick = true;
	PrimaryComponentTick.TickGroup = TG_PostPhysics;
}

UAudioComponent* URallyCarAudio::NewVoice()
{
	UAudioComponent* Voice = NewObject<UAudioComponent>(GetOwner());
	Voice->bAutoActivate = false;
	Voice->bAutoDestroy = false;
	Voice->bStopWhenOwnerDestroyed = true;
	Voice->bIsUISound = false; // o som para junto com a pausa
	Voice->bAllowSpatialization = !bIsPlayer;
	if (!bIsPlayer) Voice->SetAttenuationSettings(Hearing);
	Voice->SetupAttachment(this);
	Voice->RegisterComponent();
	return Voice;
}

void URallyCarAudio::Configure(const rally::CarSpec& Spec, bool bPlayer)
{
	Silence();
	for (UAudioComponent* Voice : EngineLayers) if (Voice) Voice->DestroyComponent();
	for (UAudioComponent* Voice : Loops) if (Voice) Voice->DestroyComponent();
	EngineLayers.Reset();
	Loops.Reset();
	Layers.Reset();
	bIsPlayer = bPlayer;
	Rpms = Spec.Voice.Rpm;
	LastGear = 0;
	LastTyres = 0;
	Boost = Load = Dip = Duck = 0.f;

	URallyContent* Content = URallyContent::Get(this);
	if (!Content || Rpms.empty()) return;
	if (!Hearing)
	{
		Hearing = NewObject<USoundAttenuation>(this);
		FSoundAttenuationSettings& Settings = Hearing->Attenuation;
		Settings.bAttenuate = true;
		Settings.bSpatialize = true;
		Settings.DistanceAlgorithm = EAttenuationDistanceModel::NaturalSound;
		Settings.dBAttenuationAtMax = -30.f;
		Settings.AttenuationShape = EAttenuationShape::Sphere;
		Settings.AttenuationShapeExtents = FVector(700.0, 0.0, 0.0);
		Settings.FalloffDistance = HearOff - 700.f;
	}

	const FString Motor = FString(TEXT("L_Motor_")) + UTF8_TO_TCHAR(Spec.Key.c_str()) + TEXT("_");
	const auto Add = [&](const FString& Name, float Rpm, bool bLoad, int32 Kind)
	{
		USoundWave* Sound = Content->Sound(Motor + Name);
		if (!Sound) return;
		UAudioComponent* Voice = NewVoice();
		Voice->SetSound(Sound);
		EngineLayers.Add(Voice);
		FLayer& Layer = Layers.AddDefaulted_GetRef();
		Layer.Rpm = FMath::Max(1.f, Rpm);
		Layer.bLoad = bLoad;
		Layer.Kind = Kind;
	};
	// Os adversarios usam so a gravacao do meio.
	const size_t Middle = Rpms.size() / 2;
	for (size_t I = 0; I < Rpms.size(); I++)
	{
		if (!bPlayer && I != Middle) continue;
		Add(FString::Printf(TEXT("%d_On"), int32(I)), Rpms[I], true, 0);
		Add(FString::Printf(TEXT("%d_Off"), int32(I)), Rpms[I], false, 0);
	}
	if (!bPlayer) { Rpms = {Rpms[Middle]}; return; }
	Add(TEXT("Admissao"), Spec.Voice.IntakeRpm, true, 1);
	Add(TEXT("Mecanica"), Spec.Voice.MechanicalRpm, true, 2);
	for (int32 I = 0; I < LoopCount; I++) { Loops.Add(NewVoice()); LoopVolume[I] = 0.f; }
}

float URallyCarAudio::EngineMaster() const
{
	const URallyProfile* Profile = URallyProfile::Get(this);
	return Profile ? Profile->Data.EngineVolume() : 1.f;
}

void URallyCarAudio::Silence()
{
	bRunning = false;
	for (UAudioComponent* Voice : EngineLayers) if (Voice) Voice->Stop();
	for (UAudioComponent* Voice : Loops) if (Voice) Voice->Stop();
	for (float& Volume : LoopVolume) Volume = 0.f;
}

void URallyCarAudio::TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction)
{
	Super::TickComponent(DeltaTime, TickType, ThisTickFunction);
	const ARallyCar* Car = Cast<ARallyCar>(GetOwner());
	if (!Car || EngineLayers.Num() == 0 || DeltaTime <= 0.f) return;
	HitWait -= DeltaTime;

	if (!bIsPlayer)
	{
		const APlayerCameraManager* Ear = UGameplayStatics::GetPlayerCameraManager(this, 0);
		const double Far = Ear ? FVector::Dist(Ear->GetCameraLocation(), GetComponentLocation()) : 0.0;
		if (Far > (bRunning ? HearOff : HearOn)) { if (bRunning) Silence(); return; }
	}
	if (Car->IsHidden()) { if (bRunning) Silence(); return; }
	if (!bRunning)
	{
		// Todas as gravacoes largam no mesmo quadro e no mesmo ponto do ciclo: a passagem de uma para outra nao faz batimento.
		bRunning = true;
		Fade = 0.f;
		for (UAudioComponent* Voice : EngineLayers) { Voice->SetVolumeMultiplier(0.f); Voice->Play(); }
	}
	Fade = FMath::Min(1.f, Fade + DeltaTime * 8.f);
	Inside = rally::MoveTowards(Inside, bCabin ? 1.f : 0.f, DeltaTime * 4.f);
	Duck = FMath::Max(0.f, Duck - DeltaTime * 1.2f);
	Engine(*Car, DeltaTime);
	if (bIsPlayer) Road(*Car, DeltaTime);
}

void URallyCarAudio::Engine(const ARallyCar& Car, float Dt)
{
	const rally::CarSpec& Spec = Car.Spec();
	const bool bWrecked = Car.Damage().Wrecked;
	const float Master = EngineMaster(), Rpm = Car.Rpm(), Revs = Rpm / FMath::Max(1.f, Spec.Redline), Throttle = FMath::Clamp(Car.Throttle(), 0.f, 1.f);
	Load = rally::MoveTowards(Load, Throttle, Dt * (Throttle > Load ? 9.f : 6.f));

	// Pressao da turbina, pela mesma conta do conjunto motor e cambio (rally::Drivetrain).
	const float Press = FMath::Max(Spec.AntiLag ? 0.65f : 0.f, Throttle) * rally::Clamp01((Rpm - 1500.f) / (Spec.Redline * 0.36f));
	Boost = rally::MoveTowards(Boost, Car.bEngaged ? Press : 0.f, Dt * (Press > Boost ? Spec.Spool : 4.f));

	const int32 Gear = Car.Gear();
	if (Gear != LastGear)
	{
		if (LastGear != 0 && Gear != 0)
		{
			Dip = 1.f;
			OneShot(TEXT("Marcha"), (bIsPlayer ? 0.26f + 0.12f * Inside : 0.5f) * Master, FMath::FRandRange(0.95f, 1.05f));
			if (bIsPlayer && Spec.Turbo > 0.3f && Boost > 0.35f) OneShot(TEXT("Alivio"), 0.20f * Spec.Turbo * Master, 1.f);
		}
		LastGear = Gear;
	}
	Dip = rally::MoveTowards(Dip, 0.f, Dt * 6.f);

	// No corte de giro o motor engasga 14 vezes por segundo. Na troca o som afunda e volta.
	const bool bLimiter = Rpm >= Spec.Redline * 0.995f && Throttle > 0.5f;
	const float Time = float(FMath::Fmod(GetWorld()->GetTimeSeconds() * 14.0, 1.0));
	const float Cut = (bLimiter && Time < 0.45f ? 0.4f : 1.f) * (1.f - 0.45f * Dip) * Fade * (bWrecked ? 0.f : 1.f) * Master * (bIsPlayer ? rally::soundmix::Under(Duck, 0.5f) : 1.f);
	const float Strength = rally::enginemix::Strength(Revs, Spec.Loud, bIsPlayer) * Cut, Open = rally::enginemix::Open(Load), Shut = rally::enginemix::Shut(Load);
	int32 Pair = 0;
	for (int32 I = 0; I < EngineLayers.Num(); I++)
	{
		UAudioComponent* Voice = EngineLayers[I];
		const FLayer& Layer = Layers[I];
		float Volume;
		if (Layer.Kind == 1) Volume = rally::enginemix::Intake(Load, Revs, Inside) * Cut;
		else if (Layer.Kind == 2) Volume = rally::enginemix::Mechanical(Load, Revs, Inside) * Cut;
		else
		{
			while (Pair + 1 < int32(Rpms.size()) && Layer.Rpm != FMath::Max(1.f, Rpms[size_t(Pair)])) Pair++;
			Volume = Strength * rally::enginemix::Weight(Rpms, size_t(Pair), Rpm) * (Layer.bLoad ? Open : Shut);
		}
		// Abaixo de 0,4 so com GlobalMinPitchScale menor em DefaultEngine.ini.
		Voice->SetPitchMultiplier(FMath::Clamp(Rpm / Layer.Rpm, 0.1f, 3.f));
		Voice->SetVolumeMultiplier(Volume);
	}
	if (!bIsPlayer) return;

	URallyContent* Content = URallyContent::Get(this);
	if (!Content) return;
	const float Speed = Car.SpeedKmh();
	SetLoop(Turbo, Content->Sound(TEXT("L_Turbo")), bWrecked ? 0.f : rally::soundmix::Turbo(Boost) * Spec.Turbo * Master, 0.45f + 0.85f * Boost * (0.6f + 0.4f * Revs), Dt, 14.f);
	SetLoop(Gears, Content->Sound(TEXT("L_Engrenagens")), rally::Clamp01(Speed / 70.f) * (0.016f + 0.020f * Load) * (1.f + 0.8f * Inside) * Master, 0.35f + Speed / 95.f / float(FMath::Max(1, FMath::Abs(Gear))) * 1.6f, Dt);
	// Tirou o pe com a turbina cheia: alivio de pressao.
	if (LastThrottle > 0.6f && Throttle < 0.25f && Dip <= 0.f && Boost > 0.45f && Spec.Turbo > 0.3f)
	{
		OneShot(TEXT("Alivio"), 0.24f * Spec.Turbo * Master, FMath::FRandRange(0.96f, 1.06f));
		LastThrottle = 0.f;
	}
	LastThrottle = rally::MoveTowards(LastThrottle, Throttle, Dt * 6.f);

	const URallySession* Session = URallySession::Get(this);
	const float Draft = Session ? Session->Draft() : 0.f;
	SetLoop(Wind, Content->Sound(TEXT("L_Vento")), rally::soundmix::Wind(rally::Clamp01(Speed / 210.f), Draft, Inside) * rally::soundmix::Under(Duck, 0.7f), 0.78f + Speed / 300.f + Draft * 0.25f, Dt);

	if (Car.Damage().TyreHits > LastTyres) OneShot(TEXT("PneuEstoura"), 0.75f, 1.f);
	LastTyres = Car.Damage().TyreHits;
}

void URallyCarAudio::Road(const ARallyCar& Car, float Dt)
{
	URallyContent* Content = URallyContent::Get(this);
	if (!Content) return;
	const float Speed = Car.SpeedKmh();
	float HardShare = 0.f, SoftShare = 0.f, HardSlide = 0.f, SoftSlide = 0.f, Limping = 0.f;
	rally::soundmix::Loosely Kind = rally::soundmix::Loosely::Gravel;
	for (int32 I = 0; I < 4; I++)
	{
		const FRallyWheelState& W = Car.Wheel(I);
		if (!W.bGrounded) continue;
		const rally::TyreState Tyre = Car.Damage().Tyre(I);
		if (Tyre != rally::TyreState::Fine) Limping = FMath::Max(Limping, Tyre == rally::TyreState::Lost ? 1.f : 0.35f);
		const float Slip = FMath::Abs(W.Slide);
		if (W.Surface == rally::Surface::Asphalt) { HardShare += 0.25f; HardSlide = FMath::Max(HardSlide, Slip); }
		else { SoftShare += 0.25f; SoftSlide = FMath::Max(SoftSlide, Slip); Kind = rally::soundmix::KindOf(W.Surface); }
	}
	const URallySession* Session = URallySession::Get(this);
	const ARallyWorld* Scenery = Session ? Session->Scenery() : nullptr;
	const float Wet = Scenery ? rally::Clamp01(Scenery->Climate().Wet()) : 0.f, Under = rally::soundmix::Under(Duck, 0.6f);
	const FString Loose = Loosely[int32(Kind)];

	SetLoop(Hard, Content->Sound(TEXT("L_Asfalto")), HardShare * rally::soundmix::Asphalt(rally::Clamp01(Speed / 120.f), Wet, Inside) * Under, 0.62f + Speed / 230.f, Dt);
	// A mesma voz serve ao piso solto e a agua do asfalto molhado: raramente aparecem juntos.
	if (SoftShare < 0.3f && HardShare > 0.2f && Wet > 0.15f)
		SetLoop(Soft, Content->Sound(TEXT("L_AsfaltoMolhado")), HardShare * Wet * rally::Clamp01(Speed / 130.f) * 0.50f, 0.80f + Speed / 420.f, Dt);
	else
		SetLoop(Soft, Content->Sound(TEXT("L_Rolar_") + Loose), SoftShare * rally::soundmix::Loose(rally::Clamp01(Speed / 85.f), Inside) * Under, 0.72f + Speed / 260.f, Dt);
	// No asfalto seco a borracha canta; molhado, quase so chia.
	const float Sing = rally::Clamp01((HardSlide - 2.4f) / 7.f) * rally::Clamp01(Speed / 12.f + HardSlide / 14.f);
	SetLoop(Squeal, Content->Sound(TEXT("L_Cantada")), HardShare * rally::soundmix::Squeal(Sing, Wet, Inside) * Under, 0.84f + rally::Clamp01(HardSlide / 22.f) * 0.34f, Dt, 16.f);
	SetLoop(Slide, Content->Sound(TEXT("L_Derrapar_") + Loose), SoftShare * rally::Clamp01((SoftSlide - 1.5f) / 8.f) * 0.72f, 0.82f + rally::Clamp01(SoftSlide / 20.f) * 0.36f, Dt, 14.f);
	SetLoop(Scrape, Content->Sound(TEXT("L_Raspar")), Limping * rally::Clamp01(Speed / 45.f) * 0.40f, 0.8f + Speed / 300.f, Dt, 18.f);

	// Suspensao: a descida que o chao interrompeu de repente, comparada com a media dos ultimos centesimos.
	Thumped -= Dt;
	const float Fall = float(Car.GetVelocity().Z * 0.01), Knock = Fall - LastFall;
	LastFall += Knock * (1.f - FMath::Exp(-Dt * 14.f));
	if (Knock > 0.9f && Knock < 30.f && Thumped <= 0.f && Car.GroundedWheels() > 0)
	{
		Thumped = 0.16f;
		OneShot(TEXT("Suspensao"), rally::Clamp01((Knock - 0.5f) / 4.f) * (0.55f + 0.25f * Inside), FMath::FRandRange(0.86f, 1.12f));
	}
}

void URallyCarAudio::SetLoop(ELoop Which, USoundWave* Sound, float Volume, float Pitch, float Dt, float Quick)
{
	if (!Loops.IsValidIndex(Which) || !Loops[Which]) return;
	UAudioComponent* Voice = Loops[Which];
	float& Now = LoopVolume[Which];
	if (Voice->GetSound() != Sound)
	{
		// O som antigo some antes de o novo entrar.
		if (Now > 0.01f) Volume = 0.f;
		else { Voice->Stop(); Voice->SetSound(Sound); Now = 0.f; }
	}
	Now += (Volume - Now) * (1.f - FMath::Exp(-Dt * Quick));
	const bool bPlaying = Voice->IsPlaying();
	if (Volume < 0.003f && Now < 0.004f) { if (bPlaying) Voice->Stop(); Now = 0.f; return; }
	Voice->SetVolumeMultiplier(Now);
	Voice->SetPitchMultiplier(FMath::Clamp(Pitch, 0.2f, 3.f));
	if (!bPlaying && Sound && Volume > 0.006f) Voice->Play(Sound->Duration * FMath::FRand() * 0.9f);
}

void URallyCarAudio::OneShot(const TCHAR* Name, float Volume, float Pitch, const FVector* Point)
{
	URallyContent* Content = URallyContent::Get(this);
	USoundWave* Sound = Content ? Content->Sound(Name) : nullptr;
	if (!Sound || Volume <= 0.f) return;
	if (bIsPlayer) UGameplayStatics::PlaySound2D(this, Sound, Volume, Pitch, 0.f, nullptr, GetOwner(), false);
	else UGameplayStatics::PlaySoundAtLocation(this, Sound, Point ? *Point : GetComponentLocation(), Volume, Pitch, 0.f, Hearing);
}

void URallyCarAudio::Crash(const FVector& Point, float Change, bool bWood)
{
	if (HitWait > 0.f || Change <= 0.f || (!bIsPlayer && !bRunning)) return;
	HitWait = 0.14f;
	const TCHAR* What = Change > 13.f ? TEXT("Heavy") : Change < 3.5f ? TEXT("Light") : bWood ? TEXT("Wood") : TEXT("Metal");
	if (bIsPlayer) Duck = FMath::Max(Duck, rally::soundmix::Duck(Change));
	OneShot(*FString::Printf(TEXT("Batida_%s_%d"), What, FMath::RandRange(0, 1)), rally::soundmix::Crash(Change), FMath::FRandRange(0.88f, 1.12f), &Point);
	// A forte contra madeira ainda estala a madeira.
	if (bWood && Change > 13.f) OneShot(TEXT("Batida_Wood_0"), 0.4f, 0.9f, &Point);
}
