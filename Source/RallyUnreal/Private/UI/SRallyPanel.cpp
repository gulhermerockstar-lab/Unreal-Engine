#include "UI/SRallyPanel.h"

#include "RallyCar.h"
#include "RallyContent.h"
#include "RallyGraphics.h"
#include "RallyPlayerController.h"
#include "RallyProfile.h"
#include "RallySession.h"
#include "RallyUnits.h"
#include "UI/RallyUi.h"

using namespace RallyUi;

void SRallyPanel::Construct(const FArguments& InArgs)
{
	Player = InArgs._Player;
	SetCanTick(true);
	ForceVolatile(true);
}

void SRallyPanel::Notify(const FString& Text)
{
	Message = Text;
	MessageTime = 2.f;
}

void SRallyPanel::Restart()
{
	Water = 78.f;
	RpmShown = SpeedShown = MessageTime = GoTime = 0.f;
	if (const URallyProfile* Profile = URallyProfile::Get(Player.Get()))
	{
		if (!Profile->Data.Maps().empty()) LoadRoute(RallyText::ToUE(Profile->Data.Maps()[Profile->Data.Map()].Key));
	}
}

void SRallyPanel::LoadRoute(const FString& MapKey)
{
	if (RouteKey == MapKey) return;
	RouteKey = MapKey;
	Roads.Reset();
	URallyContent* Content = URallyContent::Get(Player.Get());
	const TSharedPtr<const rally::Track> Track = Content ? Content->LoadTrack(MapKey) : nullptr;
	if (!Track.IsValid()) return;
	auto Add = [this](const rally::Path& Road)
	{
		TArray<FVector2f>& Line = Roads.AddDefaulted_GetRef();
		const int32 Count = static_cast<int32>(Road.Samples.size()), Skip = FMath::Max(1, FMath::RoundToInt32(12.f / FMath::Max(Road.Step, 0.1f)));
		for (int32 I = 0; I < Count; I += Skip) Line.Emplace(Road.Samples[I].Position.x, Road.Samples[I].Position.z);
		if (Count > 0) Line.Emplace(Road.Samples[Road.Closed ? 0 : Count - 1].Position.x, Road.Samples[Road.Closed ? 0 : Count - 1].Position.z);
	};
	Add(Track->Main);
	for (const auto& Side : Track->Extra) Add(Side.Road);
	FBox2f Bounds(ForceInit);
	for (const FVector2f& Point : Roads[0]) Bounds += Point;
	RouteMiddle = Bounds.GetCenter();
	RouteSize = FMath::Max(1.f, Bounds.GetSize().GetMax());
}

void SRallyPanel::Tick(const FGeometry&, const double, const float Dt)
{
	const URallySession* Session = URallySession::Get(Player.Get());
	const ARallyCar* Car = Session ? Session->Player() : nullptr;
	if (!Car) return;
	const float Ease = 1.f - FMath::Exp(-Dt * 22.f), Redline = FMath::Max(1.f, Car->Spec().Redline), Speed = Car->SpeedKmh();
	RpmShown += (Car->Rpm() - RpmShown) * Ease;
	SpeedShown += (Speed - SpeedShown) * Ease;
	MessageTime = FMath::Max(0.f, MessageTime - Dt);
	Blink = FMath::Fmod(Blink + Dt, 1.f);
	GoTime = Session->State() == ERallyState::Countdown ? 0.9f : FMath::Max(0.f, GoTime - Dt);
	// Agua do motor (Coolant.cs): so informa.
	const float Revs = FMath::Clamp(Car->Rpm() / Redline, 0.f, 1.f), Health = FMath::Min(Car->Damage().Health, 1.f - 0.75f * Car->Damage().Overheat);
	const float Heat = 84.f + 34.f * Car->Throttle() * Revs + 9.f * Revs + (1.f - Health) * 44.f, Air = 20.f * FMath::Clamp(Speed / 130.f, 0.f, 1.f) * (0.35f + 0.65f * Health);
	const float Target = FMath::Clamp(FMath::Max(Heat - Air, 84.f), 50.f, 130.f);
	Water += (Target - Water) * (1.f - FMath::Exp(-Dt / (Target > Water ? 16.f : 11.f)));
}

