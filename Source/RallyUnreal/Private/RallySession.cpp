#include "RallySession.h"

#include "Engine/Engine.h"
#include "Engine/GameInstance.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"
#include "Kismet/GameplayStatics.h"
#include "Rally/Draft.h"
#include "RallyCamera.h"
#include "RallyCar.h"
#include "RallyContent.h"
#include "RallyProfile.h"
#include "RallyUnits.h"
#include "RallyUnreal.h"
#include "RallyWorld.h"
#include "Sound/SoundWave.h"

namespace
{
const TCHAR* const BotNames[] = {TEXT("CAIO"), TEXT("LARA"), TEXT("TECO"), TEXT("NINA"), TEXT("BRUNO"), TEXT("IARA"), TEXT("DANTE"), TEXT("MALU"),
	TEXT("RICO"), TEXT("ZECA"), TEXT("JADE"), TEXT("OTTO"), TEXT("LINA"), TEXT("TITO"), TEXT("DORA"), TEXT("GAEL")};
constexpr float MenuShift = 0.36f; // o carro fica a direita dos menus

FString RaceTime(float Seconds)
{
	if (Seconds <= 0.f) return TEXT("--:--.--");
	const int32 C = FMath::FloorToInt32(Seconds * 100.f);
	return FString::Printf(TEXT("%d:%02d.%02d"), C / 6000, C / 100 % 60, C % 100);
}
}

URallySession* URallySession::Get(const UObject* WorldContext)
{
	const UWorld* Level = GEngine ? GEngine->GetWorldFromContextObject(WorldContext, EGetWorldErrorMode::ReturnNull) : nullptr;
	UGameInstance* Game = Level ? Level->GetGameInstance() : nullptr;
	return Game ? Game->GetSubsystem<URallySession>() : nullptr;
}

void URallySession::Deinitialize()
{
	Goal = EGoal::None;
	Cars.Reset();
	Field.Reset();
	Super::Deinitialize();
}

TStatId URallySession::GetStatId() const { RETURN_QUICK_DECLARE_CYCLE_STAT(URallySession, STATGROUP_Tickables); }

ARallyCar* URallySession::Car(int32 I) const { return Cars.IsValidIndex(I) && IsValid(Cars[I]) ? Cars[I].Get() : nullptr; }
ARallyCar* URallySession::Player() const { return Car(0); }
ARallyWorld* URallySession::Scenery() const { return World; }
const rally::RaceProgress* URallySession::Progress(int32 I) const { return Field.IsValidIndex(I) ? Field[I].Progress.Get() : nullptr; }
FString URallySession::NameOf(int32 I) const { return I == 0 ? FString(TEXT("VOCÊ")) : Field.IsValidIndex(I) ? Field[I].Name : FString(); }
bool URallySession::WrongWay() const { return CurrentState == ERallyState::Racing && !bFree && Progress(0) && Progress(0)->WrongWaySeconds > 1.2f; }

TArray<int32> URallySession::Standing() const
{
	TArray<int32> Order;
	for (int32 I = 0; I < Field.Num(); ++I) if (Field[I].Progress) Order.Add(I);
	Order.Sort([this](int32 A, int32 B)
	{
		const rally::RaceProgress &X = *Field[A].Progress, &Y = *Field[B].Progress;
		if (X.Finished != Y.Finished) return X.Finished;
		return X.Finished ? X.FinishTime < Y.FinishTime : X.Total() > Y.Total();
	});
	return Order;
}

void URallySession::SetState(ERallyState Next)
{
	if (CurrentState == Next) return;
	CurrentState = Next;
	OnStateChanged.Broadcast();
}

void URallySession::Beep(const TCHAR* Name, float Volume) const
{
	URallyContent* Content = URallyContent::Get(this);
	if (USoundWave* Sound = Content ? Content->Sound(Name) : nullptr) UGameplayStatics::PlaySound2D(this, Sound, Volume);
}

// ------------------------------------------------------------ menu e carga

