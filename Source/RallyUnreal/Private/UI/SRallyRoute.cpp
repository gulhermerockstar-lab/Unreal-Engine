#include "UI/SRallyRoute.h"

#include "UI/RallyUi.h"

void SRallyRoute::Construct(const FArguments& InArgs)
{
	if (!InArgs._Track.IsValid()) return;
	const rally::Path& Road = InArgs._Track->Main;
	const int32 Count = static_cast<int32>(Road.Samples.size()), Skip = FMath::Max(1, Count / 240);
	for (int32 I = 0; I < Count; I += Skip) Line.Emplace(Road.Samples[I].Position.x, -Road.Samples[I].Position.z);
	if (Road.Closed && Line.Num() > 0) { const FVector2f First = Line[0]; Line.Add(First); }
	for (const FVector2f& Point : Line) Bounds += Point;
}

int32 SRallyRoute::OnPaint(const FPaintArgs&, const FGeometry& AllottedGeometry, const FSlateRect&, FSlateWindowElementList& OutDrawElements, int32 LayerId, const FWidgetStyle&, bool) const
{
	if (Line.Num() < 2) return LayerId;
	const FVector2f Size(AllottedGeometry.GetLocalSize()), Real = Bounds.GetSize(), Middle = Bounds.GetCenter();
	const float Scale = FMath::Min((Size.X - 24.f) / FMath::Max(Real.X, 1.f), (Size.Y - 24.f) / FMath::Max(Real.Y, 1.f));
	TArray<FVector2f> Points;
	Points.Reserve(Line.Num());
	for (const FVector2f& Point : Line) Points.Add(Size * 0.5f + (Point - Middle) * Scale);
	const RallyUi::FPainter P{AllottedGeometry, OutDrawElements, LayerId}, Top{AllottedGeometry, OutDrawElements, LayerId + 1};
	P.Line(Points, RallyUi::Paper, 6.f);
	Top.Disc(Points[0].X, Points[0].Y, 10.f, RallyUi::Red);
	return LayerId + 1;
}