int32 SRallyPanel::OnPaint(const FPaintArgs&, const FGeometry& AllottedGeometry, const FSlateRect&, FSlateWindowElementList& OutDrawElements, int32 LayerId, const FWidgetStyle&, bool) const
{
	const ARallyPlayerController* Control = Player.Get();
	const URallySession* Session = URallySession::Get(Control);
	const URallyProfile* Profile = URallyProfile::Get(Control);
	const ARallyCar* Car = Session ? Session->Player() : nullptr;
	if (!Control || !Profile || !Car) return LayerId;
	const FVector2f Size(AllottedGeometry.GetLocalSize());
	// Cada bloco pinta fundo, desenho e texto na ordem; camadas do mesmo numero respeitam a ordem de chegada so entre iguais,
	// entao as funcoes usam Layer, +1 e +2.
	const FPainter P{AllottedGeometry, OutDrawElements, LayerId};
	PaintRace(P, *Session, Size.X);
	PaintMap(P, *Session, *Car);
	if (Control->Options.Panel == 1) PaintSimple(P, *Car, Size.X, Size.Y, Profile->Data.Manual()); else PaintDials(P, *Car, Size.X, Size.Y, Profile->Data.Manual());
	PaintDamage(P, *Car, Size.X, Size.Y);
	PaintNotices(P, *Session, Size.X, Size.Y);

	if (Profile->Data.Meter())
	{
		if (const URallyGraphics* Graphics = URallyGraphics::Get(Control))
		{
			const FPainter Top{AllottedGeometry, OutDrawElements, LayerId + 2};
			Top.Text(FString::Printf(TEXT("%.0f FPS   %.1f ms"), Graphics->Fps(), Graphics->FrameMs()), 42.f, 452.f, 26.f, Graphics->Fps() < 28.f ? Red : Soft, 0.f, false);
		}
	}
	return LayerId + 6;
}

void SRallyPanel::PaintRace(const FPainter& P, const URallySession& Session, float W) const
{
	const FPainter Over{P.Area, P.Out, P.Layer + 1}, Top{P.Area, P.Out, P.Layer + 2};
	const rally::RaceProgress* Mine = Session.Progress(0);
	const URallyProfile* Profile = URallyProfile::Get(Player.Get());
	if (Mine && !Session.IsFreeRoam())
	{
		P.Box(36.f, 30.f, 372.f, 136.f, Ink, 26.f);
		Over.Box(48.f, 42.f, 142.f, 112.f, Session.Position() == 1 ? Amber.CopyWithNewOpacity(0.9f) : Tone(0.16f, 0.21f, 0.29f, 0.85f), 20.f);
		Top.Text(FString::Printf(TEXT("P%d"), Session.Position()), 119.f, 86.f, 82.f, Paper);
		Top.Text(FString::Printf(TEXT("DE %d"), Session.Racers()), 119.f, 136.f, 25.f, Soft);
		Top.Text(FString::Printf(TEXT("VOLTA %d/%d"), FMath::Min(Mine->Lap + 1, Session.Laps()), Session.Laps()), 210.f, 66.f, 36.f, Paper, 0.f);
		const TSharedPtr<const rally::Track> Track = URallyContent::Get(Player.Get())->LoadTrack(RouteKey);
		if (Track.IsValid() && Track->Length() > 1.f)
		{
			Top.Text(FString::Printf(TEXT("CP %d/%d"), Mine->NextCheckpoint, static_cast<int32>(Track->Checkpoints().size())), 210.f, 105.f, 29.f, Soft, 0.f, false);
			const float Whole = Track->Length() * Session.Laps();
			Over.Box(210.f, 133.f, 180.f, 12.f, Quiet, 6.f);
			Top.Box(210.f, 133.f, 180.f * FMath::Clamp(Mine->Total() / Whole, 0.f, 1.f), 12.f, Amber, 6.f);
		}
		const float X = W * 0.5f;
		P.Box(X - 172.f, 30.f, 344.f, 136.f, Ink, 26.f);
		Top.Text(Mine->LapTime > 0.f ? Clock(Mine->LapTime) : TEXT("0:00.00"), X, 78.f, 70.f, Paper);
		Over.Box(X - 148.f, 118.f, 296.f, 2.4f, Quiet);
		const float Best = Profile->Data.BestLap(Profile->Data.Map());
		Top.Text(Mine->LastLap > 0.f ? TEXT("ÚLTIMA ") + Clock(Mine->LastLap) : Best > 0.f ? TEXT("MELHOR ") + Clock(Best) : TEXT("PRIMEIRA VEZ AQUI"), X, 141.f, 29.f, Soft, 0.5f, false);
	}
	const rally::DriftScore& Drift = Session.Drift();
	if (Drift.Points > 20.f)
	{
		Top.Text(Coins(FMath::RoundToInt32(Drift.Points)), W * 0.5f, 224.f, 88.f, Amber);
		Top.Text(FString::Printf(TEXT("DRIFT x%d   +%d MOEDAS"), Drift.Multiplier, Drift.Points >= rally::DriftScore::Least ? FMath::Min(300, FMath::FloorToInt32(Drift.Points / 25.f)) : 0), W * 0.5f, 292.f, 36.f, Paper);
	}
}

