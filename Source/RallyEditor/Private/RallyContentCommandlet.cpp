#include "RallyContentCommandlet.h"

#include "AssetCompilingManager.h"
#include "AssetRegistry/AssetRegistryModule.h"
#include "Audio.h"
#include "Engine/CollisionProfile.h"
#include "Engine/StaticMesh.h"
#include "Engine/StaticMeshSourceData.h"
#include "Engine/Texture2D.h"
#include "HAL/FileManager.h"
#include "ImageCore.h"
#include "ImageUtils.h"
#include "Materials/Material.h"
#include "MaterialDomain.h"
#include "MeshDescription.h"
#include "Misc/FileHelper.h"
#include "Misc/PackageName.h"
#include "Misc/Paths.h"
#include "PhysicsEngine/BodySetup.h"
#include "RallyMaterials.h"
#include "Rally/RmshFile.h"
#include "Sound/SoundWave.h"
#include "StaticMeshAttributes.h"
#include "UObject/Package.h"
#include "UObject/SavePackage.h"

#include UE_INLINE_GENERATED_CPP_BY_NAME(RallyContentCommandlet)

DEFINE_LOG_CATEGORY_STATIC(LogRallyContent, Log, All);

namespace
{
/** Malhas por lote: construir em paralelo, gravar e soltar a memoria. */
constexpr int32 MeshBatch = 96;

enum class ESolid : uint8 { None, Complex, Trunk, Box };

/** O que colide pela propria malha; os enfeites colidem pelas caixas de worlds/<mapa>.json. */
ESolid SolidOf(const FString& Folder, const FString& Name, bool bTree)
{
	if (Folder.StartsWith(TEXT("Maps/")))
	{
		const bool bSolid = Name.StartsWith(TEXT("R_")) || Name == TEXT("Streets") || Name.EndsWith(TEXT("_Ground")) || Name.EndsWith(TEXT("_City")) || Name.EndsWith(TEXT("_Rocks"));
		return bSolid ? ESolid::Complex : ESolid::None;
	}
	if (Folder == TEXT("Plants")) return bTree ? ESolid::Trunk : ESolid::None;
	return Folder == TEXT("Props") ? ESolid::Box : ESolid::None;
}

/** Distancia (cm) em que o nivel de detalhe entra, medida a partir da borda da malha. */
float SwapDistance(const FString& Folder, int32 Lod)
{
	if (Folder == TEXT("Cars")) return 3000.f;
	if (Folder == TEXT("Plants")) return Lod == 1 ? 4500.f : 13000.f;
	return 17000.f;
}

bool IsWide(const rally::RmshFile& File)
{
	for (const rally::RmshVertex& V : File.Vertices)
	{
		if (FMath::Abs(V.Uv0[0]) > 4.f || FMath::Abs(V.Uv0[1]) > 4.f || V.Uv1[0] > 1000.f) return true;
	}
	return false;
}

void Fill(FMeshDescription& Mesh, const rally::RmshFile& File)
{
	FStaticMeshAttributes Attributes(Mesh);
	Attributes.Register();
	TVertexAttributesRef<FVector3f> Positions = Attributes.GetVertexPositions();
	TVertexInstanceAttributesRef<FVector3f> Normals = Attributes.GetVertexInstanceNormals(), Tangents = Attributes.GetVertexInstanceTangents();
	TVertexInstanceAttributesRef<float> Signs = Attributes.GetVertexInstanceBinormalSigns();
	TVertexInstanceAttributesRef<FVector4f> Colors = Attributes.GetVertexInstanceColors();
	TVertexInstanceAttributesRef<FVector2f> Uvs = Attributes.GetVertexInstanceUVs();
	TPolygonGroupAttributesRef<FName> Slots = Attributes.GetPolygonGroupMaterialSlotNames();
	Uvs.SetNumChannels(2);

	const int32 Count = int32(File.Vertices.size());
	Mesh.ReserveNewVertices(Count);
	Mesh.ReserveNewVertexInstances(Count);
	Mesh.ReserveNewTriangles(int32(File.Indices.size() / 3));
	Mesh.ReserveNewPolygons(int32(File.Indices.size() / 3));
	Mesh.ReserveNewEdges(int32(File.Indices.size()));

	TArray<FVertexInstanceID> Corners;
	Corners.Reserve(Count);
	for (const rally::RmshVertex& V : File.Vertices)
	{
		const FVertexID Vertex = Mesh.CreateVertex();
		Positions[Vertex] = FVector3f(V.Position[0], V.Position[1], V.Position[2]);
		const FVertexInstanceID Corner = Mesh.CreateVertexInstance(Vertex);
		const FVector3f Normal(V.Normal[0], V.Normal[1], V.Normal[2]);
		// Os materiais fazem o relevo em espaco do mundo: basta uma tangente qualquer, perpendicular.
		const FVector3f Side = FMath::Abs(Normal.Z) < 0.9f ? FVector3f(0.f, 0.f, 1.f) : FVector3f(1.f, 0.f, 0.f);
		Normals[Corner] = Normal;
		Tangents[Corner] = FVector3f::CrossProduct(Side, Normal).GetSafeNormal();
		Signs[Corner] = 1.f;
		// A construcao da malha converte a cor para sRGB. Desfazer aqui faz os bytes do arquivo chegarem iguais ao material.
		Colors[Corner] = FVector4f(FLinearColor(FColor(V.Color[0], V.Color[1], V.Color[2], V.Color[3])));
		Uvs.Set(Corner, 0, FVector2f(V.Uv0[0], V.Uv0[1]));
		Uvs.Set(Corner, 1, FVector2f(V.Uv1[0], V.Uv1[1]));
		Corners.Add(Corner);
	}
	for (const rally::RmshSection& Section : File.Sections)
	{
		const FPolygonGroupID Group = Mesh.CreatePolygonGroup();
		Slots[Group] = FName(UTF8_TO_TCHAR(Section.Material.c_str()));
		for (uint32 I = Section.First; I + 2 < Section.First + Section.Count; I += 3)
		{
			const FVertexInstanceID Triangle[3] = {Corners[int32(File.Indices[I])], Corners[int32(File.Indices[I + 1])], Corners[int32(File.Indices[I + 2])]};
			Mesh.CreateTriangle(Group, MakeArrayView(Triangle, 3));
		}
	}
}

/** "compacto_BodyLod" -> "compacto_Body", 1; "neve_0_Lod2" -> "neve_0", 2; outros -> o proprio nome, 0. */
int32 SplitLod(const FString& File, FString& Base)
{
	Base = File;
	int32 Lod = 1;
	if (Base.EndsWith(TEXT("Lod2"), ESearchCase::CaseSensitive)) { Lod = 2; Base.LeftChopInline(4); }
	else if (Base.EndsWith(TEXT("Lod"), ESearchCase::CaseSensitive)) Base.LeftChopInline(3);
	else return 0;
	Base.RemoveFromEnd(TEXT("_"));
	return Lod;
}
}

