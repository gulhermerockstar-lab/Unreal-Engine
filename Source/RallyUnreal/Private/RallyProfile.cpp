#include "RallyProfile.h"

#include "Engine/Engine.h"
#include "Engine/GameInstance.h"
#include "Engine/World.h"
#include "HAL/FileManager.h"
#include "Misc/CoreDelegates.h"
#include "Misc/FileHelper.h"
#include "Misc/Paths.h"
#include "RallyContent.h"
#include "RallyUnreal.h"

namespace
{
FString SavePath(const TCHAR* Ending) { return FPaths::ProjectSavedDir() / (FString(TEXT("Rally/progresso")) + Ending); }

bool ReadSave(const FString& Path, rally::Prefs& Into)
{
	TArray<uint8> Bytes;
	if (!FFileHelper::LoadFileToArray(Bytes, *Path, FILEREAD_Silent)) return false;
	return Into.Decode(std::string(reinterpret_cast<const char*>(Bytes.GetData()), static_cast<size_t>(Bytes.Num())));
}
}

URallyProfile* URallyProfile::Get(const UObject* WorldContext)
{
	const UWorld* World = GEngine ? GEngine->GetWorldFromContextObject(WorldContext, EGetWorldErrorMode::ReturnNull) : nullptr;
	UGameInstance* Game = World ? World->GetGameInstance() : nullptr;
	return Game ? Game->GetSubsystem<URallyProfile>() : nullptr;
}

void URallyProfile::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);
	Collection.InitializeDependency(URallyContent::StaticClass());
	Load();
	BackgroundHandle = FCoreDelegates::ApplicationWillEnterBackgroundDelegate.AddUObject(this, &URallyProfile::HandleBackground);
}

void URallyProfile::Deinitialize()
{
	FCoreDelegates::ApplicationWillEnterBackgroundDelegate.Remove(BackgroundHandle);
	Data.Flush();
	Write();
	Data.OnCommit = nullptr;
	Data.OnReplaced = nullptr;
	Super::Deinitialize();
}

void URallyProfile::HandleBackground()
{
	// O Android pode encerrar o processo depois daqui, sem outro aviso.
	Data.Flush();
	Write();
}

void URallyProfile::Commit()
{
	Data.Touch();
}

rally::CarSpec URallyProfile::SpecOf(int32 Car) const
{
	const std::vector<rally::CarSpec>& Cars = Data.Cars();
	return Car >= 0 && Car < static_cast<int32>(Cars.size()) ? Data.Spec(Car) : rally::CarSpec();
}

void URallyProfile::Load()
{
	const URallyContent* Content = GetGameInstance()->GetSubsystem<URallyContent>();
	const FString Main = SavePath(TEXT(".sav")), Backup = SavePath(TEXT(".bak"));
	bMainGood = ReadSave(Main, Data.Store);
	if (!bMainGood)
	{
		const bool bDamaged = IFileManager::Get().FileExists(*Main);
		if (ReadSave(Backup, Data.Store)) UE_LOG(LogRally, Warning, TEXT("Progresso principal ausente ou estragado; usada a copia de seguranca."));
		// Guarda o estragado para exame, em vez de gravar por cima.
		if (bDamaged) IFileManager::Get().Move(*SavePath(TEXT(".estragado")), *Main, true, true);
	}
	Data.Load(Content->Cars(), Content->Maps());
	Data.OnCommit = [this]
	{
		++Changes;
		Write();
		OnChanged.Broadcast();
	};
}

bool URallyProfile::Write() const
{
	const FString Main = SavePath(TEXT(".sav")), Backup = SavePath(TEXT(".bak")), Fresh = SavePath(TEXT(".tmp"));
	const std::string Text = Data.Store.Encode();
	const TArrayView<const uint8> Bytes(reinterpret_cast<const uint8*>(Text.data()), static_cast<int32>(Text.size()));
	rally::Prefs Again;
	// Escreve ao lado, confere, e so entao troca: cair a energia no meio deixa ao menos um arquivo inteiro.
	if (!FFileHelper::SaveArrayToFile(Bytes, *Fresh) || !ReadSave(Fresh, Again))
	{
		UE_LOG(LogRally, Error, TEXT("Nao foi possivel gravar o progresso em %s"), *Fresh);
		return false;
	}
	if (bMainGood) IFileManager::Get().Move(*Backup, *Main, true, true);
	bMainGood = IFileManager::Get().Move(*Main, *Fresh, true, true);
	if (!bMainGood) UE_LOG(LogRally, Error, TEXT("Nao foi possivel trocar o arquivo de progresso."));
	return bMainGood;
}
