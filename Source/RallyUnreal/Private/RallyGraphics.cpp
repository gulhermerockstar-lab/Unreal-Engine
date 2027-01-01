#include "RallyGraphics.h"

#include "DynamicRHI.h"
#include "Engine/Engine.h"
#include "Engine/GameInstance.h"
#include "Engine/World.h"
#include "EngineUtils.h"
#include "GameFramework/Pawn.h"
#include "GameFramework/PlayerController.h"
#include "HAL/IConsoleManager.h"
#include "HAL/PlatformFramePacer.h"
#include "HAL/PlatformMemory.h"
#include "HAL/PlatformMisc.h"
#include "Kismet/GameplayStatics.h"
#include "Misc/App.h"
#include "RHI.h"
#include "RHIGlobals.h"
#include "RHIStrings.h"
#include "RallyCarEffects.h"
#include "RallyUnreal.h"
#include "RallyWorld.h"
#include "RenderUtils.h"
#include "Scalability.h"

namespace
{
void Console(const TCHAR* Name, float Value)
{
	if (IConsoleVariable* V = IConsoleManager::Get().FindConsoleVariable(Name)) V->Set(Value, ECVF_SetByGameSetting);
}

rally::DeviceInfo Device()
{
	rally::DeviceInfo D;
	D.Gpu = TCHAR_TO_UTF8(*GRHIAdapterName);
#if PLATFORM_ANDROID
	D.Model = TCHAR_TO_UTF8(*FAndroidMisc::GetDeviceModel());
#endif
	D.MemoryGb = float(double(FPlatformMemory::GetConstants().TotalPhysical) / (1024.0 * 1024.0 * 1024.0));
	D.Cores = FPlatformMisc::NumberOfCores();
	D.Vulkan = RHIGetInterfaceType() == ERHIInterfaceType::Vulkan;
	D.Mobile = PLATFORM_ANDROID || PLATFORM_IOS;
	return D;
}
}

URallyGraphics* URallyGraphics::Get(const UObject* WorldContext)
{
	const UGameInstance* Game = UGameplayStatics::GetGameInstance(WorldContext);
	return Game ? Game->GetSubsystem<URallyGraphics>() : nullptr;
}

void URallyGraphics::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);
	const rally::QualityChoice Choice = rally::DetectQuality(Device());
	Auto.Begin(Choice.Tier, Choice.Fps, true);
	DeviceFps = TargetFps = Choice.Fps;
	Current = ERallyTier(Choice.Tier);
	ThermalHandle = FCoreDelegates::OnTemperatureChange.AddWeakLambda(this, [this](FCoreDelegates::ETemperatureSeverity Severity)
	{
		switch (Severity)
		{
		case FCoreDelegates::ETemperatureSeverity::Good: Thermal = 0; break;
		case FCoreDelegates::ETemperatureSeverity::Bad: Thermal = 1; break;
		case FCoreDelegates::ETemperatureSeverity::Serious: Thermal = 2; break;
		case FCoreDelegates::ETemperatureSeverity::Critical: Thermal = 3; break;
		default: Thermal = -1; break;
		}
	});
	Ticker = FTSTicker::GetCoreTicker().AddTicker(FTickerDelegate::CreateUObject(this, &URallyGraphics::Tick));
	UE_LOG(LogRally, Display, TEXT("Graficos: %s"), *DescribeRenderer());
	Apply();
}

void URallyGraphics::Deinitialize()
{
	FTSTicker::GetCoreTicker().RemoveTicker(Ticker);
	FCoreDelegates::OnTemperatureChange.Remove(ThermalHandle);
	Super::Deinitialize();
}

ERallyTier URallyGraphics::Detect() { return ERallyTier(rally::DetectQuality(Device()).Tier); }

void URallyGraphics::SetTier(int32 Tier)
{
	bAutomatic = Tier < 0;
	const int32 Want = bAutomatic ? int32(Detect()) : FMath::Clamp(Tier, 0, 3);
	Auto.Begin(Want, WantedFps > 0 ? WantedFps : DeviceFps, bAutomatic);
	Current = ERallyTier(Want);
	TargetFps = Auto.Fps();
	Apply();
}

void URallyGraphics::SetFrameRate(int32 Fps)
{
	WantedFps = Fps <= 0 ? 0 : Fps <= 30 ? 30 : 60;
	Auto.Begin(int32(Current), WantedFps > 0 ? WantedFps : DeviceFps, bAutomatic);
	TargetFps = Auto.Fps();
	Apply();
}