URallyContentCommandlet::URallyContentCommandlet()
{
	IsClient = false;
	IsServer = false;
	IsEditor = true;
	LogToConsole = true;
}

int32 URallyContentCommandlet::Main(const FString& Params)
{
	Source = FPaths::ConvertRelativePathToFull(FPaths::ProjectDir() / TEXT("SourceArt"));
	if (!IFileManager::Get().DirectoryExists(*Source))
	{
		UE_LOG(LogRallyContent, Error, TEXT("Falta %s. Rode antes: bash Tools/Exporter/run.sh"), *Source);
		return 1;
	}
	FString Parts;
	FParse::Value(*Params, TEXT("Partes="), Parts);
	const auto Wants = [&Parts](const TCHAR* Part) { return Parts.IsEmpty() || Parts.Contains(Part); };
	const double Start = FPlatformTime::Seconds();
	if (Wants(TEXT("texturas"))) ImportTextures();
	if (Wants(TEXT("sons"))) ImportSounds();
	if (Wants(TEXT("materiais"))) RallyMaterials::BuildAll();
	if (Wants(TEXT("malhas"))) ImportMeshes();
	FAssetCompilingManager::Get().FinishAllCompilation();
	UE_LOG(LogRallyContent, Display, TEXT("RallyContent: %d assets gravados, %d falhas, %.0f s"), Saved, Failures, FPlatformTime::Seconds() - Start);
	return Failures == 0 && Saved > 0 ? 0 : 1;
}