/** Cria cenario e camera se faltarem e pede o mapa escolhido. Falso se os dados nao existem. */
bool URallySession::OpenMap()
{
	UWorld* Level = GetWorld();
	URallyContent* Content = URallyContent::Get(this);
	URallyProfile* Profile = URallyProfile::Get(this);
	if (!Level || !Content || !Profile || Content->Cars().empty() || Content->Maps().empty())
	{
		UE_LOG(LogRally, Error, TEXT("Sem carros ou mapas: confira Content/Data."));
		return false;
	}
	MapIndex = rally::ClampInt(Profile->Data.Map(), 0, static_cast<int>(Content->Maps().size()) - 1);
	const FString Key = RallyText::ToUE(Content->Maps()[MapIndex].Key);
	const TSharedPtr<const rally::Track> Fresh = Content->LoadTrack(Key);
	if (!Fresh || Fresh->Length() <= 0.f || Fresh->Checkpoints().empty())
	{
		UE_LOG(LogRally, Error, TEXT("Tracado ausente ou estragado: %s"), *Key);
		return false;
	}
	// Os pilotos guardam o endereco do tracado: saem antes de ele mudar.
	Field.Reset();
	Track = Fresh;
	FActorSpawnParameters Params;
	Params.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	if (!IsValid(World)) World = Level->SpawnActor<ARallyWorld>(ARallyWorld::StaticClass(), FTransform::Identity, Params);
	if (!IsValid(Camera)) Camera = Level->SpawnActor<ARallyCamera>(ARallyCamera::StaticClass(), FTransform::Identity, Params);
	if (APlayerController* Owner = UGameplayStatics::GetPlayerController(this, 0))
	{
		Owner->bAutoManageActiveCameraTarget = false;
		if (Owner->GetViewTarget() != Camera) Owner->SetViewTarget(Camera);
	}
	World->Load(Key, Track);
	World->SetWeather(Profile->Data.Weather());
	World->SetClock(Profile->Data.Clock());
	return true;
}

void URallySession::ShowMenu()
{
	if (URallyProfile* Profile = URallyProfile::Get(this)) Profile->Data.Flush();
	UGameplayStatics::SetGamePaused(this, false);
	Leave(1);
	bFree = bHelp = false;
	Loading = 0.f;
	if (!OpenMap()) { Goal = EGoal::None; SetState(ERallyState::Menu); Say(TEXT("FALTAM DADOS DO JOGO")); return; }
	Goal = EGoal::Menu;
	if (!World->IsReady()) SetState(ERallyState::Loading);
	else Load();
}

void URallySession::StartRace(bool bFreeRoam)
{
	if (CurrentState == ERallyState::Loading) return;
	UGameplayStatics::SetGamePaused(this, false);
	Leave(1);
	if (!OpenMap()) { Say(TEXT("FALTAM DADOS DO JOGO")); return; }
	const URallyProfile* Profile = URallyProfile::Get(this);
	const rally::MapInfo& Map = Profile->Data.Maps()[MapIndex];
	bFree = bFreeRoam || Map.Explore;
	bContact = Profile->Data.Contact();
	LapCount = Profile->Data.LapsOn(Map);
	RivalCount = FMath::Min(Profile->Data.Rivals(), rally::ProfileData::MaxCars - 1);
	Dice = rally::NetRandom(FMath::RandRange(1, 2000000000));
	const int32 All = static_cast<int32>(Profile->Data.Cars().size());
	Pool = Shuffle(FMath::Min(All, FMath::Max(RivalCount + 2, 5)));
	Force = Shuffle(RivalCount);
	Called = Shuffle(UE_ARRAY_COUNT(BotNames));
	Loading = 0.f;
	Goal = EGoal::Race;
	SetState(ERallyState::Loading);
}

void URallySession::Restart() { if (CurrentState != ERallyState::Loading) StartRace(bFree); }

