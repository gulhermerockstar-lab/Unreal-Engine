#pragma once

#include "CoreMinimal.h"
#include "Containers/Ticker.h"
#include "Rally/Quality.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "RallyGraphics.generated.h"

UENUM()
enum class ERallyTier : uint8 { Low, Medium, High, Ultra };

/** Qualidade grafica: niveis, deteccao, resolucao dinamica, temperatura. Dono: graficos. */
UCLASS()
class RALLYUNREAL_API URallyGraphics : public UGameInstanceSubsystem
{
	GENERATED_BODY()
public:
	static URallyGraphics* Get(const UObject* WorldContext);
	virtual void Initialize(FSubsystemCollectionBase& Collection) override;
	virtual void Deinitialize() override;

	/** -1 = automatico. */
	void SetTier(int32 Tier);
	ERallyTier Tier() const { return Current; }
	bool IsAutomatic() const { return bAutomatic; }
	static ERallyTier Detect();
	/** 30 ou 60; 0 = automatico conforme o aparelho. */
	void SetFrameRate(int32 Fps);
	int32 FrameRate() const { return TargetFps; }
	float Fps() const { return SmoothedFps; }
	float FrameMs() const { return SmoothedMs; }
	/** Lumen e Nanite: so quando a plataforma e o RHI ativos realmente suportam. */
	static bool SupportsLumen();
	static bool SupportsNanite();
	static FString DescribeRenderer();

private:
	bool Tick(float Dt);
	void Apply();
	void ApplyPace();
	FTSTicker::FDelegateHandle Ticker;
	FDelegateHandle ThermalHandle;
	rally::AutoQuality Auto;
	ERallyTier Current = ERallyTier::Medium;
	bool bAutomatic = true;
	int32 TargetFps = 60, DeviceFps = 60, WantedFps = 0, Thermal = -1; // WantedFps 0 = o do aparelho
	float SmoothedFps = 60.f, SmoothedMs = 16.7f;
};