void URallyContentCommandlet::Fail(const FString& Why)
{
	Failures++;
	UE_LOG(LogRallyContent, Error, TEXT("%s"), *Why);
}

UPackage* URallyContentCommandlet::NewPackage(const FString& Folder, const FString& Name) const
{
	UPackage* Package = CreatePackage(*FString::Printf(TEXT("/Game/Gerado/%s/%s"), *Folder, *Name));
	// Sem carregar o que havia no disco: o asset e sempre refeito por inteiro.
	Package->MarkAsFullyLoaded();
	return Package;
}

void URallyContentCommandlet::Save(UObject* Asset)
{
	UPackage* Package = Asset->GetOutermost();
	FAssetRegistryModule::AssetCreated(Asset);
	Package->MarkPackageDirty();
	FSavePackageArgs Args;
	Args.TopLevelFlags = RF_Public | RF_Standalone;
	const FString File = FPackageName::LongPackageNameToFilename(Package->GetName(), FPackageName::GetAssetPackageExtension());
	if (UPackage::SavePackage(Package, Asset, *File, Args)) Saved++;
	else Fail(FString::Printf(TEXT("Nao foi possivel gravar %s"), *File));
}

// ------------------------------------------------------------ texturas
void URallyContentCommandlet::ImportTextures()
{
	TArray<FString> Files;
	IFileManager::Get().FindFiles(Files, *(Source / TEXT("Textures")), nullptr);
	TArray<UTexture2D*> Made;
	for (const FString& File : Files)
	{
		const FString Name = FPaths::GetBaseFilename(File), Path = Source / TEXT("Textures") / File;
		FImage Image;
		if (!FImageUtils::LoadImage(*Path, Image)) { Fail(TEXT("Imagem ilegivel: ") + Path); continue; }
		Image.ChangeFormat(ERawImageFormat::BGRA8, EGammaSpace::sRGB); // mesma curva dos dois lados: os bytes nao mudam

		UTexture2D* Texture = NewObject<UTexture2D>(NewPackage(TEXT("Textures"), Name), *Name, RF_Public | RF_Standalone);
		Texture->PreEditChange(nullptr);
		Texture->Source.Init(Image);
		Texture->SetModernSettingsForNewOrChangedTexture();
		const bool bSky = Name.StartsWith(TEXT("Ceu_")), bLeaf = Name == TEXT("Galho") || Name == TEXT("Folhas") || Name == TEXT("Capim") || Name == TEXT("ArvoresAoLonge");
		const bool bSprite = Name == TEXT("Nuvem") || Name == TEXT("Floco");
		// Numeros, e nao cores: relevo, ruido, foto dividida pela media e ceu codificado.
		const bool bData = bSky || Name.EndsWith(TEXT("Relevo")) || Name == TEXT("Neve") || Name == TEXT("Gelo") || Name == TEXT("Banda") || Name == TEXT("Rocha") || Name == TEXT("Parede");
		Texture->SRGB = !bData;
		Texture->CompressionSettings = TC_Default;
		Texture->MaxTextureSize = bSky ? 2048 : 1024;
		Texture->AddressX = bLeaf || bSprite ? TA_Clamp : TA_Wrap;
		Texture->AddressY = bLeaf || bSprite || bSky ? TA_Clamp : TA_Wrap;
		if (bLeaf)
		{
			// A folhagem nao some ao longe.
			Texture->bDoScaleMipsForAlphaCoverage = true;
			Texture->AlphaCoverageThresholds = FVector4(0.0, 0.0, 0.0, 0.4);
		}
		Texture->PostEditChange();
		Made.Add(Texture);
	}
	FAssetCompilingManager::Get().FinishAllCompilation();
	for (UTexture2D* Texture : Made) Save(Texture);
	UE_LOG(LogRallyContent, Display, TEXT("Texturas: %d"), Made.Num());
	if (Made.Num() == 0) Fail(TEXT("SourceArt/Textures esta vazia"));
}

