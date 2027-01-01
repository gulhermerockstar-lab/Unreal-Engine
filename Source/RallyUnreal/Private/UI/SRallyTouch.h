#pragma once

#include "CoreMinimal.h"
#include "Rally/TouchLayout.h"
#include "Widgets/DeclarativeSyntaxSupport.h"
#include "Widgets/SLeafWidget.h"

class ARallyPlayerController;

/** Recebe os dedos, desenha os botoes e, no modo de edicao, deixa arrastar e mudar o tamanho de cada um. */
class SRallyTouch : public SLeafWidget
{
public:
	SLATE_BEGIN_ARGS(SRallyTouch) {}
		SLATE_ARGUMENT(TWeakObjectPtr<ARallyPlayerController>, Player)
	SLATE_END_ARGS()

	void Construct(const FArguments& InArgs);
	void SetEditing(bool bOn);

	virtual int32 OnPaint(const FPaintArgs& Args, const FGeometry& AllottedGeometry, const FSlateRect& MyCullingRect, FSlateWindowElementList& OutDrawElements, int32 LayerId, const FWidgetStyle& InWidgetStyle, bool bParentEnabled) const override;
	virtual FVector2D ComputeDesiredSize(float) const override { return FVector2D(1920.0, 1080.0); }

	virtual FReply OnTouchStarted(const FGeometry& MyGeometry, const FPointerEvent& InTouchEvent) override;
	virtual FReply OnTouchMoved(const FGeometry& MyGeometry, const FPointerEvent& InTouchEvent) override;
	virtual FReply OnTouchEnded(const FGeometry& MyGeometry, const FPointerEvent& InTouchEvent) override;
	virtual FReply OnMouseButtonDown(const FGeometry& MyGeometry, const FPointerEvent& MouseEvent) override;
	virtual FReply OnMouseMove(const FGeometry& MyGeometry, const FPointerEvent& MouseEvent) override;
	virtual FReply OnMouseButtonUp(const FGeometry& MyGeometry, const FPointerEvent& MouseEvent) override;
	virtual void OnMouseCaptureLost(const FCaptureLostEvent& CaptureLostEvent) override;

private:
	/** O rato, no computador, vale como um dedo a parte. */
	static constexpr int32 MouseFinger = rally::TouchPad::Fingers - 1;
	FReply Begin(const FGeometry& Area, const FPointerEvent& Event, int32 Finger);
	FReply Drag(const FGeometry& Area, const FPointerEvent& Event, int32 Finger);
	FReply End(const FPointerEvent& Event, int32 Finger);
	bool EditBegin(const FVector2f& At, float Width);
	void CloseEditor();
	/** Faixa de botoes do editor: retangulo do botao I. */
	static rally::TouchLayout::Box Tool(int32 I, float Width);

	TWeakObjectPtr<ARallyPlayerController> Player;
	bool bEditing = false;
	int32 Picked = -1, EditFinger = -1;
	FVector2f EditAt = FVector2f::ZeroVector;
};
