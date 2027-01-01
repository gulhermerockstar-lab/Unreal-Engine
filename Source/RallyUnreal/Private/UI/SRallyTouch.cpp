#include "UI/SRallyTouch.h"

#include "HAL/PlatformTime.h"
#include "Input/Events.h"
#include "RallyCar.h"
#include "RallyHud.h"
#include "RallyPlayerController.h"
#include "RallyProfile.h"
#include "RallySession.h"
#include "UI/RallyUi.h"

using namespace RallyUi;
using rally::TouchLayout;

namespace
{
enum ETool { Smaller, Larger, Clearer, Darker, Default, Done, Tools };
const TCHAR* const ToolNames[] = {TEXT("MENOR"), TEXT("MAIOR"), TEXT("MAIS CLARO"), TEXT("MAIS FORTE"), TEXT("PADRÃO"), TEXT("PRONTO")};
}

void SRallyTouch::Construct(const FArguments& InArgs)
{
	Player = InArgs._Player;
	ForceVolatile(true);
}

void SRallyTouch::SetEditing(bool bOn)
{
	bEditing = bOn;
	Picked = EditFinger = -1;
	if (bOn && Player.IsValid()) Player->ReloadControls();
}

TouchLayout::Box SRallyTouch::Tool(int32 I, float Width)
{
	constexpr float Wide = 236.f, Gap = 12.f;
	return {Width * 0.5f - (Wide * Tools + Gap * (Tools - 1)) * 0.5f + I * (Wide + Gap), 250.f, Wide, 88.f};
}

