#include "RallyWorld.h"

#include "Async/Async.h"
#include "Camera/PlayerCameraManager.h"
#include "Components/DirectionalLightComponent.h"
#include "Components/ExponentialHeightFogComponent.h"
#include "Components/HierarchicalInstancedStaticMeshComponent.h"
#include "Components/PointLightComponent.h"
#include "Components/PostProcessComponent.h"
#include "Components/SkyLightComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/AssetManager.h"
#include "Engine/StaticMesh.h"
#include "Engine/StreamableManager.h"
#include "Engine/Texture2D.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
#include "HAL/PlatformTime.h"
#include "Kismet/GameplayStatics.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "Materials/MaterialParameterCollection.h"
#include "Materials/MaterialParameterCollectionInstance.h"
#include "Misc/FileHelper.h"
#include "Misc/Paths.h"
#include "Rally/Quality.h"
#include "RallyContent.h"
#include "RallyGraphics.h"
#include "RallyPrecipitation.h"
#include "RallyUnits.h"
#include "RallyUnreal.h"
#include "Sound/SoundWave.h"
#include "UObject/ConstructorHelpers.h"

namespace
{
constexpr int32 BrokenSide = 128; // textura de quebrados: um ponto por numero (M_Objeto usa a mesma conta)
constexpr int32 MaxShards = 24;
constexpr double DomeRadius = 1200000.0;  // cm: alem das montanhas do maior mapa
constexpr float FogEnd = 900000.f;        // cm: a neblina da engine para aqui; a do ceu e pintada no material

FSoftObjectPath AssetPath(const FString& Relative)
{
	return FSoftObjectPath(FString::Printf(TEXT("/Game/Gerado/%s.%s"), *Relative, *FPaths::GetCleanFilename(Relative)));
}

/** As cores dos mapas estao em sRGB, como no jogo original; os parametros de material sao lineares. */
FLinearColor MapLinear(const rally::Rgb& C)
{
	return FLinearColor(FMath::Pow(FMath::Max(C.r, 0.f), 2.2f), FMath::Pow(FMath::Max(C.g, 0.f), 2.2f), FMath::Pow(FMath::Max(C.b, 0.f), 2.2f), C.a);
}

FLinearColor Color(const rally::Vec3& C) { return FLinearColor(C.x, C.y, C.z, 1.f); }

/** Cor com o maior canal em 1 e a forca a parte. */
float Split(const rally::Vec3& C, FLinearColor& Tint)
{
	const float Top = FMath::Max3(C.x, C.y, C.z);
	Tint = Top > 1e-5f ? FLinearColor(C.x / Top, C.y / Top, C.z / Top) : FLinearColor::White;
	return Top;
}

bool StopsCar(const std::string& Kind)
{
	return Kind == "ground" || Kind == "road" || Kind == "street" || Kind == "city" || Kind == "rocks";
}

FTransform BoxTransform(const rally::SolidBox& B)
{
	return FTransform(FRotator(0.0, B.Yaw, 0.0), RallyUnits::ToUE(B.Center), FVector(FMath::Max(B.Size.z, 0.02f), FMath::Max(B.Size.x, 0.02f), FMath::Max(B.Size.y, 0.02f)));
}
}

ARallyWorld::ARallyWorld()
{
	PrimaryActorTick.bCanEverTick = true;
	Base = CreateDefaultSubobject<USceneComponent>(TEXT("Base"));
	Base->SetMobility(EComponentMobility::Static);
	SetRootComponent(Base);

	Sun = CreateDefaultSubobject<UDirectionalLightComponent>(TEXT("Sol"));
	Sun->SetupAttachment(Base);
	Sun->SetMobility(EComponentMobility::Movable);
	Sun->DynamicShadowCascades = 2;

	SkyLight = CreateDefaultSubobject<USkyLightComponent>(TEXT("LuzDoCeu"));
	SkyLight->SetupAttachment(Base);
	SkyLight->SetMobility(EComponentMobility::Movable);
	SkyLight->SourceType = SLS_CapturedScene;
	SkyLight->SkyDistanceThreshold = FogEnd; // so o domo entra na captura
	SkyLight->bLowerHemisphereIsBlack = true;
	SkyLight->SetCastShadows(false);

	Fog = CreateDefaultSubobject<UExponentialHeightFogComponent>(TEXT("Neblina"));
	Fog->SetupAttachment(Base);
	Fog->SetMobility(EComponentMobility::Movable);

	Lens = CreateDefaultSubobject<UPostProcessComponent>(TEXT("Lente"));
	Lens->SetupAttachment(Base);
	Lens->bUnbound = true;
	FPostProcessSettings& P = Lens->Settings;
	// Exposicao fixa: as luzes do clima ja saem na escala certa.
	P.bOverride_AutoExposureMethod = true;
	P.AutoExposureMethod = AEM_Manual;
	P.bOverride_AutoExposureApplyPhysicalCameraExposure = true;
	P.AutoExposureApplyPhysicalCameraExposure = false;
	P.bOverride_AutoExposureBias = true;
	P.AutoExposureBias = 0.3f;
	P.bOverride_VignetteIntensity = true;
	P.VignetteIntensity = 0.28f;
	P.bOverride_BloomIntensity = true;
	P.BloomIntensity = 0.45f;
	P.bOverride_BloomThreshold = true;
	P.BloomThreshold = 1.1f;
	P.bOverride_MotionBlurAmount = true;
	P.MotionBlurAmount = 0.f;

	static ConstructorHelpers::FObjectFinder<UStaticMesh> Ball(TEXT("/Engine/BasicShapes/Sphere.Sphere"));
	static ConstructorHelpers::FObjectFinder<UStaticMesh> Block(TEXT("/Engine/BasicShapes/Cube.Cube"));
	Cube = Block.Object;
	Dome = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("Ceu"));
	Dome->SetupAttachment(Base);
	Dome->SetMobility(EComponentMobility::Movable);
	Dome->SetStaticMesh(Ball.Object);
	Dome->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	Dome->SetCastShadow(false);
	Dome->SetRelativeScale3D(FVector(DomeRadius / 50.0)); // a esfera da engine tem 50 cm de raio

	Precipitation = CreateDefaultSubobject<URallyPrecipitation>(TEXT("Precipitacao"));
	Precipitation->SetupAttachment(Base);

	Firm = CreateDefaultSubobject<UInstancedStaticMeshComponent>(TEXT("Firmes"));
	Weak = CreateDefaultSubobject<UInstancedStaticMeshComponent>(TEXT("Quebraveis"));
	for (UInstancedStaticMeshComponent* C : {Firm.Get(), Weak.Get()})
	{
		C->SetupAttachment(Base);
		C->SetMobility(EComponentMobility::Movable);
		C->SetStaticMesh(Block.Object);
		C->SetCollisionProfileName(TEXT("BlockAll"));
		C->SetCanEverAffectNavigation(false);
		C->SetCastShadow(false);
		C->SetVisibility(false); // so o corpo fisico interessa
	}
}