// ------------------------------------------------------------ sons
void URallyContentCommandlet::ImportSounds()
{
	TArray<FString> Files;
	IFileManager::Get().FindFiles(Files, *(Source / TEXT("Audio") / TEXT("*.wav")), true, false);
	int32 Made = 0;
	for (const FString& File : Files)
	{
		const FString Name = FPaths::GetBaseFilename(File), Path = Source / TEXT("Audio") / File;
		TArray<uint8> Bytes;
		FWaveModInfo Info;
		FString Why;
		if (!FFileHelper::LoadFileToArray(Bytes, *Path) || !Info.ReadWaveInfo(Bytes.GetData(), Bytes.Num(), &Why) || *Info.pBitsPerSample != 16 || *Info.pChannels < 1 || *Info.pChannels > 2)
		{
			Fail(FString::Printf(TEXT("Som ilegivel: %s %s"), *Path, *Why));
			continue;
		}
		const int32 Channels = *Info.pChannels, Frames = int32(Info.SampleDataSize / (2u * uint32(Channels))), Rate = int32(*Info.pSamplesPerSec);
		if (Frames < 1 || Rate < 1) { Fail(TEXT("Som vazio: ") + Path); continue; }

		USoundWave* Sound = NewObject<USoundWave>(NewPackage(TEXT("Audio"), Name), *Name, RF_Public | RF_Standalone);
		Sound->RawData.UpdatePayload(FSharedBuffer::Clone(Bytes.GetData(), uint64(Bytes.Num())), Sound);
		Sound->Duration = float(Frames) / float(Rate);
		Sound->SetImportedSampleRate(uint32(Rate));
		Sound->SetSampleRate(uint32(Rate));
		Sound->NumChannels = Channels;
		Sound->TotalSamples = float(Frames);
		Sound->bLooping = Name.StartsWith(TEXT("L_"));
		if (Name.StartsWith(TEXT("L_Musica_")))
		{
			Sound->SetSoundAssetCompressionType(ESoundAssetCompressionType::BinkAudio, false);
			Sound->LoadingBehavior = ESoundWaveLoadingBehavior::LoadOnDemand;
		}
		else
		{
			// Curtos e tocados muitos ao mesmo tempo: leves de decodificar e sempre na memoria, para as camadas do motor largarem juntas.
			Sound->SetSoundAssetCompressionType(ESoundAssetCompressionType::ADPCM, false);
			Sound->LoadingBehavior = ESoundWaveLoadingBehavior::ForceInline;
		}
		// Uma camada muda do motor continua andando, para voltar no mesmo ponto do ciclo.
		if (Name.StartsWith(TEXT("L_Motor_"))) Sound->VirtualizationMode = EVirtualizationMode::PlayWhenSilent;
		Sound->InvalidateCompressedData(true);
		Save(Sound);
		Made++;
	}
	UE_LOG(LogRallyContent, Display, TEXT("Sons: %d"), Made);
	if (Made == 0) Fail(TEXT("SourceArt/Audio esta vazia"));
}