void SRallyPanel::PaintMap(const FPainter& P, const URallySession& Session, const ARallyCar& Car) const
{
	if (Roads.Num() == 0) return;
	const FPainter Over{P.Area, P.Out, P.Layer + 1}, Top{P.Area, P.Out, P.Layer + 2};
	constexpr float X = 158.f, Y = 304.f, R = 122.f;
	P.Disc(X, Y, R, Ink, Quiet, 2.4f);
	const rally::Vec3 Where = RallyUnits::FromUE(Car.GetActorLocation()), Ahead = RallyUnits::DirFromUE(Car.GetActorForwardVector());
	// Girando: a frente do carro aponta para cima e cabem 190 m ate a borda. Inteiro: norte para cima, a pista toda.
	const bool bWhole = Player->Options.MapKind == 1;
	const float Turn = bWhole ? 0.f : FMath::Atan2(Ahead.x, Ahead.z), C = FMath::Cos(Turn), S = FMath::Sin(Turn);
	const float Scale = bWhole ? (R * 1.62f) / RouteSize : R / 190.f;
	const FVector2f Middle = bWhole ? RouteMiddle : FVector2f(Where.x, Where.z);
	auto Spot = [&](float Px, float Pz) { const float Dx = Px - Middle.X, Dz = Pz - Middle.Y; return FVector2f(X + (Dx * C - Dz * S) * Scale, Y - (Dx * S + Dz * C) * Scale); };
	const float Edge = FMath::Square(R - 7.f);
	auto Inside = [Edge](const FVector2f& Q) { return FMath::Square(Q.X - X) + FMath::Square(Q.Y - Y) < Edge; };
	TArray<FVector2f> Run;
	for (int32 I = Roads.Num() - 1; I >= 0; --I)
	{
		if (bWhole && I > 0) continue;
		Run.Reset();
		for (const FVector2f& Point : Roads[I])
		{
			const FVector2f Q = Spot(Point.X, Point.Y);
			if (Inside(Q)) { Run.Add(Q); continue; }
			Over.Line(Run, I == 0 ? Paper : Soft, I == 0 ? 7.f : 4.f);
			Run.Reset();
		}
		Over.Line(Run, I == 0 ? Paper : Soft, I == 0 ? 7.f : 4.f);
	}
	for (int32 I = 1; I < Session.Racers(); ++I)
	{
		const ARallyCar* Other = Session.Car(I);
		if (!Other) continue;
		const rally::Vec3 At = RallyUnits::FromUE(Other->GetActorLocation());
		const FVector2f Q = Spot(At.x, At.z);
		if (Inside(Q)) Top.Disc(Q.X, Q.Y, 7.f, Blue);
	}
	const FVector2f Me = Spot(Where.x, Where.z);
	const float Point = bWhole ? FMath::Atan2(Ahead.x, Ahead.z) : 0.f;
	auto Tip = [&](float Degrees, float Far) { const float A = Point + FMath::DegreesToRadians(Degrees); return FVector2f(Me.X + FMath::Sin(A) * Far, Me.Y - FMath::Cos(A) * Far); };
	Top.Line({Tip(0.f, 15.f), Tip(140.f, 13.f), Tip(180.f, 5.f), Tip(220.f, 13.f), Tip(0.f, 15.f)}, Red, 6.f);
}