void ARallyWorld::EndPlay(const EEndPlayReason::Type Reason)
{
	if (Reading.IsValid()) Reading.Wait();
	if (Streaming) Streaming->CancelHandle();
	Streaming.Reset();
	Super::EndPlay(Reason);
}

// ------------------------------------------------------------ carga

void ARallyWorld::Clear()
{
	if (Reading.IsValid()) { Reading.Wait(); Reading.Reset(); }
	if (Streaming) { Streaming->CancelHandle(); Streaming.Reset(); }
	for (UStaticMeshComponent* C : MeshParts) if (C) C->DestroyComponent();
	for (UHierarchicalInstancedStaticMeshComponent* C : Plants) if (C) C->DestroyComponent();
	for (UStaticMeshComponent* C : ShardParts) if (C) C->SetVisibility(false);
	for (UPointLightComponent* C : Lamps) if (C) C->SetVisibility(false);
	for (FShard& S : Shards) S.Life = 0.f;
	MeshParts.Reset();
	PartRange.Reset();
	Plants.Reset();
	PlantIsTree.Reset();
	Materials.Reset();
	Firm->ClearInstances();
	Weak->ClearInstances();
	BoxOwner.Reset();
	FirstBox.Reset();
	BoxPlaces.Reset();
	Broken.Reset();
	Data.Reset();
	NextPiece = NextPlant = 0;
}

void ARallyWorld::Load(const FString& MapKey, TSharedPtr<const rally::Track> Track)
{
	Road = Track;
	rally::ClimateMap Sheet;
	const bool bSame = MapKey == Key && Stage != EStage::Empty && LoadError.IsEmpty();
	if (!bSame)
	{
		Clear();
		Key = MapKey;
		LoadError.Reset();
		LoadProgress = 0.f;
		bHasMap = false;
		URallyContent* Content = URallyContent::Get(this);
		const int32 Index = Content ? Content->FindMap(MapKey) : INDEX_NONE;
		if (Index == INDEX_NONE)
		{
			LoadError = FString::Printf(TEXT("Mapa desconhecido: %s"), *MapKey);
			UE_LOG(LogRally, Error, TEXT("%s"), *LoadError);
			Stage = EStage::Ready;
			LoadProgress = 1.f;
			return;
		}
		Info = Content->Maps()[Index];
		bHasMap = true;
	}
	Sheet.Cycle = Info.Cycle;
	Sheet.Snowfall = Info.Snows;
	Sheet.Snow = Info.Snow;
	Sheet.Wet = Info.Wet;
	Sheet.Hour = Info.Hour;
	Sheet.FogDensity = Info.FogDensity;
	Weather.Begin(Sheet, FPlatformTime::Seconds());
	PhotoA = PhotoB = -1;
	CapturedLight = -1.f;
	if (bSame) { RestoreAll(); return; }

	Stage = EStage::Reading;
	const FString File = FPaths::ProjectContentDir() / TEXT("Data/worlds") / (MapKey + TEXT(".json"));
	Reading = Async(EAsyncExecution::ThreadPool, [File]() -> TSharedPtr<FData>
	{
		TSharedPtr<FData> Out = MakeShared<FData>();
		TArray<uint8> Bytes;
		if (!FFileHelper::LoadFileToArray(Bytes, *File)) { Out->Error = TEXT("Arquivo ausente: ") + File; return Out; }
		std::string Why;
		if (!rally::LoadWorld(std::string(reinterpret_cast<const char*>(Bytes.GetData()), size_t(Bytes.Num())), Out->World, Why)) Out->Error = UTF8_TO_TCHAR(Why.c_str());
		return Out;
	});
}

void ARallyWorld::StartStreaming()
{
	TSet<FSoftObjectPath> Wanted;
	for (const rally::WorldPiece& P : Data->World.Pieces) Wanted.Add(AssetPath(UTF8_TO_TCHAR(P.Mesh.c_str())));
	for (const rally::PlantKind& P : Data->World.Plants) Wanted.Add(AssetPath(UTF8_TO_TCHAR(P.Mesh.c_str())));
	for (const rally::BreakableItem& B : Data->World.Breakables) Wanted.Add(AssetPath(UTF8_TO_TCHAR(B.Model.c_str())));
	for (const TCHAR* Name : {TEXT("GramaCor"), TEXT("GramaRelevo"), TEXT("TerraCor"), TEXT("TerraRelevo"), TEXT("AsfaltoCor"), TEXT("AsfaltoRelevo")}) Wanted.Add(AssetPath(FString(TEXT("Textures/")) + Name));
	// As seis fotos ficam carregadas: o tempo pode virar no meio da corrida.
	for (int32 I = 0; I < 6; ++I) Wanted.Add(AssetPath(FString(TEXT("Textures/Ceu_")) + UTF8_TO_TCHAR(rally::sky::File(I))));
	Wanted.Add(AssetPath(TEXT("Materials/M_Ceu")));
	Wanted.Add(AssetPath(TEXT("Materials/M_Particula")));
	Wanted.Add(AssetPath(TEXT("Materials/MPC_Clima")));
	Streaming = UAssetManager::GetStreamableManager().RequestAsyncLoad(Wanted.Array(), FStreamableDelegate(), FStreamableManager::AsyncLoadHighPriority, false, false, TEXT("RallyWorld"));
	Stage = EStage::Streaming;
}

