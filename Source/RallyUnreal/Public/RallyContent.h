#pragma once

#include "CoreMinimal.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "Rally/CarSpec.h"
#include "Rally/MapInfo.h"
#include "Rally/Track.h"
#include "RallyContent.generated.h"

class UStaticMesh;
class USoundWave;
class UTexture2D;
class UMaterialInterface;

/** Dados e assets exportados do jogo original. Dono: migracao. */
UCLASS()
class RALLYUNREAL_API URallyContent : public UGameInstanceSubsystem
{
	GENERATED_BODY()
public:
	virtual void Initialize(FSubsystemCollectionBase& Collection) override;
	static URallyContent* Get(const UObject* WorldContext);

	/** Lidos de Content/Data. Vazios so se a exportacao faltou: nesse caso LoadError explica. */
	const std::vector<rally::CarSpec>& Cars() const { return CarList; }
	const std::vector<rally::MapInfo>& Maps() const { return MapList; }
	int32 FindCar(const FString& Key) const;
	int32 FindMap(const FString& Key) const;
	FString LoadError;

	/** Carrega (ou devolve do cache) Content/Data/tracks/<chave>.rtrk. */
	TSharedPtr<const rally::Track> LoadTrack(const FString& MapKey);

	/** Caminhos relativos a /Game/Gerado, ex.: "Cars/SM_compacto_Body". Carga sincrona; nullptr se nao existir. */
	UStaticMesh* Mesh(const FString& Path);
	USoundWave* Sound(const FString& Name);
	UTexture2D* Texture(const FString& Name);
	UMaterialInterface* Material(const FString& Name);

private:
	std::vector<rally::CarSpec> CarList;
	std::vector<rally::MapInfo> MapList;
	TMap<FString, TSharedPtr<const rally::Track>> Tracks;
	UPROPERTY() TMap<FString, TObjectPtr<UObject>> Cache;
};