bool URallyGraphics::Tick(float Dt)
{
	const float Ms = FMath::Clamp(float(FApp::GetDeltaTime()) * 1000.f, 1.f, 250.f);
	SmoothedMs = FMath::Lerp(SmoothedMs, Ms, 0.08f);
	SmoothedFps = 1000.f / SmoothedMs;
	const UWorld* World = GetGameInstance() ? GetGameInstance()->GetWorld() : nullptr;
	if (!World || World->IsPaused()) return true;
	// Durante a carga do mapa os quadros sao lentos por outro motivo.
	for (TActorIterator<ARallyWorld> It(World); It; ++It) if (!It->IsReady()) return true;
	// Trocar de nivel engasga: so com o carro quase parado.
	const APlayerController* Player = World->GetFirstPlayerController();
	const APawn* Pawn = Player ? Player->GetPawn() : nullptr;
	const bool bStill = !Pawn || Pawn->GetVelocity().SizeSquared() < 200.0 * 200.0;
	if (Auto.Step(Dt, SmoothedMs, Thermal, bStill))
	{
		const bool bTier = int32(Current) != Auto.Tier();
		Current = ERallyTier(Auto.Tier());
		TargetFps = Auto.Fps();
		if (bTier) Apply(); else ApplyPace();
		UE_LOG(LogRally, Display, TEXT("Automatico: nivel %d, resolucao %.0f%%, %d quadros, temperatura %d"), Auto.Tier(), Auto.Resolution(), TargetFps, Thermal);
	}
	return true;
}

/** Resolucao e ritmo: baratos de mudar no meio da corrida. */
void URallyGraphics::ApplyPace()
{
	Console(TEXT("r.ScreenPercentage"), Auto.Resolution());
	Console(TEXT("t.MaxFPS"), float(TargetFps));
	FPlatformRHIFramePacer::SetFramePace(TargetFps);
}

void URallyGraphics::Apply()
{
	const int32 Level = int32(Current);
	// Config/DefaultScalability.ini diz o que cada grupo muda.
	Scalability::FQualityLevels Levels = Scalability::GetQualityLevels();
	Levels.SetFromSingleQualityLevel(rally::QualityOf(Level).Scalability);
	Levels.ResolutionQuality = Auto.Resolution();
	Scalability::SetQualityLevels(Levels);
	// O AndroidScalability.ini da engine passa por cima do arquivo do projeto: estes valem pelo codigo.
	const rally::QualityTable& Q = rally::QualityOf(Level);
	Console(TEXT("r.ShadowQuality"), float(Level));
	Console(TEXT("r.Shadow.MaxCSMResolution"), float(Q.ShadowMap));
	Console(TEXT("r.Shadow.CSM.MaxCascades"), float(Q.Cascades));
	Console(TEXT("r.Shadow.DistanceScale"), 1.f);
	Console(TEXT("r.ViewDistanceScale"), 1.f); // as distancias ja vem da tabela, em ARallyWorld
	Console(TEXT("foliage.DensityScale"), 1.f);
	Console(TEXT("r.BloomQuality"), Q.Bloom ? (Level >= 3 ? 3.f : 2.f) : 0.f);
	Console(TEXT("r.MaxAnisotropy"), Level >= 3 ? 8.f : Level == 2 ? 4.f : Level == 1 ? 2.f : 1.f);
	ApplyPace();

	const UWorld* World = GetGameInstance() ? GetGameInstance()->GetWorld() : nullptr;
	if (!World) return;
	for (TActorIterator<ARallyWorld> It(World); It; ++It) It->ApplyQuality(Level);
	for (TActorIterator<AActor> It(World); It; ++It)
		if (URallyCarEffects* Effects = It->FindComponentByClass<URallyCarEffects>()) Effects->SetBudget(rally::QualityOf(Level).Puffs);
}

/** Pergunta a engine pela plataforma de shader que esta rodando; no renderizador Mobile comum a resposta e nao. */
bool URallyGraphics::SupportsLumen()
{
	return GMaxRHIFeatureLevel >= ERHIFeatureLevel::SM5 && DoesPlatformSupportLumenGI(GMaxRHIShaderPlatform);
}

bool URallyGraphics::SupportsNanite()
{
	return GMaxRHIFeatureLevel >= ERHIFeatureLevel::SM5 && DoesRuntimeSupportNanite(GMaxRHIShaderPlatform, true, true);
}

FString URallyGraphics::DescribeRenderer()
{
	const rally::DeviceInfo D = Device();
	return FString::Printf(TEXT("%s, %s, %s, %.1f GB, Lumen %s, Nanite %s"), GDynamicRHI ? GDynamicRHI->GetName() : TEXT("sem RHI"), *LexToString(GMaxRHIFeatureLevel), *GRHIAdapterName, D.MemoryGb,
		SupportsLumen() ? TEXT("sim") : TEXT("nao"), SupportsNanite() ? TEXT("sim") : TEXT("nao"));
}