// ------------------------------------------------------------ malhas
UMaterialInterface* URallyContentCommandlet::FindMaterial(const FString& Name)
{
	if (const TObjectPtr<UMaterialInterface>* Known = Materials.Find(Name)) return *Known;
	FString Try = Name;
	UMaterialInterface* Found = nullptr;
	while (!Found)
	{
		const FString Path = FString::Printf(TEXT("/Game/Gerado/Materials/M_%s"), *Try);
		if (FPackageName::DoesPackageExist(Path) || FindPackage(nullptr, *Path)) Found = LoadObject<UMaterialInterface>(nullptr, *FString::Printf(TEXT("%s.M_%s"), *Path, *Try));
		int32 Cut = INDEX_NONE;
		if (Found || !Try.FindLastChar(TEXT('_'), Cut)) break;
		Try.LeftInline(Cut);
	}
	if (!Found)
	{
		Fail(FString::Printf(TEXT("Falta o material M_%s"), *Name));
		Found = UMaterial::GetDefaultMaterial(MD_Surface);
	}
	else if (Try != Name) UE_LOG(LogRallyContent, Warning, TEXT("M_%s nao existe; usando M_%s"), *Name, *Try);
	Materials.Add(Name, Found);
	return Found;
}

UStaticMesh* URallyContentCommandlet::MakeMesh(const FString& Folder, const FString& Name, const TArray<FString>& Files)
{
	TArray<rally::RmshFile> Lods;
	for (const FString& Path : Files)
	{
		TArray<uint8> Bytes;
		std::string Why;
		rally::RmshFile& Lod = Lods.AddDefaulted_GetRef();
		if (!FFileHelper::LoadFileToArray(Bytes, *Path)) Why = "nao abriu";
		if (!Why.empty() || !rally::RmshFile::Read(Bytes.GetData(), size_t(Bytes.Num()), Lod, Why))
		{
			Fail(FString::Printf(TEXT("%s: %s"), *Path, UTF8_TO_TCHAR(Why.c_str())));
			return nullptr;
		}
	}

	const FString Asset = TEXT("SM_") + Name;
	UStaticMesh* Mesh = NewObject<UStaticMesh>(NewPackage(Folder, Asset), *Asset, RF_Public | RF_Standalone);
	Mesh->InitResources();
	Mesh->SetLightingGuid();
	Mesh->SetAutoComputeLODScreenSize(false);
	Mesh->SetNumSourceModels(Lods.Num());

	FBox3f Box(ForceInit);
	for (const rally::RmshVertex& V : Lods[0].Vertices) Box += FVector3f(V.Position[0], V.Position[1], V.Position[2]);
	const float Radius = Box.GetExtent().Size();

	TArray<FStaticMaterial>& Slots = Mesh->GetStaticMaterials();
	for (int32 I = 0; I < Lods.Num(); I++)
	{
		FStaticMeshSourceModel& Model = Mesh->GetSourceModel(I);
		FMeshBuildSettings& Build = Model.BuildSettings;
		Build.bRecomputeNormals = false;
		Build.bRecomputeTangents = false;
		Build.bGenerateLightmapUVs = false;
		Build.bBuildReversedIndexBuffer = false;
		Build.bUseFullPrecisionUVs = IsWide(Lods[I]);
		Build.DistanceFieldResolutionScale = 0.f;
		// Campo de visao perto de 90 graus com a tela deitada: o tamanho na tela e uns 2,2 raios por distancia.
		Model.ScreenSize = I == 0 ? 1.f : 2.2f * Radius / (SwapDistance(Folder, I) + Radius);

		FMeshDescription* Description = Mesh->CreateMeshDescription(I);
		check(Description);
		Fill(*Description, Lods[I]);
		Mesh->CommitMeshDescription(I);

		for (int32 S = 0; S < int32(Lods[I].Sections.size()); S++)
		{
			const FString Material = UTF8_TO_TCHAR(Lods[I].Sections[size_t(S)].Material.c_str());
			const FName Slot(*Material);
			int32 Index = Slots.IndexOfByPredicate([Slot](const FStaticMaterial& M) { return M.ImportedMaterialSlotName == Slot; });
			if (Index == INDEX_NONE) Index = Slots.Add(FStaticMaterial(FindMaterial(Material), Slot, Slot));
			Mesh->GetSectionInfoMap().Set(I, S, FMeshSectionInfo(Index));
		}
	}
	Mesh->GetOriginalSectionInfoMap().CopyFrom(Mesh->GetSectionInfoMap());

	Mesh->CreateBodySetup();
	UBodySetup* Body = Mesh->GetBodySetup();
	const ESolid Solid = SolidOf(Folder, Name, Files.Num() > 2);
	// Sem formas simples, "simples no lugar da complexa" nao gera colisao nenhuma nem guarda os triangulos.
	Body->CollisionTraceFlag = Solid == ESolid::Complex ? CTF_UseComplexAsSimple : CTF_UseSimpleAsComplex;
	if (Solid == ESolid::None) Body->DefaultInstance.SetCollisionProfileName(UCollisionProfile::NoCollision_ProfileName);
	if (Solid == ESolid::Trunk)
	{
		// Tronco do jogo original: 24 cm de raio e 5 m de altura, antes da escala da arvore.
		FKSphylElem Trunk(24.f, 500.f - 48.f);
		Trunk.Center = FVector(0.0, 0.0, 250.0);
		Body->AggGeom.SphylElems.Add(Trunk);
	}
	if (Solid == ESolid::Box)
	{
		const FVector Size = FVector(Box.GetSize()).ComponentMax(FVector(4.0));
		FKBoxElem Crate(float(Size.X), float(Size.Y), float(Size.Z));
		Crate.Center = FVector(Box.GetCenter());
		Body->AggGeom.BoxElems.Add(Crate);
	}
	return Mesh;
}

