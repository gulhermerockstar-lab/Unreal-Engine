#pragma once

#include "CoreMinimal.h"
#include "Rally/Track.h"
#include "Widgets/DeclarativeSyntaxSupport.h"
#include "Widgets/SLeafWidget.h"

class ARallyCar;
class ARallyPlayerController;
class URallySession;
namespace RallyUi { struct FPainter; }

/** Painel da corrida: tudo num so elemento, desenhado direto, para custar pouco no celular. */
class SRallyPanel : public SLeafWidget
{
public:
	SLATE_BEGIN_ARGS(SRallyPanel) {}
		SLATE_ARGUMENT(TWeakObjectPtr<ARallyPlayerController>, Player)
	SLATE_END_ARGS()

	void Construct(const FArguments& InArgs);
	void Notify(const FString& Text);
	/** Nova largada: relogios no zero. */
	void Restart();

	virtual void Tick(const FGeometry& AllottedGeometry, const double InCurrentTime, const float InDeltaTime) override;
	virtual int32 OnPaint(const FPaintArgs& Args, const FGeometry& AllottedGeometry, const FSlateRect& MyCullingRect, FSlateWindowElementList& OutDrawElements, int32 LayerId, const FWidgetStyle& InWidgetStyle, bool bParentEnabled) const override;
	virtual FVector2D ComputeDesiredSize(float) const override { return FVector2D(1920.0, 1080.0); }

private:
	void PaintRace(const RallyUi::FPainter& P, const URallySession& Session, float W) const;
	void PaintMap(const RallyUi::FPainter& P, const URallySession& Session, const ARallyCar& Car) const;
	void PaintDials(const RallyUi::FPainter& P, const ARallyCar& Car, float W, float H, bool bManual) const;
	void PaintSimple(const RallyUi::FPainter& P, const ARallyCar& Car, float W, float H, bool bManual) const;
	void PaintDamage(const RallyUi::FPainter& P, const ARallyCar& Car, float W, float H) const;
	void PaintNotices(const RallyUi::FPainter& P, const URallySession& Session, float W, float H) const;
	void LoadRoute(const FString& MapKey);

	TWeakObjectPtr<ARallyPlayerController> Player;
	FString Message, RouteKey;
	float MessageTime = 0.f, Water = 78.f, RpmShown = 0.f, SpeedShown = 0.f, Blink = 0.f, GoTime = 0.f;
	/** Estradas do mapa em metros (x, z), ja espacadas para o minimapa; a primeira e a pista. */
	TArray<TArray<FVector2f>> Roads;
	FVector2f RouteMiddle = FVector2f::ZeroVector;
	float RouteSize = 1.f;
};