int32 SRallyTouch::OnPaint(const FPaintArgs&, const FGeometry& AllottedGeometry, const FSlateRect&, FSlateWindowElementList& OutDrawElements, int32 LayerId, const FWidgetStyle&, bool) const
{
	const ARallyPlayerController* Control = Player.Get();
	const URallyProfile* Profile = URallyProfile::Get(Control);
	const URallySession* Session = URallySession::Get(Control);
	if (!Control || !Profile || !Session) return LayerId;
	const float W = static_cast<float>(AllottedGeometry.GetLocalSize().X), H = static_cast<float>(AllottedGeometry.GetLocalSize().Y);
	const TouchLayout& Layout = Control->Layout;
	FPainter P{AllottedGeometry, OutDrawElements, LayerId}, Top{AllottedGeometry, OutDrawElements, LayerId + 1}, Over{AllottedGeometry, OutDrawElements, LayerId + 2};
	if (bEditing) P.Box(0.f, 0.f, W, H, Tone(0.03f, 0.05f, 0.08f, 0.86f));
	P.Alpha = Top.Alpha = Over.Alpha = Layout.Alpha;

	const int32 Steering = Control->Steering();
	for (int32 I = 0; I < TouchLayout::Count && (bEditing || Control->bTouching); ++I)
	{
		if (!TouchLayout::Shown(I, Steering, bEditing || Profile->Data.Manual())) continue;
		const TouchLayout::Box B = Layout.Place(I, W);
		const float X = B.CenterX(), Y = B.CenterY(), Scale = Layout.Items[I].Size;
		const bool bHeld = Control->Pad.Pressed(I);
		const FLinearColor Fill = bHeld ? Tone(0.20f, 0.42f, 0.72f, 0.78f) : Ink, Edge = bEditing && I == Picked ? Amber : Quiet;
		const float Line = bEditing && I == Picked ? 6.f : 2.4f;
		switch (I)
		{
		case TouchLayout::Wheel:
		{
			const float R = B.W * 0.5f, Turn = Control->Pad.WheelAngle;
			P.Disc(X, Y, R, Tone(0.03f, 0.05f, 0.085f, 0.30f), Edge, Line);
			Top.Arc(X, Y, R * 0.84f, 0.f, 360.f, Soft, R * 0.13f);
			for (const float Spoke : {-90.f, 90.f, 180.f})
			{
				const float A = FMath::DegreesToRadians(Spoke + Turn);
				Top.Line({FVector2f(X + FMath::Sin(A) * R * 0.18f, Y - FMath::Cos(A) * R * 0.18f), FVector2f(X + FMath::Sin(A) * R * 0.80f, Y - FMath::Cos(A) * R * 0.80f)}, Soft, R * 0.10f);
			}
			Over.Arc(X, Y, R * 0.84f, Turn - 7.f, Turn + 7.f, Red, R * 0.13f);
			Over.Disc(X, Y, R * 0.20f, Solid, Soft, 3.f);
			break;
		}
		case TouchLayout::Left:
		case TouchLayout::Right:
		{
			const float Way = I == TouchLayout::Left ? -1.f : 1.f, S = 40.f * Scale;
			P.Box(B.X, B.Y, B.W, B.H, Fill, 34.f, Edge, Line);
			Top.Line({FVector2f(X - Way * S * 0.5f, Y - S), FVector2f(X + Way * S * 0.5f, Y), FVector2f(X - Way * S * 0.5f, Y + S)}, Paper, 14.f * Scale);
			break;
		}
		case TouchLayout::Gas:
		{
			P.Box(B.X, B.Y, B.W, B.H, Ink, 40.f, Edge, Line);
			const float Full = (B.H - 16.f) * Control->Pad.Gas;
			Top.Box(B.X + 8.f, B.Y + B.H - 8.f - Full, B.W - 16.f, Full, Tone(0.16f, 0.62f, 0.36f, 0.80f), 32.f);
			Over.Text(TEXT("ACELERA"), X, B.Y + B.H - 40.f * Scale, 29.f * Scale, Paper);
			if (Control->Pad.Gas > 0.01f) Over.Text(FString::Printf(TEXT("%d%%"), FMath::RoundToInt32(Control->Pad.Gas * 100.f)), X, B.Y + 44.f * Scale, 34.f * Scale, Paper);
			break;
		}
		default:
		{
			static const TCHAR* const Names[] = {TEXT(""), TEXT(""), TEXT(""), TEXT("NIVELAR"), TEXT(""), TEXT("FREIO"), TEXT("FREIO DE\nMÃO"), TEXT("+"), TEXT("–"), TEXT("PAUSA"), TEXT("CÂMERA"), TEXT("PISTA")};
			const bool bPedal = I == TouchLayout::Brake || I == TouchLayout::Hand, bGear = I == TouchLayout::GearUp || I == TouchLayout::GearDown;
			P.Box(B.X, B.Y, B.W, B.H, bPedal && bHeld ? Tone(0.80f, 0.20f, 0.14f, 0.82f) : Fill, 28.f, Edge, Line);
			TArray<FString> Rows;
			FString(Names[I]).ParseIntoArray(Rows, TEXT("\n"));
			const float Letter = (bGear ? 70.f : bPedal ? 36.f : 30.f) * Scale;
			for (int32 R = 0; R < Rows.Num(); ++R) Over.Text(Rows[R], X, Y + (R - (Rows.Num() - 1) * 0.5f) * Letter * 1.15f, Letter, Paper);
			break;
		}
		}
	}

	P.Alpha = Top.Alpha = Over.Alpha = 1.f;
	const ARallyCar* Car = Session->Player();
	if (!bEditing && Session->NeedsHelp() && Car)
	{
		const FString Words = Car->Damage().Broken() ? Session->IsFreeRoam() ? TEXT("RESTAURAR") : TEXT("RESTAURAR NO CHECKPOINT") : TEXT("VOLTAR À PISTA");
		P.Box(W * 0.5f - 270.f, H - 346.f, 540.f, 120.f, Red, 30.f);
		Top.Text(Words, W * 0.5f, H - 286.f, Words.Len() > 16 ? 36.f : 48.f, Paper);
	}
	if (bEditing)
	{
		for (int32 I = 0; I < Tools; ++I)
		{
			const TouchLayout::Box B = Tool(I, W);
			P.Box(B.X, B.Y, B.W, B.H, I == Done ? Red : Quiet, 20.f);
			Top.Text(ToolNames[I], B.CenterX(), B.CenterY(), 30.f, (I == Smaller || I == Larger) && Picked < 0 ? Soft : Paper);
		}
		Top.Text(Picked < 0 ? FString(TEXT("Arraste um controle para mudar de lugar")) : FString::Printf(TEXT("%s: %d%%"), UTF8_TO_TCHAR(Layout.Items[Picked].Name), FMath::RoundToInt32(Layout.Items[Picked].Size * 100.f)), W * 0.5f, 390.f, 36.f, Amber);
		Top.Text(FString::Printf(TEXT("Transparência: %d%%"), FMath::RoundToInt32(Layout.Alpha * 100.f)), W * 0.5f, 440.f, 30.f, Soft, 0.5f, false);
	}
	return LayerId + 3;
}

bool SRallyTouch::EditBegin(const FVector2f& At, float Width)
{
	TouchLayout& Layout = Player->Layout;
	for (int32 I = 0; I < Tools; ++I)
	{
		if (!Tool(I, Width).Has(At.X, At.Y)) continue;
		if ((I == Smaller || I == Larger) && Picked >= 0) Layout.Resize(Picked, I == Larger ? 0.1f : -0.1f);
		if (I == Clearer || I == Darker) Layout.Alpha = FMath::Clamp(Layout.Alpha + (I == Darker ? 0.1f : -0.1f), TouchLayout::MinAlpha, 1.f);
		if (I == Default) Layout.Restore();
		if (I == Done) CloseEditor();
		return false;
	}
	Picked = -1;
	for (int32 I = TouchLayout::Count - 1; I >= 0; --I)
		if (TouchLayout::Shown(I, Player->Steering(), true) && Layout.Place(I, Width).Has(At.X, At.Y)) { Picked = I; break; }
	return Picked >= 0;
}

