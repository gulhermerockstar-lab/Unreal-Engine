#pragma once

#include "CoreMinimal.h"
#include "Rally/Track.h"
#include "Widgets/DeclarativeSyntaxSupport.h"
#include "Widgets/SLeafWidget.h"

/** Desenho do percurso de um mapa. */
class SRallyRoute : public SLeafWidget
{
public:
	SLATE_BEGIN_ARGS(SRallyRoute) {}
		SLATE_ARGUMENT(TSharedPtr<const rally::Track>, Track)
	SLATE_END_ARGS()

	void Construct(const FArguments& InArgs);
	virtual int32 OnPaint(const FPaintArgs& Args, const FGeometry& AllottedGeometry, const FSlateRect& MyCullingRect, FSlateWindowElementList& OutDrawElements, int32 LayerId, const FWidgetStyle& InWidgetStyle, bool bParentEnabled) const override;
	virtual FVector2D ComputeDesiredSize(float) const override { return FVector2D(360.0, 300.0); }

private:
	TArray<FVector2f> Line;
	FBox2f Bounds = FBox2f(ForceInit);
};