/** Um passo da carga por quadro, atras da tela de carregamento. */
void URallySession::Load()
{
	if (!IsValid(World)) return;
	Loading = World->Progress() * (Goal == EGoal::Race ? 0.8f : 1.f);
	if (!World->IsReady()) return;
	if (!World->LoadError.IsEmpty())
	{
		// Sem cenario nao ha chao: melhor dizer o que falta do que soltar os carros no vazio.
		Goal = EGoal::None;
		Leave(0);
		SetState(ERallyState::Menu);
		Say(World->LoadError);
		return;
	}
	const URallyProfile* Profile = URallyProfile::Get(this);
	if (!Player()) { Cars.Reset(); Cars.Add(NewCar()); }
	if (Goal == EGoal::Menu)
	{
		Goal = EGoal::None;
		RivalCount = 0;
		Field.SetNum(1);
		DressPlayer(Profile->ShownCar());
		Line();
		Camera->bOrbit = true;
		Camera->Shift = MenuShift;
		Camera->Snap();
		SetState(ERallyState::Menu);
		return;
	}
	if (Field.Num() == 0) { Field.SetNum(1); DressPlayer(Profile->Data.Car()); return; }
	if (Cars.Num() <= RivalCount) { AddRival(Cars.Num() - 1); Loading = 0.8f + 0.2f * static_cast<float>(Cars.Num()) / static_cast<float>(RivalCount + 1); return; }

	// Grid de dois em dois, na ordem sorteada. No passeio o jogador fica atras: quem ainda esta parado levaria batida na traseira.
	const TArray<int32> Rows = Shuffle(Cars.Num());
	for (int32 I = 0; I < Cars.Num(); ++I) Field[I].Row = Rows[I];
	if (bFree)
		for (int32 I = 1; I < Cars.Num(); ++I) if (Field[I].Row == Cars.Num() - 1) { Swap(Field[I].Row, Field[0].Row); break; }
	Goal = EGoal::None;
	Line();
	Camera->bOrbit = false;
	Camera->Shift = 0.f;
	Camera->SetView(Profile->Data.View());
	CountdownLeft = bFree ? 0.05f : 3.6f;
	SetState(ERallyState::Countdown);
}

ARallyCar* URallySession::NewCar()
{
	FActorSpawnParameters Params;
	Params.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	ARallyCar* Fresh = GetWorld()->SpawnActor<ARallyCar>(ARallyCar::StaticClass(), FTransform(RallyUnits::ToUE(Track->At(0.f).Position) + FVector(0.0, 0.0, 5000.0 + 1000.0 * Cars.Num())), Params);
	Fresh->Scenery = World;
	Fresh->OnExplode.AddUObject(this, &URallySession::Exploded);
	if (Cars.Num() == 0) Fresh->OnImpact.AddUObject(this, &URallySession::PlayerHit);
	return Fresh;
}

void URallySession::DressPlayer(int32 CarIndex)
{
	const URallyProfile* Profile = URallyProfile::Get(this);
	ARallyCar* Mine = Player();
	Mine->bAutopilot = false;
	Mine->bManual = Profile->Data.Manual();
	Mine->Configure(Profile->SpecOf(CarIndex), Profile->Data.Look(CarIndex), Track, true);
	Mine->SetGhost(!bContact);
	Camera->Follow(Mine);
}