UStaticMesh* ARallyWorld::FindMesh(const std::string& Path) const
{
	return Cast<UStaticMesh>(AssetPath(UTF8_TO_TCHAR(Path.c_str())).TryLoad());
}

UMaterialInterface* ARallyWorld::MaterialFor(UMaterialInterface* From, rally::Surface Floor)
{
	if (!From) return nullptr;
	const FString Name = From->GetName();
	const FString Id = Name == TEXT("M_Estrada") ? FString::Printf(TEXT("%s_%d"), *Name, int32(Floor)) : Name;
	if (const TObjectPtr<UMaterialInstanceDynamic>* Found = Materials.Find(Id)) return *Found;
	UMaterialInstanceDynamic* Mid = UMaterialInstanceDynamic::Create(From, this);
	Fill(Mid, Name, Floor);
	Materials.Add(Id, Mid);
	return Mid;
}

/** Cores do mapa em cada material (World.cs do original). */
void ARallyWorld::Fill(UMaterialInstanceDynamic* Mid, const FString& Name, rally::Surface Floor) const
{
	URallyContent* Content = URallyContent::Get(this);
	const auto Texture = [&](const TCHAR* Parameter, const TCHAR* Asset) { if (UTexture2D* T = Content ? Content->Texture(Asset) : nullptr) Mid->SetTextureParameterValue(Parameter, T); };
	if (Name == TEXT("M_Chao") || Name == TEXT("M_Estrada"))
	{
		const bool bAsphalt = Floor == rally::Surface::Asphalt, bIce = Info.Patch == rally::Surface::Ice;
		const bool bAlt = Floor != Info.Road && Info.AltB.r + Info.AltB.g + Info.AltB.b > 0.01f;
		const bool bGrass = Info.LooseA.g + Info.LooseB.g > 1.02f * FMath::Max(Info.LooseA.r + Info.LooseB.r, Info.LooseA.b + Info.LooseB.b);
		Mid->SetVectorParameterValue(TEXT("SoltaA"), MapLinear(Info.LooseA));
		Mid->SetVectorParameterValue(TEXT("SoltaB"), MapLinear(Info.LooseB));
		Mid->SetVectorParameterValue(TEXT("SegundaA"), MapLinear(Info.BlendA));
		Mid->SetVectorParameterValue(TEXT("SegundaB"), MapLinear(Info.BlendB));
		Mid->SetVectorParameterValue(TEXT("PistaA"), MapLinear(bAlt ? Info.AltA : Info.RoadA));
		Mid->SetVectorParameterValue(TEXT("PistaB"), MapLinear(bAlt ? Info.AltB : Info.RoadB));
		Mid->SetVectorParameterValue(TEXT("ManchaA"), MapLinear(Info.PatchA));
		Mid->SetVectorParameterValue(TEXT("ManchaB"), MapLinear(Info.PatchB));
		Mid->SetScalarParameterValue(TEXT("Neve"), Info.Snow);
		Mid->SetScalarParameterValue(TEXT("NevePista"), bAsphalt ? 0.f : Info.Snow);
		Mid->SetScalarParameterValue(TEXT("Camadas"), Info.Strata);
		Mid->SetScalarParameterValue(TEXT("Asfalto"), bAsphalt ? 1.f : 0.f);
		Mid->SetScalarParameterValue(TEXT("Gelo"), bIce ? 1.f : 0.f);
		Mid->SetScalarParameterValue(TEXT("Rodovia"), Key == TEXT("mundo") && Floor == Info.Road ? 1.f : 0.f);
		Texture(TEXT("FotoSolta"), bGrass ? TEXT("GramaCor") : TEXT("TerraCor"));
		Texture(TEXT("RelevoSolta"), bGrass ? TEXT("GramaRelevo") : TEXT("TerraRelevo"));
		Texture(TEXT("FotoPista"), bAsphalt ? TEXT("AsfaltoCor") : TEXT("TerraCor"));
		Texture(TEXT("RelevoPista"), bAsphalt ? TEXT("AsfaltoRelevo") : TEXT("TerraRelevo"));
	}
	else if (Name == TEXT("M_Rocha"))
	{
		Mid->SetVectorParameterValue(TEXT("CorTopo"), MapLinear(Info.RockTop));
		Mid->SetScalarParameterValue(TEXT("Cobertura"), Info.RockCover);
	}
	else if (Name == TEXT("M_Montanha"))
	{
		Mid->SetVectorParameterValue(TEXT("CorTopo"), MapLinear(Info.Mountain));
		Mid->SetScalarParameterValue(TEXT("Cobertura"), Info.MountainCover);
	}
	else if (Name.StartsWith(TEXT("M_Planta")) || Name == TEXT("M_Objeto"))
	{
		Mid->SetVectorParameterValue(TEXT("CorTopo"), MapLinear(Info.RockTop));
		Mid->SetScalarParameterValue(TEXT("Cobertura"), Info.Snow > 0.5f ? 0.85f : 0.f);
	}
	else if (Name == TEXT("M_Agua") && !Info.Water && !Info.Sea)
	{
		Mid->SetScalarParameterValue(TEXT("Gelo"), 1.f);
		Mid->SetVectorParameterValue(TEXT("Funda"), FLinearColor(0.10f, 0.17f, 0.21f));
		Mid->SetVectorParameterValue(TEXT("Rasa"), FLinearColor(0.38f, 0.48f, 0.54f));
	}
	if (BrokenMap && (Name == TEXT("M_Objeto") || Name == TEXT("M_Predio"))) Mid->SetTextureParameterValue(TEXT("Quebradas"), BrokenMap);
}

