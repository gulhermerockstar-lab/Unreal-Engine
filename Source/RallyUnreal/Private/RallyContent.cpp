#include "RallyContent.h"

#include "Engine/Engine.h"
#include "Engine/GameInstance.h"
#include "Engine/StaticMesh.h"
#include "Engine/Texture2D.h"
#include "Engine/World.h"
#include "Materials/MaterialInterface.h"
#include "Misc/FileHelper.h"
#include "Misc/PackageName.h"
#include "Misc/Paths.h"
#include "Rally/Json.h"
#include "RallyUnreal.h"
#include "Sound/SoundWave.h"

#include UE_INLINE_GENERATED_CPP_BY_NAME(RallyContent)

namespace
{
/** Arquivo de Content/Data, dentro do pacote do jogo. */
bool ReadData(const FString& Name, TArray<uint8>& Out)
{
	return FFileHelper::LoadFileToArray(Out, *(FPaths::ProjectContentDir() / TEXT("Data") / Name));
}

bool ReadText(const FString& Name, std::string& Out)
{
	TArray<uint8> Bytes;
	if (!ReadData(Name, Bytes)) return false;
	Out.assign(reinterpret_cast<const char*>(Bytes.GetData()), size_t(Bytes.Num()));
	return true;
}

template <class T>
T* LoadGenerated(TMap<FString, TObjectPtr<UObject>>& Cache, const FString& Folder, const FString& Name)
{
	const FString Path = TEXT("/Game/Gerado/") + Folder + Name;
	if (const TObjectPtr<UObject>* Known = Cache.Find(Path)) return Cast<T>(Known->Get());
	T* Asset = nullptr;
	if (FPackageName::DoesPackageExist(Path)) Asset = LoadObject<T>(nullptr, *(Path + TEXT(".") + FPaths::GetBaseFilename(Name)));
	// O que falta tambem e lembrado: avisa uma vez e nao procura no disco a cada quadro.
	if (!Asset) UE_LOG(LogRally, Warning, TEXT("Asset ausente: %s"), *Path);
	Cache.Add(Path, Asset);
	return Asset;
}
}

void URallyContent::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);
	std::string Text, Why;
	const auto Complain = [this, &Why](const TCHAR* File)
	{
		if (!LoadError.IsEmpty()) return;
		LoadError = FString::Printf(TEXT("%s: %s"), File, Why.empty() ? TEXT("arquivo ausente") : UTF8_TO_TCHAR(Why.c_str()));
		UE_LOG(LogRally, Error, TEXT("Dados do jogo: %s"), *LoadError);
	};
	if (!ReadText(TEXT("cars.json"), Text) || !rally::LoadCars(Text, CarList, Why)) Complain(TEXT("cars.json"));
	Why.clear();
	if (!ReadText(TEXT("maps.json"), Text) || !rally::LoadMaps(Text, MapList, Why)) Complain(TEXT("maps.json"));
}

URallyContent* URallyContent::Get(const UObject* WorldContext)
{
	const UWorld* World = GEngine && WorldContext ? GEngine->GetWorldFromContextObject(WorldContext, EGetWorldErrorMode::ReturnNull) : nullptr;
	const UGameInstance* Game = World ? World->GetGameInstance() : WorldContext ? WorldContext->GetTypedOuter<UGameInstance>() : nullptr;
	return Game ? Game->GetSubsystem<URallyContent>() : nullptr;
}

int32 URallyContent::FindCar(const FString& Key) const
{
	for (size_t I = 0; I < CarList.size(); I++) if (Key == UTF8_TO_TCHAR(CarList[I].Key.c_str())) return int32(I);
	return INDEX_NONE;
}

int32 URallyContent::FindMap(const FString& Key) const
{
	for (size_t I = 0; I < MapList.size(); I++) if (Key == UTF8_TO_TCHAR(MapList[I].Key.c_str())) return int32(I);
	return INDEX_NONE;
}

TSharedPtr<const rally::Track> URallyContent::LoadTrack(const FString& MapKey)
{
	// Mudar de mapa solta as malhas dos outros, para nao somar cenarios na memoria do celular. Quem ainda as usa as mantem vivas.
	const FString Scenery = TEXT("/Game/Gerado/Maps/"), Plants = TEXT("/Game/Gerado/Plants/");
	for (auto It = Cache.CreateIterator(); It; ++It)
	{
		const bool bMap = It.Key().StartsWith(Scenery) && !It.Key().StartsWith(Scenery + MapKey + TEXT("/"));
		const bool bPlant = It.Key().StartsWith(Plants) && !It.Key().StartsWith(Plants + TEXT("SM_") + MapKey + TEXT("_"));
		if (bMap || bPlant) It.RemoveCurrent();
	}

	if (const TSharedPtr<const rally::Track>* Known = Tracks.Find(MapKey)) return *Known;
	TArray<uint8> Bytes;
	std::string Why;
	TSharedRef<rally::Track> Track = MakeShared<rally::Track>();
	if (!ReadData(TEXT("tracks") / MapKey + TEXT(".rtrk"), Bytes)) Why = "arquivo ausente";
	if (!Why.empty() || !rally::Track::Read(Bytes.GetData(), size_t(Bytes.Num()), *Track, Why))
	{
		UE_LOG(LogRally, Error, TEXT("Estrada %s: %s"), *MapKey, UTF8_TO_TCHAR(Why.c_str()));
		return nullptr;
	}
	return Tracks.Add(MapKey, Track);
}

UStaticMesh* URallyContent::Mesh(const FString& Path) { return LoadGenerated<UStaticMesh>(Cache, FString(), Path); }

USoundWave* URallyContent::Sound(const FString& Name) { return LoadGenerated<USoundWave>(Cache, TEXT("Audio/"), Name); }

UTexture2D* URallyContent::Texture(const FString& Name) { return LoadGenerated<UTexture2D>(Cache, TEXT("Textures/"), Name); }

UMaterialInterface* URallyContent::Material(const FString& Name)
{
	return LoadGenerated<UMaterialInterface>(Cache, TEXT("Materials/"), Name.StartsWith(TEXT("M_")) ? Name : TEXT("M_") + Name);
}