void URallySession::AddRival(int32 K)
{
	const URallyProfile* Profile = URallyProfile::Get(this);
	const std::vector<rally::CarSpec>& All = Profile->Data.Cars();
	const int32 Count = static_cast<int32>(All.size()), Range = Pool.Num();
	// Ordem de preco tambem e ordem de desempenho: os rivais vem de carros proximos do escolhido.
	const int32 First = FMath::Clamp(Profile->Data.Car() - Range / 2, 0, Count - Range);
	const rally::CarSpec& Stock = All[First + Pool[K % Range]];
	rally::CarLook Look = rally::CarLook::For(Stock);
	for (const int32 Part : {0, 1, 2, 3, 5}) Look.Step(Part, Dice.Next(0, rally::CarLook::CountOf(Part)));
	const int32 Paints = static_cast<int32>(rally::CarLook::Paints().size());
	Look.DecalColor = (Look.Paint + Dice.Next(1, Paints)) % Paints;
	Look.Number = Dice.Next(2, 100);
	// Pecas no nivel das do jogador: preparar o carro ajuda, mas a corrida continua disputada.
	const rally::CarParts Parts = rally::CarParts::Random(Profile->Data.Parts(Profile->Data.Car()).Stage() * 0.9f, [this] { return Dice.NextDouble(); });

	ARallyCar* Fresh = NewCar();
	Cars.Add(Fresh);
	FRacer& R = Field.AddDefaulted_GetRef();
	R.Name = BotNames[Called[K % Called.Num()]];
	R.Nature = rally::Nature::Draw(Dice, Profile->Data.Level(), RivalCount > 1 ? FMath::Lerp(0.94f, 1.05f, static_cast<float>(Force[K]) / static_cast<float>(RivalCount - 1)) : 1.f);
	R.Driver = MakeUnique<rally::AiDriver>(*Track, R.Nature);
	Fresh->Configure(Parts.Apply(Stock), Look, Track, false);
}

/** Tira da pista os carros a partir de Keep. */
void URallySession::Leave(int32 Keep)
{
	Field.Reset();
	if (Keep == 0 && IsValid(Camera)) Camera->Follow(nullptr);
	while (Cars.Num() > Keep)
	{
		if (ARallyCar* Gone = Cars.Pop().Get(); IsValid(Gone)) Gone->Destroy();
	}
}

/** Numeros de 0 a Count - 1 em ordem sorteada. */
TArray<int32> URallySession::Shuffle(int32 Count)
{
	TArray<int32> A;
	for (int32 I = 0; I < Count; ++I) A.Add(I);
	for (int32 I = Count - 1; I > 0; --I) A.Swap(I, Dice.Next(0, I + 1));
	return A;
}

/** Todos parados no grid, inteiros. */
void URallySession::Line()
{
	World->RestoreAll();
	for (int32 I = 0; I < Cars.Num(); ++I)
	{
		FRacer& R = Field[I];
		ARallyCar& C = *Cars[I];
		const float At = rally::RaceProgress::GridOffset - static_cast<float>(R.Row / 2) * 8.5f - static_cast<float>(R.Row % 2) * 2.5f;
		C.bEngaged = false;
		C.DriveInput = rally::DriveInput();
		C.Draft = 0.f;
		C.Place(At, R.Row % 2 == 0 ? -2.3f : 2.3f);
		R.Progress = MakeUnique<rally::RaceProgress>(*Track, bFree ? rally::RaceProgress::FreeRoam : LapCount);
		R.Progress->Step(0.f, C.RoadDistance(), C.RoadLateral(), 0.f);
		R.Limp = 0.f;
		if (R.Driver) R.Driver->Reset();
	}
	PlayerPosition = Field[0].Row + 1;
	DriftPoints.Clear();
	EarnedCoins = 0;
	bRecord = bHelp = false;
	Cooldown = Overturned = Stuck = Lost = Ghost = PlayerDraft = 0.f;
}

void URallySession::RefreshCar()
{
	const URallyProfile* Profile = URallyProfile::Get(this);
	if (CurrentState != ERallyState::Menu || !Profile || !Player() || Field.Num() == 0) return;
	DressPlayer(Profile->ShownCar());
	Line();
}

void URallySession::SetPaused(bool bPaused)
{
	if (bPaused && (CurrentState == ERallyState::Racing || CurrentState == ERallyState::Countdown))
	{
		BeforePause = CurrentState;
		UGameplayStatics::SetGamePaused(this, true);
		if (URallyProfile* Profile = URallyProfile::Get(this)) Profile->Data.Flush();
		SetState(ERallyState::Paused);
	}
	else if (!bPaused && CurrentState == ERallyState::Paused)
	{
		UGameplayStatics::SetGamePaused(this, false);
		SetState(BeforePause);
	}
}