void SRallyPanel::PaintDials(const FPainter& P, const ARallyCar& Car, float W, float H, bool bManual) const
{
	const FPainter Over{P.Area, P.Out, P.Layer + 1}, Top{P.Area, P.Out, P.Layer + 2};
	const bool bPhone = Player->bTouching;
	constexpr float Sweep = 130.f;
	const float Size = bPhone ? 210.f : 296.f, R = Size * 0.5f, Y = bPhone ? 138.f + R : H - 28.f - R, Right = W - 36.f - R, Left = Right - Size - 14.f;
	const float Redline = FMath::Max(1000.f, Car.Spec().Redline), Fast = Car.Spec().TopSpeedKmh();
	const int32 Thousands = FMath::CeilToInt32(Redline * 1.06f / 1000.f), Step = Thousands > 10 ? 2 : 1, Parts = FMath::DivideAndRoundUp(Thousands, Step);
	const float TopRpm = Parts * Step * 1000.f, RedFrom = Redline * 0.93f / TopRpm;
	int32 Each = 30;
	while (Each * 6 < Fast * 1.06f) Each += 10;

	auto Dial = [&](float X, float Now, int32 Count, int32 Unit, float RedAt, const FLinearColor& Cool)
	{
		P.Disc(X, Y, R, Ink, Quiet, 2.4f);
		const float Turn = FMath::Lerp(-Sweep, Sweep, FMath::Clamp(Now, 0.f, 1.f));
		Over.Arc(X, Y, R * 0.90f, -Sweep, Sweep, Quiet, R * 0.07f);
		if (RedAt < 1.f) Over.Arc(X, Y, R * 0.90f, FMath::Lerp(-Sweep, Sweep, RedAt), Sweep, Red.CopyWithNewOpacity(0.55f), R * 0.07f);
		Top.Arc(X, Y, R * 0.90f, -Sweep, Turn, Now >= RedAt ? Red : Cool, R * 0.07f);
		for (int32 I = 0; I <= Count; ++I)
		{
			const float A = FMath::DegreesToRadians(FMath::Lerp(-Sweep, Sweep, static_cast<float>(I) / Count)), Sin = FMath::Sin(A), Cos = FMath::Cos(A);
			Over.Line({FVector2f(X + Sin * R * 0.84f, Y - Cos * R * 0.84f), FVector2f(X + Sin * R * 0.76f, Y - Cos * R * 0.76f)}, Paper, 3.f);
			// No relogio pequeno, numeros de tres algarismos so um sim, um nao.
			if (bPhone && Unit >= 10 && I % 2 == 1) continue;
			Top.Text(FString::FromInt(I * Unit), X + Sin * R * 0.62f, Y - Cos * R * 0.62f, bPhone ? 24.f : 27.f, Paper, 0.5f, false);
		}
		const float N = FMath::DegreesToRadians(Turn);
		Top.Line({FVector2f(X + FMath::Sin(N) * R * 0.52f, Y - FMath::Cos(N) * R * 0.52f), FVector2f(X + FMath::Sin(N) * R * 0.94f, Y - FMath::Cos(N) * R * 0.94f)}, Red, 5.f);
	};
	Dial(Left, RpmShown / TopRpm, Parts, Step, RedFrom, Amber);
	Dial(Right, SpeedShown / (Each * 6.f), 6, Each, 2.f, Blue);

	const float Small = bPhone ? 27.f : 29.f;
	const int32 Gear = Car.Gear();
	// Luz de troca: a marcha pisca quando passa do ponto.
	const bool bShift = Car.Rpm() > Redline * 0.95f && FMath::Fmod(Blink, 0.16f) < 0.08f;
	Top.Text(Gear < 0 ? FString(TEXT("R")) : Gear == 0 ? FString(TEXT("N")) : FString::FromInt(Gear), Left, Y - 2.f, bPhone ? 82.f : 114.f, bShift ? Red : Amber);
	Top.Text(bManual ? TEXT("MAN") : TEXT("AUT"), Left, Y + Size * 0.20f, Small, Soft, 0.5f, false);
	Top.Text(FString::Printf(TEXT("%d°C"), FMath::RoundToInt32(Water)), Left, Y + Size * 0.345f, Small, Water > 108.f ? Red : Paper, 0.5f, false);
	Top.Text(FString::FromInt(FMath::RoundToInt32(Car.SpeedKmh())), Right, Y - 8.f, bPhone ? 68.f : 90.f, Paper);
	Top.Text(TEXT("KM/H"), Right, Y + Size * 0.17f, Small, Soft, 0.5f, false);
	const float Health = Car.Damage().Health;
	Top.Text(FString::Printf(TEXT("%d%%"), FMath::RoundToInt32(Health * 100.f)), Right, Y + Size * 0.345f, Small, Health > 0.6f ? Good : Health > 0.3f ? Amber : Red, 0.5f, false);
	if (Player->ThrottleLimit < 0.995f) Top.Text(FString::Printf(TEXT("ACEL. ATÉ %d%%"), FMath::RoundToInt32(Player->ThrottleLimit * 100.f)), (Left + Right) * 0.5f, bPhone ? Y + R + 20.f : Y - R - 22.f, 28.f, Amber);
}