void ARallyWorld::SetRange(UStaticMeshComponent* Part, float Metres) const
{
	Part->SetCullDistance(Metres > 0.f ? Metres * 100.f * rally::QualityOf(TierNow).View : 0.f);
}

void ARallyWorld::SetPlantRange(UHierarchicalInstancedStaticMeshComponent* Plant, bool bTree) const
{
	const rally::QualityTable& Q = rally::QualityOf(TierNow);
	// Arvore tem cartao para longe (LOD 2): enxerga-se bem mais que o capim.
	const int32 End = int32((bTree ? Q.PlantFar * 2.6f : Q.PlantFar * 0.45f) * 100.f);
	Plant->SetCullDistances(int32(End * 0.85f), End);
}

void ARallyWorld::BuildPiece(const rally::WorldPiece& Piece)
{
	UStaticMesh* Mesh = FindMesh(Piece.Mesh);
	if (!Mesh) { UE_LOG(LogRally, Warning, TEXT("Malha ausente: %s"), UTF8_TO_TCHAR(Piece.Mesh.c_str())); return; }
	UStaticMeshComponent* C = NewObject<UStaticMeshComponent>(this);
	C->SetMobility(EComponentMobility::Static);
	C->SetupAttachment(Base);
	C->SetStaticMesh(Mesh);
	C->SetCanEverAffectNavigation(false);
	C->SetGenerateOverlapEvents(false);
	if (StopsCar(Piece.Kind)) C->SetCollisionProfileName(TEXT("BlockAll"));
	else C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	// O chao e a estrada recebem sombra; quem projeta sao os objetos.
	C->SetCastShadow(Piece.Kind == "city" || Piece.Kind == "rocks" || Piece.Kind == "props" || Piece.Kind == "signs" || Piece.Kind == "rails" || Piece.Kind == "gate");
	for (int32 I = 0; I < C->GetNumMaterials(); ++I) C->SetMaterial(I, MaterialFor(C->GetMaterial(I), Piece.Floor));
	// O alcance do original conta do centro da peca; aqui tambem, somando o tamanho dela.
	const float Range = Piece.Range > 0.f ? Piece.Range + Piece.Radius : 0.f;
	SetRange(C, Range);
	C->RegisterComponent();
	MeshParts.Add(C);
	PartRange.Add(Range);
}

void ARallyWorld::BuildPlants(const rally::PlantKind& Kind)
{
	UStaticMesh* Mesh = FindMesh(Kind.Mesh);
	if (!Mesh || Kind.Items.empty()) return;
	UHierarchicalInstancedStaticMeshComponent* C = NewObject<UHierarchicalInstancedStaticMeshComponent>(this);
	C->SetMobility(EComponentMobility::Static);
	C->SetupAttachment(Base);
	C->SetStaticMesh(Mesh);
	C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	C->SetCanEverAffectNavigation(false);
	C->SetCastShadow(Kind.Tree);
	for (int32 I = 0; I < C->GetNumMaterials(); ++I) C->SetMaterial(I, MaterialFor(C->GetMaterial(I), rally::Surface::Dirt));
	SetPlantRange(C, Kind.Tree);

	TArray<FTransform> Where, Trunks;
	Where.Reserve(int32(Kind.Items.size()));
	for (const rally::Placed& P : Kind.Items)
	{
		const FVector At = RallyUnits::ToUE(P.Position);
		const FRotator Turn(0.0, P.Yaw, 0.0);
		Where.Emplace(Turn, At, FVector(P.Scale.z, P.Scale.x, P.Scale.y));
		// O tronco segura o carro: uma coluna de 4 m sem desenho.
		if (Kind.Tree) Trunks.Emplace(Turn, At + FVector(0.0, 0.0, 180.0), FVector(0.42f * P.Scale.x, 0.42f * P.Scale.x, 4.0));
	}
	C->RegisterComponent();
	C->AddInstances(Where, false, true, false);
	Plants.Add(C);
	PlantIsTree.Add(Kind.Tree);
	if (Trunks.Num() > 0) Firm->AddInstances(Trunks, false, true, false);
}

void ARallyWorld::BuildBoxes()
{
	TArray<FTransform> Boxes;
	Boxes.Reserve(int32(Data->World.Solids.size()));
	for (const rally::SolidBox& B : Data->World.Solids) Boxes.Add(BoxTransform(B));
	if (Boxes.Num() > 0) Firm->AddInstances(Boxes, false, true, false);

	const std::vector<rally::BreakableItem>& Items = Data->World.Breakables;
	for (int32 I = 0; I < int32(Items.size()); ++I)
	{
		FirstBox.Add(BoxPlaces.Num());
		for (const rally::SolidBox& B : Items[size_t(I)].Boxes) { BoxPlaces.Add(BoxTransform(B)); BoxOwner.Add(I); }
	}
	FirstBox.Add(BoxPlaces.Num());
	if (BoxPlaces.Num() > 0) Weak->AddInstances(BoxPlaces, false, true, false);
	Broken.Init(false, int32(Items.size()));
	BrokenPixels.Init(0, BrokenSide * BrokenSide * 4);
	PaintBroken();
}