void URallySession::ToggleGearbox()
{
	URallyProfile* Profile = URallyProfile::Get(this);
	ARallyCar* Mine = Player();
	if (!Profile || !Mine) return;
	Mine->bManual = !Mine->bManual;
	Profile->Data.SetManual(Mine->bManual);
	if (Mine->bManual && Mine->Gear() == 0) Mine->ShiftUp();
	Say(Mine->bManual ? TEXT("CÂMBIO MANUAL") : TEXT("CÂMBIO AUTOMÁTICO"));
}

void URallySession::NextCamera()
{
	if (!IsValid(Camera) || Camera->bOrbit) return;
	Camera->Next();
	if (URallyProfile* Profile = URallyProfile::Get(this)) Profile->Data.SetView(static_cast<int>(Camera->View()));
}

// ------------------------------------------------------------ corrida

void URallySession::Tick(float DeltaSeconds)
{
	if (Goal != EGoal::None) { Load(); return; }
	if (CurrentState == ERallyState::Countdown || CurrentState == ERallyState::Racing || CurrentState == ERallyState::Finished) TickRace(FMath::Min(DeltaSeconds, 0.1f));
}

void URallySession::TickRace(float Dt)
{
	if (!Track || !IsValid(World) || Cars.Num() == 0 || Field.Num() != Cars.Num()) return;
	for (const TObjectPtr<ARallyCar>& C : Cars) if (!IsValid(C)) return; // o nivel esta saindo
	Cooldown -= Dt;
	if (CurrentState == ERallyState::Countdown)
	{
		const int32 Before = FMath::CeilToInt32(CountdownLeft);
		CountdownLeft -= Dt;
		const int32 Now = FMath::CeilToInt32(CountdownLeft);
		if (!bFree && Now != Before && Now >= 1 && Now <= 3) Beep(TEXT("Bipe"), 0.6f);
		if (CountdownLeft <= 0.f)
		{
			CountdownLeft = 0.f;
			for (ARallyCar* C : Cars) C->bEngaged = true;
			if (!bFree) { Beep(TEXT("Largada"), 0.8f); Say(TEXT("VAI!")); }
			SetState(ERallyState::Racing);
		}
	}
	const float Rain = World->Climate().Rain();
	for (int32 I = 0; I < Cars.Num(); ++I)
	{
		Cars[I]->Rain = Rain;
		if (Field[I].Driver) Steer(I, Dt);
	}
	if (CurrentState == ERallyState::Countdown) return;
	Drafts(Dt);
	for (int32 I = 0; I < Cars.Num(); ++I)
	{
		rally::RaceProgress& P = *Field[I].Progress;
		const int32 Checkpoint = P.NextCheckpoint;
		const float Forward = rally::Dot(RallyUnits::FromUE(Cars[I]->GetVelocity()), Track->At(Cars[I]->RoadDistance()).Forward);
		if (P.Step(Dt, Cars[I]->RoadDistance(), Cars[I]->RoadLateral(), Forward) && I == 0 && CurrentState == ERallyState::Racing) Passed(Checkpoint);
	}
	if (CurrentState != ERallyState::Racing) return;
	if (!bFree) Place();
	const ARallyCar& Mine = *Cars[0];
	const int32 Coins = DriftPoints.Step(Dt, Mine.SpeedKmh(), Mine.SlipAngle(), Mine.GroundedWheels(), Mine.GetForwardSpeed() > 0.f);
	if (Coins > 0)
	{
		URallyProfile::Get(this)->Data.Earn(Coins, true);
		Beep(TEXT("Moeda"), 0.35f);
		Say(FString::Printf(TEXT("DRIFT  +%d MOEDAS"), Coins));
	}
	Watch(Dt);
}

void URallySession::Place()
{
	PlayerPosition = Standing().IndexOfByKey(0) + 1;
}