void SRallyPanel::PaintSimple(const FPainter& P, const ARallyCar& Car, float W, float H, bool bManual) const
{
	const FPainter Over{P.Area, P.Out, P.Layer + 1}, Top{P.Area, P.Out, P.Layer + 2};
	const float X = W - 36.f - 470.f, Y = Player->bTouching ? 138.f : H - 28.f - 176.f, Redline = FMath::Max(1000.f, Car.Spec().Redline), Revs = FMath::Clamp(RpmShown / Redline, 0.f, 1.f);
	const int32 Gear = Car.Gear();
	P.Box(X, Y, 470.f, 176.f, Ink, 26.f);
	Top.Text(FString::FromInt(FMath::RoundToInt32(Car.SpeedKmh())), X + 230.f, Y + 74.f, 118.f, Paper, 1.f);
	Top.Text(TEXT("km/h"), X + 244.f, Y + 102.f, 34.f, Soft, 0.f, false);
	Top.Text(bManual ? TEXT("MAN") : TEXT("AUT"), X + 244.f, Y + 46.f, 30.f, Soft, 0.f, false);
	Top.Text(Gear < 0 ? FString(TEXT("R")) : Gear == 0 ? FString(TEXT("N")) : FString::FromInt(Gear), X + 446.f, Y + 66.f, 106.f, Amber, 1.f);
	Over.Box(X + 22.f, Y + 142.f, 426.f, 18.f, Quiet, 9.f);
	Top.Box(X + 22.f, Y + 142.f, 426.f * Revs, 18.f, Revs > 0.93f ? Red : Paper, 9.f);
}