void ARallyWorld::Build(double Until)
{
	const int32 PieceCount = int32(Data->World.Pieces.size()), PlantCount = int32(Data->World.Plants.size());
	if (!BrokenMap)
	{
		BrokenMap = UTexture2D::CreateTransient(BrokenSide, BrokenSide, PF_B8G8R8A8);
		BrokenMap->SRGB = false;
		BrokenMap->Filter = TF_Nearest;
		BrokenMap->AddressX = BrokenMap->AddressY = TA_Clamp;
		BrokenMap->UpdateResource();
	}
	while (FPlatformTime::Seconds() < Until)
	{
		if (NextPiece < PieceCount) BuildPiece(Data->World.Pieces[size_t(NextPiece++)]);
		else if (NextPlant < PlantCount) BuildPlants(Data->World.Plants[size_t(NextPlant++)]);
		else
		{
			BuildBoxes();
			Stage = EStage::Ready;
			LoadProgress = 1.f;
			if (MeshParts.Num() == 0) LoadError = TEXT("Nenhuma malha do mapa foi encontrada em /Game/Gerado. Rode o comandinho RallyContent.");
			UE_LOG(LogRally, Display, TEXT("Mapa %s: %d de %d malhas, %d tipos de planta, %d caixas quebraveis"), *Key, MeshParts.Num(), PieceCount, Plants.Num(), BoxPlaces.Num());
			return;
		}
	}
	LoadProgress = 0.65f + 0.34f * float(NextPiece + NextPlant) / float(FMath::Max(1, PieceCount + PlantCount));
}

// ------------------------------------------------------------ quadro a quadro

void ARallyWorld::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);
	if (Stage == EStage::Reading && Reading.IsReady())
	{
		Data = Reading.Get();
		Reading.Reset();
		if (!Data->Error.IsEmpty())
		{
			LoadError = Data->Error;
			UE_LOG(LogRally, Error, TEXT("Cenario %s: %s"), *Key, *LoadError);
			Stage = EStage::Ready;
			LoadProgress = 1.f;
		}
		else StartStreaming();
	}
	else if (Stage == EStage::Streaming)
	{
		if (!Streaming || Streaming->HasLoadCompletedOrStalled()) { Stage = EStage::Building; LoadProgress = 0.65f; }
		else LoadProgress = 0.05f + 0.60f * Streaming->GetProgress();
	}
	else if (Stage == EStage::Building) Build(FPlatformTime::Seconds() + 0.010); // a tela de carga aguenta 10 ms por quadro
	if (!bHasMap) return;

	Weather.Step(DeltaSeconds);
	if (Weather.TakeThunder())
	{
		URallyContent* Content = URallyContent::Get(this);
		if (USoundWave* Thunder = Content ? Content->Sound(TEXT("Trovao")) : nullptr) UGameplayStatics::PlaySound2D(this, Thunder, FMath::FRandRange(0.7f, 1.f), FMath::FRandRange(0.85f, 1.1f));
	}

	FVector Eye = LastEye, Ahead = FVector::ForwardVector;
	if (const APlayerController* Player = GetWorld()->GetFirstPlayerController())
	{
		if (Player->PlayerCameraManager)
		{
			Eye = Player->PlayerCameraManager->GetCameraLocation();
			Ahead = Player->PlayerCameraManager->GetCameraRotation().Vector();
		}
	}
	FVector Motion = DeltaSeconds > 1e-4f ? (Eye - LastEye) / DeltaSeconds : FVector::ZeroVector;
	if (Motion.SizeSquared() > FMath::Square(15000.0)) Motion = FVector::ZeroVector; // a camera mudou de lugar
	LastEye = Eye;
	Dome->SetWorldLocation(Eye);

	GroundWait -= DeltaSeconds;
	if (GroundWait <= 0.f)
	{
		GroundWait = 0.12f;
		FHitResult Floor;
		const FCollisionQueryParams Params(SCENE_QUERY_STAT(RallyGround), false);
		GroundZ = GetWorld()->LineTraceSingleByObjectType(Floor, Eye, Eye - FVector(0.0, 0.0, 6000.0), FCollisionObjectQueryParams(ECC_WorldStatic), Params) ? float(Floor.ImpactPoint.Z) : float(Eye.Z) - 300.f;
	}

	StepSky(DeltaSeconds);
	PushGlobals();
	Precipitation->Step(DeltaSeconds, Eye, Motion, Ahead, Weather.Rain(), Weather.Snowing(), Weather.Gust(), GroundZ);
	StepShards(DeltaSeconds);
	LampWait -= DeltaSeconds;
	if (LampWait <= 0.f) { LampWait = 0.25f; StepLamps(Eye); }
	if (bBrokenDirty) PaintBroken();
}