void URallySession::Steer(int32 I, float Dt)
{
	FRacer& R = Field[I];
	ARallyCar& C = *Cars[I];
	rally::DriveInput& Out = C.bAutopilot ? C.AutoInput : C.DriveInput;
	Out = rally::DriveInput();
	if (CurrentState == ERallyState::Countdown) { Out.Throttle = 0.35f; return; }
	// Quebrado: sai da frente devagar e volta consertado.
	const rally::Damage& Hurt = C.Damage();
	R.Limp = Hurt.Broken() ? R.Limp + Dt : 0.f;
	if (I > 0 && R.Limp > (Hurt.Limp() <= 0.f ? 4.f : 7.f))
	{
		const float At = Hurt.Wrecked ? R.Progress->LastGate() : R.Progress->RespawnDistance();
		if (Clear(I, At)) { Put(I, At); return; }
	}
	if (Hurt.Wrecked) return;

	// Carro mais proximo a frente, para desviar.
	float Gap = 99.f, Side = 0.f;
	int32 Ahead = INDEX_NONE;
	for (int32 K = 0; K < Cars.Num(); ++K)
	{
		if (K == I) continue;
		const float D = rally::Repeat(Cars[K]->RoadDistance() - C.RoadDistance(), Track->Length());
		if (D > 0.5f && D < Gap && FMath::Abs(Cars[K]->RoadLateral()) < 9.f) { Gap = D; Side = Cars[K]->RoadLateral(); Ahead = K; }
	}
	const URallyProfile* Profile = URallyProfile::Get(this);
	// Ritmo levemente ajustado pela distancia ao jogador, para a disputa nao acabar cedo.
	const float Pace = World->Map() && World->Map()->Explore ? 0.55f : bFree || I == 0 ? 1.f : rally::RivalPace(Profile->Data.Level(), R.Progress->Total() - Field[0].Progress->Total());
	R.Driver->Rain = C.Rain;
	Out = R.Driver->Step(Dt, RallyUnits::FromUE(C.FromCar(rally::Vec3())), RallyUnits::DirFromUE(C.GetActorForwardVector()), RallyUnits::FromUE(C.GetVelocity()), C.RoadDistance(), C.RoadLateral(), Gap, Side, Pace, C.Spec().Grip);
	if (Ahead != INDEX_NONE && rally::MustBrake(C.GetForwardSpeed(), Cars[Ahead]->GetForwardSpeed(), Gap, C.RoadLateral(), Side)) { Out.Throttle = 0.f; Out.Brake = 1.f; }
	if ((R.Driver->WantsRespawn() || Sunk(I)) && Clear(I, R.Progress->RespawnDistance())) Back(I);
}

void URallySession::Drafts(float Dt)
{
	TArray<rally::DraftCar, TInlineAllocator<rally::ProfileData::MaxCars>> All;
	for (const ARallyCar* C : Cars)
	{
		rally::DraftCar& D = All.AddDefaulted_GetRef();
		D.Position = RallyUnits::FromUE(C->GetActorLocation());
		D.Forward = RallyUnits::DirFromUE(C->GetActorForwardVector());
		D.Speed = C->GetForwardSpeed();
	}
	for (int32 I = 0; I < Cars.Num(); ++I)
	{
		float Best = 0.f;
		if (Cars[I]->GroundedWheels() > 0) for (int32 K = 0; K < Cars.Num(); ++K) if (K != I) Best = FMath::Max(Best, rally::DraftBehind(All[I], All[K]));
		Cars[I]->Draft = rally::DraftStep(Cars[I]->Draft, Best, Dt);
	}
	PlayerDraft = Cars[0]->Draft;
}