void SRallyPanel::PaintDamage(const FPainter& P, const ARallyCar& Car, float W, float H) const
{
	const FPainter Over{P.Area, P.Out, P.Layer + 1}, Top{P.Area, P.Out, P.Layer + 2};
	const rally::Damage& Hurt = Car.Damage();
	const float Y = H - 28.f - 176.f;
	if (Hurt.Broken() || Hurt.Health < 0.85f)
	{
		// Visto de cima: lataria de cada ponta, motor e as quatro rodas, de verde a vermelho.
		const float X = W * 0.5f - 322.f;
		auto Heat = [](float Fine) { return Fine > 0.5f ? FMath::Lerp(Amber, Good, Fine * 2.f - 1.f) : FMath::Lerp(Red, Amber, FMath::Max(0.f, Fine) * 2.f); };
		P.Box(X - 65.f, Y, 130.f, 176.f, Ink, 24.f);
		Over.Box(X - 25.f, Y + 20.f, 50.f, 136.f, Quiet, 17.f, Soft, 2.6f);
		Top.Box(X - 20.f, Y + 24.f, 40.f, 12.f, Heat(1.f - Hurt.FrontHurt), 6.f);
		Top.Box(X - 20.f, Y + 140.f, 40.f, 12.f, Heat(1.f - Hurt.RearHurt), 6.f);
		Top.Box(X - 17.f, Y + 44.f, 34.f, 34.f, Heat(FMath::Min(Hurt.Health, 1.f - Hurt.Overheat)), 9.f);
		for (int32 I = 0; I < 4; ++I)
		{
			const rally::TyreState State = Hurt.Tyre(I);
			const FLinearColor Color = State == rally::TyreState::Lost ? Red : State == rally::TyreState::Burst ? Amber : Heat(1.f - Hurt.Bent(I));
			Top.Box(X + (I % 2 == 0 ? -46.5f : 29.5f), Y + (I < 2 ? 27.f : 111.f), 17.f, 38.f, Color, 7.f);
		}
	}
	const URallySession* Session = URallySession::Get(Player.Get());
	if (Session->Draft() > 0.08f)
	{
		const float X = W * 0.5f + 322.f, Full = 110.f * FMath::Clamp(Session->Draft(), 0.f, 1.f);
		P.Box(X - 65.f, Y, 130.f, 176.f, Ink, 24.f);
		Over.Box(X - 17.f, Y + 16.f, 34.f, 110.f, Quiet, 12.f);
		Top.Box(X - 17.f, Y + 126.f - Full, 34.f, Full, Blue, 12.f);
		Top.Text(TEXT("VÁCUO"), X, Y + 149.f, 28.f, Paper);
	}
}

void SRallyPanel::PaintNotices(const FPainter& P, const URallySession& Session, float W, float H) const
{
	const FPainter Under{P.Area, P.Out, P.Layer + 3}, Top{P.Area, P.Out, P.Layer + 4};
	auto Notice = [&](const FString& Words, float Y, const FLinearColor& Fill, const FLinearColor& Edge)
	{
		const float Wide = FPainter::Wide(Words, 58.f) + 84.f;
		Under.Box(W * 0.5f - Wide * 0.5f, Y - 52.f, Wide, 104.f, Fill, 30.f, Edge, 2.8f);
		Top.Text(Words, W * 0.5f, Y, 58.f, Paper);
	};
	if (Session.State() == ERallyState::Countdown || GoTime > 0.f)
	{
		const int32 Left = Session.State() == ERallyState::Countdown ? FMath::CeilToInt32(Session.Countdown()) : 0;
		Under.Disc(W * 0.5f, H * 0.5f - 130.f, 150.f, Ink, Left > 0 ? Amber : Good, 7.f);
		Top.Text(Left > 0 ? FString::FromInt(Left) : FString(TEXT("JÁ!")), W * 0.5f, H * 0.5f - 130.f, Left > 0 ? 220.f : 130.f, Paper);
	}
	else if (MessageTime > 0.f) Notice(Message, H * 0.5f - 245.f, Ink, Quiet);
	if (Session.WrongWay()) Notice(TEXT("CONTRAMÃO"), H * 0.5f - 130.f, Tone(0.62f, 0.09f, 0.05f, 0.86f), Tone(1.f, 0.72f, 0.66f, 0.9f));
}