void ARallyWorld::StepSky(float Dt)
{
	const rally::SkyLook& Look = Weather.Look();
	if (!DomeMid)
	{
		URallyContent* Content = URallyContent::Get(this);
		UMaterialInterface* M = Content ? Content->Material(TEXT("M_Ceu")) : nullptr;
		if (M) { DomeMid = UMaterialInstanceDynamic::Create(M, this); Dome->SetMaterial(0, DomeMid); }
		if (UMaterialInterface* Drop = Content ? Content->Material(TEXT("M_Particula")) : nullptr) Precipitation->SetMaterial(0, Drop);
	}

	// Duas fotos por vez. Quando o pedido salta (o tempo virou), a troca leva alguns segundos.
	int32 From = 0, To = 0;
	float Mix = 1.f;
	Weather.SkyPhotos(From, To, Mix);
	const int32 OldA = PhotoA, OldB = PhotoB;
	if (PhotoB < 0) { PhotoA = From; PhotoB = To; PhotoMix = Mix; }
	else if (PhotoA == From && PhotoB == To) PhotoMix = FMath::FInterpConstantTo(PhotoMix, Mix, Dt, 0.3f);
	else
	{
		const int32 Goal = Mix > 0.5f ? To : From;
		if (PhotoMix > 0.f && PhotoMix < 1.f && PhotoB != Goal) PhotoMix = FMath::Max(0.f, PhotoMix - Dt * 0.5f); // termina a troca anterior antes
		else if (PhotoB != Goal)
		{
			if (PhotoMix >= 1.f) PhotoA = PhotoB;
			if (PhotoA == Goal) { PhotoA = From; PhotoB = To; PhotoMix = Goal == To ? 1.f : 0.f; }
			else { PhotoB = Goal; PhotoMix = 0.f; }
		}
		else
		{
			PhotoMix = FMath::Min(1.f, PhotoMix + Dt * 0.3f);
			if (PhotoMix >= 1.f) { PhotoA = From; PhotoB = To; PhotoMix = Goal == To ? 1.f : 0.f; }
		}
	}

	const float Flash = Weather.Flash();
	const FVector Toward = RallyUnits::DirToUE(Look.Direction).GetSafeNormal(UE_SMALL_NUMBER, FVector::UpVector);
	if (DomeMid)
	{
		if (OldA != PhotoA || OldB != PhotoB || Dt == 0.f)
		{
			URallyContent* Content = URallyContent::Get(this);
			const auto Photo = [&](const TCHAR* Name, int32 I) { if (UTexture2D* T = Content ? Content->Texture(FString(TEXT("Ceu_")) + UTF8_TO_TCHAR(rally::sky::File(I))) : nullptr) DomeMid->SetTextureParameterValue(Name, T); };
			Photo(TEXT("FotoA"), PhotoA);
			Photo(TEXT("FotoB"), PhotoB);
		}
		// O disco do sol some atras das nuvens.
		const float Clear = Weather.Kind() == rally::WeatherKind::Clear ? 1.f : Weather.Kind() == rally::WeatherKind::Snow ? 0.4f : 0.f;
		FLinearColor Tint = Color(Look.Sky), Haze = Color(Look.Fog);
		Tint.A = Look.Stars;
		Haze.A = FMath::Clamp(0.55f + Weather.FogDensity() * 90.f, 0.f, 1.f);
		DomeMid->SetScalarParameterValue(TEXT("Mistura"), PhotoMix);
		DomeMid->SetScalarParameterValue(TEXT("Clarao"), Flash);
		DomeMid->SetVectorParameterValue(TEXT("Tinta"), Tint);
		DomeMid->SetVectorParameterValue(TEXT("Nevoa"), Haze);
		DomeMid->SetVectorParameterValue(TEXT("Disco"), FLinearColor(float(Toward.X), float(Toward.Y), float(Toward.Z), Clear));
	}

	// O shader difuso da Unreal divide por pi; o do original nao dividia.
	FLinearColor SunTint;
	const float Power = Split(Look.Sun, SunTint);
	Sun->SetWorldRotation((-Toward).Rotation());
	Sun->SetLightColor(SunTint, false);
	Sun->SetIntensity(Power * UE_PI + Flash * 5.f);

	// ln 2: a engine usa exp2, e a densidade do clima e por metro com exp.
	Fog->SetFogDensity(Weather.FogDensity() * 10.f / 0.6931f);
	Fog->SetFogHeightFalloff(0.012f);
	Fog->SetFogMaxOpacity(0.98f);
	Fog->SetFogCutoffDistance(FogEnd);
	Fog->SetStartDistance(600.f);
	Fog->SetFogInscatteringColor(Color(Look.Fog) * (1.f + Flash * 0.8f));
	Fog->SetWorldLocation(FVector(LastEye.X, LastEye.Y, GroundZ));

	// A captura do ceu custa caro: so quando a luz mudou de verdade e com intervalo.
	SinceCapture += Dt;
	const float Bright = Look.Sky.x + Look.Sky.y + Look.Sky.z + 3.f * Look.Night + 0.5f * (PhotoB + PhotoMix) + 0.5f * (Look.Fog.x + Look.Fog.y + Look.Fog.z);
	const float Wait = TierNow >= 2 ? 3.f : 8.f;
	if (CapturedLight < 0.f || (FMath::Abs(Bright - CapturedLight) > 0.10f && SinceCapture > Wait))
	{
		const bool bReady = Stage == EStage::Ready || Stage == EStage::Building;
		if (bReady || CapturedLight < 0.f) { SkyLight->SetLowerHemisphereColor(Color(Look.Side) * 0.5f); SkyLight->RecaptureSky(); }
		if (bReady) CapturedLight = Bright;
		SinceCapture = 0.f;
	}
	SkyLight->SetIntensity(1.f + Flash * 1.5f);
}

void ARallyWorld::PushGlobals()
{
	if (!Globals) Globals = Cast<UMaterialParameterCollection>(AssetPath(TEXT("Materials/MPC_Clima")).TryLoad());
	UMaterialParameterCollectionInstance* To = Globals ? GetWorld()->GetParameterCollectionInstance(Globals) : nullptr;
	if (!To) return;
	const rally::SkyLook& Look = Weather.Look();
	const FVector Toward = RallyUnits::DirToUE(Look.Direction);
	To->SetScalarParameterValue(TEXT("Chuva"), Weather.Rain());
	To->SetScalarParameterValue(TEXT("Umido"), Weather.Wet());
	To->SetScalarParameterValue(TEXT("Pocas"), Weather.Puddles());
	To->SetScalarParameterValue(TEXT("Noite"), Weather.Night());
	To->SetScalarParameterValue(TEXT("Neve"), Weather.Snowing());
	To->SetScalarParameterValue(TEXT("Vento"), Weather.Wind());
	To->SetVectorParameterValue(TEXT("Sol"), FLinearColor(float(Toward.X), float(Toward.Y), float(Toward.Z), 0.f));
	// Luz media que bate numa particula: ceu de cima, dos lados e metade do sol.
	To->SetVectorParameterValue(TEXT("LuzAmbiente"), Color(Look.Up * 0.5f + Look.Side * 0.5f + Look.Sun * 0.45f));
}