void SRallyTouch::CloseEditor()
{
	if (URallyProfile* Profile = URallyProfile::Get(Player.Get())) Profile->Data.SaveControls(Player->Layout.Save(Player->Options));
	if (ARallyHud* Hud = Cast<ARallyHud>(Player->GetHUD())) Hud->EditControls(false);
}

FReply SRallyTouch::Begin(const FGeometry& Area, const FPointerEvent& Event, int32 Finger)
{
	if (!Player.IsValid() || Finger < 0 || Finger >= rally::TouchPad::Fingers) return FReply::Unhandled();
	const FVector2f At(Area.AbsoluteToLocal(Event.GetScreenSpacePosition()));
	const float W = static_cast<float>(Area.GetLocalSize().X), H = static_cast<float>(Area.GetLocalSize().Y);
	if (bEditing)
	{
		if (EditFinger < 0 && EditBegin(At, W)) { EditFinger = Finger; EditAt = At; }
		return FReply::Handled().CaptureMouse(SharedThis(this));
	}
	const URallySession* Session = URallySession::Get(Player.Get());
	if (Session && Session->NeedsHelp() && FMath::Abs(At.X - W * 0.5f) < 270.f && FMath::Abs(At.Y - (H - 286.f)) < 60.f)
	{
		Player->TouchButton(TouchLayout::Track);
		return FReply::Handled();
	}
	// Com os botoes escondidos (teclado ou controle), o primeiro toque os traz de volta; o rato so gira a camera.
	const bool bShown = Player->bTouching;
	if (Finger != MouseFinger) Player->bTouching = true;
	const URallyProfile* Profile = URallyProfile::Get(Player.Get());
	const int32 Hit = Player->Pad.Down(Finger, At.X, At.Y, Player->Layout, W, Player->Steering(), Profile && Profile->Data.Manual());
	if (bShown) Player->TouchButton(Hit);
	return FReply::Handled().CaptureMouse(SharedThis(this));
}

FReply SRallyTouch::Drag(const FGeometry& Area, const FPointerEvent& Event, int32 Finger)
{
	if (!Player.IsValid()) return FReply::Unhandled();
	const FVector2f At(Area.AbsoluteToLocal(Event.GetScreenSpacePosition()));
	if (!bEditing) { Player->Pad.Move(Finger, At.X, At.Y); return FReply::Handled(); }
	if (Finger == EditFinger && Picked >= 0)
	{
		Player->Layout.Drag(Picked, At.X - EditAt.X, At.Y - EditAt.Y, static_cast<float>(Area.GetLocalSize().X));
		EditAt = At;
	}
	return FReply::Handled();
}

FReply SRallyTouch::End(const FPointerEvent&, int32 Finger)
{
	if (Player.IsValid()) Player->Pad.Up(Finger, static_cast<float>(FPlatformTime::Seconds() - GStartTime));
	if (Finger == EditFinger) EditFinger = -1;
	return FReply::Handled().ReleaseMouseCapture();
}

FReply SRallyTouch::OnTouchStarted(const FGeometry& MyGeometry, const FPointerEvent& InTouchEvent) { return Begin(MyGeometry, InTouchEvent, InTouchEvent.GetPointerIndex()); }
FReply SRallyTouch::OnTouchMoved(const FGeometry& MyGeometry, const FPointerEvent& InTouchEvent) { return Drag(MyGeometry, InTouchEvent, InTouchEvent.GetPointerIndex()); }
FReply SRallyTouch::OnTouchEnded(const FGeometry&, const FPointerEvent& InTouchEvent) { return End(InTouchEvent, InTouchEvent.GetPointerIndex()); }
FReply SRallyTouch::OnMouseButtonDown(const FGeometry& MyGeometry, const FPointerEvent& MouseEvent) { return Begin(MyGeometry, MouseEvent, MouseFinger); }
FReply SRallyTouch::OnMouseMove(const FGeometry& MyGeometry, const FPointerEvent& MouseEvent) { return HasMouseCapture() ? Drag(MyGeometry, MouseEvent, MouseFinger) : FReply::Unhandled(); }
FReply SRallyTouch::OnMouseButtonUp(const FGeometry&, const FPointerEvent& MouseEvent) { return End(MouseEvent, MouseFinger); }

void SRallyTouch::OnMouseCaptureLost(const FCaptureLostEvent& CaptureLostEvent)
{
	// Ligacao ou gesto do sistema levou o dedo: solta o controle, senao o carro seguiria acelerando.
	const int32 Finger = CaptureLostEvent.PointerIndex >= 0 && CaptureLostEvent.PointerIndex < MouseFinger ? CaptureLostEvent.PointerIndex : MouseFinger;
	if (Player.IsValid()) Player->Pad.Up(Finger, -99.f);
	if (Finger == EditFinger) EditFinger = -1;
}
