#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "Async/Future.h"
#include "Containers/BitArray.h"
#include "Rally/Track.h"
#include "Rally/Climate.h"
#include "Rally/Json.h"
#include "RallyWorld.generated.h"

class UDirectionalLightComponent;
class USkyLightComponent;
class UExponentialHeightFogComponent;
class UHierarchicalInstancedStaticMeshComponent;
class UInstancedStaticMeshComponent;
class UMaterialInstanceDynamic;
class UMaterialInterface;
class UMaterialParameterCollection;
class UPointLightComponent;
class UPostProcessComponent;
class URallyPrecipitation;
class UStaticMesh;
class UStaticMeshComponent;
class UTexture2D;
struct FStreamableHandle;

/** Cenario, ceu, clima e iluminacao de um mapa. Dono: graficos. */
UCLASS()
class RALLYUNREAL_API ARallyWorld : public AActor
{
	GENERATED_BODY()
public:
	ARallyWorld();
	virtual void Tick(float DeltaSeconds) override;
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;

	/** Comeca a montar o mapa aos poucos; Progress() vai de 0 a 1 e IsReady() avisa o fim. Pedir o mapa que ja esta montado so o conserta. */
	void Load(const FString& MapKey, TSharedPtr<const rally::Track> Track);
	float Progress() const { return LoadProgress; }
	bool IsReady() const { return LoadProgress >= 1.f; }
	/** Explica por que o cenario nao apareceu; vazio se deu certo. */
	FString LoadError;

	/** 0 automatico, depois limpo, nublado, chuva, tempestade, neblina, neve. */
	void SetWeather(int32 Mode);
	/** 0 automatico, depois manha, dia, entardecer, noite, ciclo. */
	void SetClock(int32 Mode);
	const rally::Climate& Climate() const { return Weather; }
	float Night() const;
	/** Mapa montado agora; nullptr antes do primeiro Load. */
	const rally::MapInfo* Map() const { return bHasMap ? &Info : nullptr; }

	/** Quebra o que o carro atropelou, se cede com essa energia. Devolve a velocidade (m/s) que o carro perde; <0 se e firme. */
	float TryBreak(const FHitResult& Hit, const FVector& CarVelocity, float CarMass);
	/** Conserta o mapa (nova largada). */
	void RestoreAll();

	/** Aplicada por URallyGraphics. */
	void ApplyQuality(int32 Tier);

private:
	enum class EStage : uint8 { Empty, Reading, Streaming, Building, Ready };
	struct FData { rally::WorldData World; FString Error; };
	struct FShard { FVector Velocity = FVector::ZeroVector, Spin = FVector::ZeroVector; float Life = 0.f; bool bResting = false; };

	void Clear();
	void StartStreaming();
	void Build(double Until);
	void BuildPiece(const rally::WorldPiece& Piece);
	void BuildPlants(const rally::PlantKind& Kind);
	void BuildBoxes();
	void SetRange(UStaticMeshComponent* Part, float Metres) const;
	void SetPlantRange(UHierarchicalInstancedStaticMeshComponent* Plant, bool bTree) const;
	UStaticMesh* FindMesh(const std::string& Path) const;
	UMaterialInterface* MaterialFor(UMaterialInterface* Base, rally::Surface Floor);
	void Fill(UMaterialInstanceDynamic* Mid, const FString& Name, rally::Surface Floor) const;
	void StepSky(float Dt);
	void StepShards(float Dt);
	void StepLamps(const FVector& Eye);
	void PushGlobals();
	void Throw(const rally::BreakableItem& Item, const FVector& CarVelocity);
	void PaintBroken();

	FString Key;
	TSharedPtr<const rally::Track> Road;
	rally::MapInfo Info;
	rally::Climate Weather;
	bool bHasMap = false;
	float LoadProgress = 0.f;
	EStage Stage = EStage::Empty;
	TFuture<TSharedPtr<FData>> Reading;
	TSharedPtr<FData> Data;
	TSharedPtr<FStreamableHandle> Streaming;
	int32 NextPiece = 0, NextPlant = 0;

	// Quebraveis: cada caixa e uma instancia invisivel que so colide.
	TArray<int32> BoxOwner;  // instancia -> posicao em Data->World.Breakables
	TArray<int32> FirstBox;  // quebravel -> primeira instancia
	TArray<FTransform> BoxPlaces;
	TBitArray<> Broken;
	TArray<uint8> BrokenPixels;
	TArray<FShard> Shards;
	int32 NextShard = 0;
	bool bBrokenDirty = false;

	// Ceu mostrado: duas fotos e a mistura, que anda devagar quando o clima salta.
	int32 PhotoA = -1, PhotoB = -1;
	float PhotoMix = 1.f, SinceCapture = 0.f, LampWait = 0.f, GroundWait = 0.f, GroundZ = 0.f, CapturedLight = -1.f;
	FVector LastEye = FVector::ZeroVector;
	int32 TierNow = 2;

	UPROPERTY() TObjectPtr<USceneComponent> Base;
	UPROPERTY() TObjectPtr<UDirectionalLightComponent> Sun;
	UPROPERTY() TObjectPtr<USkyLightComponent> SkyLight;
	UPROPERTY() TObjectPtr<UExponentialHeightFogComponent> Fog;
	UPROPERTY() TObjectPtr<UPostProcessComponent> Lens;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> Dome;
	UPROPERTY() TObjectPtr<URallyPrecipitation> Precipitation;
	UPROPERTY() TObjectPtr<UInstancedStaticMeshComponent> Firm;
	UPROPERTY() TObjectPtr<UInstancedStaticMeshComponent> Weak;
	UPROPERTY() TObjectPtr<UStaticMesh> Cube;
	UPROPERTY() TObjectPtr<UMaterialParameterCollection> Globals;
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> DomeMid;
	UPROPERTY() TObjectPtr<UTexture2D> BrokenMap;
	UPROPERTY() TMap<FString, TObjectPtr<UMaterialInstanceDynamic>> Materials;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> MeshParts;
	UPROPERTY() TArray<TObjectPtr<UHierarchicalInstancedStaticMeshComponent>> Plants;
	UPROPERTY() TArray<TObjectPtr<UStaticMeshComponent>> ShardParts;
	UPROPERTY() TArray<TObjectPtr<UPointLightComponent>> Lamps;
	TArray<float> PartRange;   // alcance de cada malha, em metros (0 = sempre)
	TArray<bool> PlantIsTree;
};