void ARallyWorld::StepLamps(const FVector& Eye)
{
	static const int32 Count[4] = {0, 2, 4, 8};
	const int32 Most = Weather.Night() > 0.25f && Data ? Count[FMath::Clamp(TierNow, 0, 3)] : 0;
	while (Lamps.Num() < Most)
	{
		UPointLightComponent* L = NewObject<UPointLightComponent>(this);
		L->SetMobility(EComponentMobility::Movable);
		L->SetupAttachment(Base);
		L->SetCastShadows(false);
		L->IntensityUnits = ELightUnits::Candelas;
		L->RegisterComponent();
		Lamps.Add(L);
	}
	// Os postes mais perto da camera; os outros so tem a lampada acesa no material.
	TArray<TPair<double, int32>> Near;
	if (Most > 0)
	{
		const rally::Vec3 At = RallyUnits::FromUE(Eye);
		for (int32 I = 0; I < int32(Data->World.Lamps.size()); ++I)
		{
			const double D = (Data->World.Lamps[size_t(I)].Position - At).SqrLen();
			if (D > 90.0 * 90.0) continue;
			if (Near.Num() == Most && D >= Near.Last().Key) continue;
			if (Near.Num() == Most) Near.Pop(EAllowShrinking::No);
			int32 K = Near.Num();
			while (K > 0 && Near[K - 1].Key > D) --K;
			Near.Insert(TPair<double, int32>(D, I), K);
		}
	}
	for (int32 I = 0; I < Lamps.Num(); ++I)
	{
		UPointLightComponent* L = Lamps[I];
		if (!Near.IsValidIndex(I)) { L->SetVisibility(false); continue; }
		const rally::LampPoint& P = Data->World.Lamps[size_t(Near[I].Value)];
		// Some aos poucos na borda, para a troca de poste nao piscar.
		const float Edge = FMath::Clamp(float(90.0 - FMath::Sqrt(Near[I].Key)) / 25.f, 0.f, 1.f);
		L->SetWorldLocation(RallyUnits::ToUE(P.Position) + FVector(0.0, 0.0, P.Position.y * 100.f > GroundZ + 250.f ? 0.0 : 350.0));
		L->SetAttenuationRadius(P.Radius * 100.f);
		L->SetLightColor(MapLinear(P.Color), false);
		L->SetIntensity(P.Power * 26.f * Weather.Night() * Edge);
		L->SetVisibility(true);
	}
}

// ------------------------------------------------------------ comandos

void ARallyWorld::SetWeather(int32 Mode) { Weather.SetMode(Mode); }
void ARallyWorld::SetClock(int32 Mode) { Weather.SetClock(Mode); }
float ARallyWorld::Night() const { return Weather.Night(); }

void ARallyWorld::ApplyQuality(int32 Tier)
{
	TierNow = FMath::Clamp(Tier, 0, 3);
	const rally::QualityTable& Q = rally::QualityOf(TierNow);
	Sun->SetCastShadows(Q.ShadowDistance > 0.f);
	Sun->SetDynamicShadowDistanceMovableLight(Q.ShadowDistance * 100.f);
	Sun->SetDynamicShadowCascades(Q.Cascades);
	Precipitation->SetBudget(Q.Drops);
	Lens->Settings.BloomIntensity = Q.Bloom ? 0.45f : 0.f;
	for (int32 I = 0; I < MeshParts.Num(); ++I) SetRange(MeshParts[I], PartRange[I]);
	for (int32 I = 0; I < Plants.Num(); ++I) SetPlantRange(Plants[I], PlantIsTree[I]);
	LampWait = 0.f;
}

// ------------------------------------------------------------ quebraveis

float ARallyWorld::TryBreak(const FHitResult& Hit, const FVector& CarVelocity, float CarMass)
{
	if (!Data || Hit.GetComponent() != Weak || !BoxOwner.IsValidIndex(Hit.Item)) return -1.f;
	const int32 Owner = BoxOwner[Hit.Item];
	if (Broken[Owner]) return 0.f;
	const rally::BreakableItem& Item = Data->World.Breakables[size_t(Owner)];
	// Mesma conta do original: a placa cede se a pancada passa do limite, e leva parte da velocidade.
	const float Speed = float(CarVelocity.Size()) * 0.01f, Into = FMath::Max(0.f, -float(FVector::DotProduct(CarVelocity, Hit.ImpactNormal)) * 0.01f);
	const float Mass = FMath::Max(CarMass, 100.f), Limit = Item.Strength * FMath::Sqrt(1250.f / Mass);
	if (Into < Limit) return -1.f;
	const float Left = FMath::Sqrt(FMath::Max(0.f, Speed * Speed - Limit * Limit * 0.5f * Into / FMath::Max(Speed, 0.1f)));
	const float After = Left * Mass / (Mass + Item.Mass * 0.85f);

	Broken[Owner] = true;
	for (int32 I = FirstBox[Owner]; I < FirstBox[Owner + 1]; ++I)
	{
		FTransform Away = BoxPlaces[I];
		Away.AddToTranslation(FVector(0.0, 0.0, -500000.0));
		Weak->UpdateInstanceTransform(I, Away, true, false, true);
	}
	if (Item.Id > 0 && Item.Id < BrokenSide * BrokenSide)
	{
		FMemory::Memset(&BrokenPixels[Item.Id * 4], 255, 4);
		bBrokenDirty = true;
	}
	Throw(Item, CarVelocity);
	return FMath::Max(0.f, Speed - After);
}