/** Percebe quando o jogador precisa voltar a pista: oferece o botao e, se ele estiver mesmo preso, volta sozinho. */
void URallySession::Watch(float Dt)
{
	ARallyCar& Mine = *Cars[0];
	const rally::DriveInput& D = Mine.DriveInput;
	const float Speed = Mine.SpeedKmh();
	const bool bBroken = Mine.Damage().Broken();
	// Segurar o freio parado, no manual, nao e estar preso.
	const bool bPushing = Mine.Gear() != 0 && D.Handbrake < 0.5f && (D.Throttle > 0.4f || (!Mine.bManual && D.Brake > 0.4f));
	Overturned = Mine.GetActorUpVector().Z < 0.35 && Speed < 15.f ? Overturned + Dt : 0.f;
	Stuck = bPushing && Speed < 6.f ? Stuck + Dt : FMath::Max(0.f, Stuck - Dt * 2.f);
	Lost = !bFree && FMath::Abs(Mine.RoadLateral()) > 14.f ? Lost + Dt : 0.f;
	bHelp = bBroken || Overturned > 0.4f || Stuck > 1.8f || Lost > 1.5f || WrongWay();
	// Quebrado, quem decide a hora de restaurar e o jogador.
	if (((Overturned > 1.5f || Stuck > 4.f) && !bBroken) || Sunk(0)) Respawn();
	if (Ghost <= 0.f) return;
	Ghost -= Dt;
	if (Ghost > 0.f) return;
	// So volta a bater quando nao ha ninguem encostado.
	for (int32 I = 1; I < Cars.Num(); ++I)
		if (FVector::DistSquared(Cars[I]->GetActorLocation(), Mine.GetActorLocation()) < 30.0 * 10000.0) { Ghost = 0.2f; return; }
	Mine.SetGhost(!bContact);
}

void URallySession::Passed(int32 Checkpoint)
{
	if (bFree) return;
	rally::RaceProgress& P = *Field[0].Progress;
	URallyProfile* Profile = URallyProfile::Get(this);
	Beep(TEXT("Bipe"), 0.6f);
	if (P.NextCheckpoint != 0 && !P.Finished) { Say(FString::Printf(TEXT("CHECKPOINT %d"), Checkpoint + 1)); return; }
	Profile->Data.TryLap(MapIndex, P.LastLap);
	if (P.Finished) { Finish(); return; }
	Say((P.Lap + 1 >= LapCount ? TEXT("VOLTA FINAL  ") : TEXT("VOLTA  ")) + RaceTime(P.LastLap));
}

void URallySession::Finish()
{
	URallyProfile* Profile = URallyProfile::Get(this);
	// O drift que ainda estava em andamento conta na chegada.
	if (const int32 Last = DriftPoints.Finish(); Last > 0) Profile->Data.Earn(Last, true);
	bRecord = Profile->Data.TryRace(MapIndex, LapCount, Field[0].Progress->FinishTime);
	Place();
	EarnedCoins = rally::ProfileData::Reward(PlayerPosition, Profile->Data.Maps()[MapIndex], Profile->Data.Level(), bRecord, LapCount, Cars.Num() - 1);
	Profile->Data.Earn(EarnedCoins);
	bHelp = false;
	// Depois da linha, o computador leva o carro.
	Field[0].Driver = MakeUnique<rally::AiDriver>(*Track, 0.7f, 0.f);
	Cars[0]->bManual = false;
	Cars[0]->bAutopilot = true;
	Camera->bOrbit = true;
	Camera->Shift = MenuShift;
	Camera->Snap();
	Beep(TEXT("Largada"), 0.8f);
	SetState(ERallyState::Finished);
}

// ------------------------------------------------------------ volta a pista

bool URallySession::Clear(int32 I, float At) const
{
	const float Whole = Track->Length();
	for (int32 K = 0; K < Cars.Num(); ++K)
		if (K != I && FMath::Abs(rally::Repeat(Cars[K]->RoadDistance() - At + Whole * 0.5f, Whole) - Whole * 0.5f) < 7.f) return false;
	return true;
}

bool URallySession::Sunk(int32 I) const
{
	const rally::Vec3 P = RallyUnits::FromUE(Cars[I]->FromCar(rally::Vec3()));
	return P.y < Track->WaterLevel(P.x, P.z) - 0.35f;
}