void URallyContentCommandlet::ImportMeshes()
{
	const FString Root = Source / TEXT("Meshes");
	TArray<FString> Files;
	IFileManager::Get().FindFilesRecursive(Files, *Root, TEXT("*.rmsh"), true, false);
	Files.Sort();
	if (Files.Num() == 0) { Fail(TEXT("SourceArt/Meshes esta vazia")); return; }

	struct FJob { FString Folder, Name; TArray<FString> Lods; };
	TMap<FString, FJob> Jobs;
	for (const FString& File : Files)
	{
		FString Folder = FPaths::GetPath(File), Base;
		if (!FPaths::MakePathRelativeTo(Folder, *(Root + TEXT("/")))) { Fail(TEXT("Caminho estranho: ") + File); continue; }
		const int32 Lod = SplitLod(FPaths::GetBaseFilename(File), Base);
		FJob& Job = Jobs.FindOrAdd(Folder / Base);
		Job.Folder = Folder;
		Job.Name = Base;
		if (Job.Lods.Num() <= Lod) Job.Lods.SetNum(Lod + 1);
		Job.Lods[Lod] = File;
	}

	TArray<UStaticMesh*> Batch;
	int32 Done = 0;
	const auto Flush = [this, &Batch]()
	{
		if (Batch.Num() == 0) return;
		UStaticMesh::BatchBuild(Batch);
		FAssetCompilingManager::Get().FinishAllCompilation();
		for (UStaticMesh* Mesh : Batch)
		{
			if (Mesh->GetNumLODs() != Mesh->GetNumSourceModels() || Mesh->GetNumTriangles(0) == 0) Fail(FString::Printf(TEXT("A Unreal nao construiu %s"), *Mesh->GetPathName()));
			else Save(Mesh);
		}
		Batch.Reset();
		CollectGarbage(RF_NoFlags);
	};
	for (const TPair<FString, FJob>& Pair : Jobs)
	{
		const FJob& Job = Pair.Value;
		if (Job.Lods.Contains(FString())) { Fail(TEXT("Falta um nivel de detalhe de ") + Pair.Key); continue; }
		if (UStaticMesh* Mesh = MakeMesh(Job.Folder, Job.Name, Job.Lods)) Batch.Add(Mesh);
		if (Batch.Num() >= MeshBatch) Flush();
		if (++Done % 500 == 0) UE_LOG(LogRallyContent, Display, TEXT("Malhas: %d de %d"), Done, Jobs.Num());
	}
	Flush();
	UE_LOG(LogRallyContent, Display, TEXT("Malhas: %d"), Done);
}