void ARallyWorld::Throw(const rally::BreakableItem& Item, const FVector& CarVelocity)
{
	UStaticMesh* Mesh = FindMesh(Item.Model);
	if (!Mesh) return;
	if (ShardParts.Num() < MaxShards)
	{
		UStaticMeshComponent* C = NewObject<UStaticMeshComponent>(this);
		C->SetMobility(EComponentMobility::Movable);
		C->SetupAttachment(Base);
		C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		C->SetCanEverAffectNavigation(false);
		C->RegisterComponent();
		ShardParts.Add(C);
		Shards.AddDefaulted();
		NextShard = ShardParts.Num() - 1;
	}
	UStaticMeshComponent* C = ShardParts[NextShard];
	FShard& S = Shards[NextShard];
	NextShard = (NextShard + 1) % MaxShards;
	// O modelo foi gravado no tamanho do primeiro do mesmo tipo.
	float First = 1.f;
	for (const rally::BreakableItem& Other : Data->World.Breakables) if (Other.Model == Item.Model) { First = FMath::Max(Other.Size, 0.05f); break; }
	C->SetStaticMesh(Mesh);
	for (int32 I = 0; I < C->GetNumMaterials(); ++I) C->SetMaterial(I, MaterialFor(Mesh->GetMaterial(I), rally::Surface::Dirt));
	C->SetWorldTransform(FTransform(FRotator(0.0, Item.Yaw, 0.0), RallyUnits::ToUE(Item.Position), FVector(Item.Size / First)));
	C->SetVisibility(true);

	const FVector Flat = CarVelocity.GetSafeNormal2D();
	const FVector Side = FVector::CrossProduct(FVector::UpVector, Flat); // eixo em que o objeto tomba para a frente
	const float Speed = float(CarVelocity.Size2D());
	S.Life = 9.f;
	S.bResting = false;
	switch (Item.How)
	{
	case rally::BreakWay::Topple: // poste: cai em volta da base
		S.Velocity = Flat * Speed * 0.25f;
		S.Spin = Side * FMath::Clamp(Speed * 0.0012f, 1.2f, 3.2f);
		break;
	case rally::BreakWay::Push: // pesado: so escorrega
		S.Velocity = Flat * Speed * 0.45f;
		S.Spin = FVector::UpVector * FMath::FRandRange(-1.2f, 1.2f);
		break;
	case rally::BreakWay::Shatter:
		S.Velocity = Flat * Speed * 0.9f + FVector(0.0, 0.0, 260.0);
		S.Spin = FMath::VRand() * 9.0;
		S.Life = 3.f;
		break;
	default:
		S.Velocity = Flat * Speed * FMath::FRandRange(0.85f, 1.1f) + FMath::VRand() * 120.0 + FVector(0.0, 0.0, FMath::FRandRange(250.f, 480.f));
		S.Spin = Side * FMath::FRandRange(3.f, 8.f) + FMath::VRand() * 3.0;
		break;
	}
}

void ARallyWorld::StepShards(float Dt)
{
	for (int32 I = 0; I < Shards.Num(); ++I)
	{
		FShard& S = Shards[I];
		if (S.Life <= 0.f) continue;
		UStaticMeshComponent* C = ShardParts[I];
		S.Life -= Dt;
		if (S.Life <= 0.f) { C->SetVisibility(false); continue; }
		if (S.bResting) continue;
		S.Velocity.Z -= 981.0 * Dt;
		const FVector From = C->GetComponentLocation();
		FVector To = From + S.Velocity * Dt;
		FHitResult Floor;
		const FCollisionQueryParams Params(SCENE_QUERY_STAT(RallyShard), false);
		const bool bTouch = GetWorld()->LineTraceSingleByObjectType(Floor, FVector(From.X, From.Y, From.Z + 80.0), FVector(To.X, To.Y, To.Z - 4.0), FCollisionObjectQueryParams(ECC_WorldStatic), Params);
		const double Turn = S.Spin.Size();
		FQuat Pose = C->GetComponentQuat();
		if (Turn > 0.01) Pose = FQuat(S.Spin / Turn, Turn * Dt) * Pose;
		if (bTouch)
		{
			To = Floor.ImpactPoint + FVector(0.0, 0.0, 3.0);
			S.Velocity = FVector(S.Velocity.X, S.Velocity.Y, 0.0) * FMath::Exp(-3.2 * Dt) + FVector(0.0, 0.0, S.Velocity.Z < -250.0 ? -S.Velocity.Z * 0.28 : 0.0);
			const bool bLying = FMath::Abs(Pose.GetUpVector().Z) < 0.12;
			S.Spin *= bLying ? 0.0 : FMath::Exp(-0.8 * Dt);
			if (S.Velocity.SizeSquared() < 900.0 && S.Spin.SizeSquared() < 0.2) S.bResting = true;
		}
		C->SetWorldLocationAndRotation(To, Pose);
	}
}

void ARallyWorld::RestoreAll()
{
	for (UStaticMeshComponent* C : ShardParts) if (C) C->SetVisibility(false);
	for (FShard& S : Shards) S.Life = 0.f;
	if (!Data || Broken.Find(true) == INDEX_NONE) return;
	for (TConstSetBitIterator<> It(Broken); It; ++It)
		for (int32 I = FirstBox[It.GetIndex()]; I < FirstBox[It.GetIndex() + 1]; ++I) Weak->UpdateInstanceTransform(I, BoxPlaces[I], true, false, true);
	Broken.Init(false, Broken.Num());
	FMemory::Memzero(BrokenPixels.GetData(), BrokenPixels.Num());
	PaintBroken();
}

void ARallyWorld::PaintBroken()
{
	bBrokenDirty = false;
	if (!BrokenMap || BrokenPixels.Num() == 0) return;
	// A copia vive ate a placa terminar de ler.
	uint8* Copy = static_cast<uint8*>(FMemory::Malloc(BrokenPixels.Num()));
	FMemory::Memcpy(Copy, BrokenPixels.GetData(), BrokenPixels.Num());
	FUpdateTextureRegion2D* Region = new FUpdateTextureRegion2D(0, 0, 0, 0, BrokenSide, BrokenSide);
	BrokenMap->UpdateTextureRegions(0, 1, Region, BrokenSide * 4, 4, Copy, [](uint8* Source, const FUpdateTextureRegion2D* Regions) { FMemory::Free(Source); delete Regions; });
}