void URallySession::Put(int32 I, float At)
{
	FRacer& R = Field[I];
	R.Limp = 0.f;
	for (int32 Tries = 0; Tries < rally::ProfileData::MaxCars && !Clear(I, At); ++Tries) At -= 8.f;
	Cars[I]->Place(At, I == 0 ? 0.f : R.Nature.Lane);
	if (R.Driver) R.Driver->Reset();
	if (I == 0) Settle();
}

void URallySession::Back(int32 I)
{
	// Quebrado, volta do ultimo checkpoint; so fora da pista, do ponto mais perto.
	const rally::RaceProgress& P = *Field[I].Progress;
	Put(I, I == 0 && Cars[0]->Damage().Broken() ? P.LastGate() : P.RespawnDistance());
}

void URallySession::Respawn()
{
	if (CurrentState != ERallyState::Racing || Cooldown > 0.f || !Player() || Field.Num() == 0) return;
	if (bFree) BackFree();
	else Back(0);
}

/** No passeio livre volta para a estrada mais proxima, seja o circuito ou uma estrada do campo, no sentido em que o carro ia. */
void URallySession::BackFree()
{
	ARallyCar& Mine = *Cars[0];
	const rally::Vec3 P = RallyUnits::FromUE(Mine.GetActorLocation()), Facing = RallyUnits::DirFromUE(Mine.GetActorForwardVector());
	const rally::Path* Best = &Track->Main;
	float At = 0.f, Side = 0.f, Height = 0.f;
	Best->Project(P.x, P.z, At, Side, Height);
	float Nearest = FMath::Abs(Side);
	for (const rally::Track::Side& Road : Track->Extra)
	{
		float D = 0.f, L = 0.f;
		if (!Road.Road.Near(P.x, P.z, Nearest)) continue;
		Road.Road.Project(P.x, P.z, D, L, Height);
		if (FMath::Abs(L) < Nearest) { Nearest = FMath::Abs(L); Best = &Road.Road; At = D; }
	}
	const rally::Sample S = Best->At(At);
	const rally::Vec3 Way = rally::Dot(Facing, S.Forward) < 0.f ? S.Forward * -1.f : S.Forward;
	Mine.PlaceFree(FTransform(FRotationMatrix::MakeFromXZ(RallyUnits::DirToUE(Way), FVector::UpVector).ToQuat(), RallyUnits::ToUE(S.Position)));
	Settle();
}

/** Volta andando e, por dois segundos, atravessa os adversarios em vez de bater neles. */
void URallySession::Settle()
{
	Cooldown = 0.6f;
	DriftPoints.Drop();
	Overturned = Stuck = Lost = 0.f;
	bHelp = false;
	Cars[0]->Roll(8.f);
	Cars[0]->SetGhost(true);
	Ghost = 2.f;
	Camera->Snap();
}

// ------------------------------------------------------------ batidas

void URallySession::PlayerHit(float Speed, const FVector&)
{
	if (Speed > 4.5f && CurrentState == ERallyState::Racing && DriftPoints.Drop()) Say(TEXT("DRIFT PERDIDO"));
}

/** A explosao empurra e estraga quem esta perto. */
void URallySession::Exploded(ARallyCar* Which)
{
	if (Which == Player()) Say(TEXT("CARRO DESTRUÍDO"));
	constexpr float Range = 9.f;
	for (ARallyCar* C : Cars)
	{
		if (!IsValid(C) || C == Which || (!bContact && (C->IsPlayer() || Which->IsPlayer()))) continue;
		const FVector To = (C->GetActorLocation() - Which->GetActorLocation()) * 0.01;
		const float Far = static_cast<float>(To.Size());
		if (Far > Range || Far < 0.1f) continue;
		C->Shove((To / Far + FVector(0.0, 0.0, 0.5)).GetSafeNormal() * ((Range - Far) * 1.1f));
	}
}
