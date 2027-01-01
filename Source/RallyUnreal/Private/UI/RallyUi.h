#pragma once

#include "CoreMinimal.h"
#include "Brushes/SlateColorBrush.h"
#include "Fonts/SlateFontInfo.h"
#include "Input/Reply.h"
#include "Layout/Geometry.h"
#include "Rally/Types.h"
#include "Rendering/DrawElements.h"
#include "Styling/SlateTypes.h"
#include "Widgets/SWidget.h"

/** Cores, fontes e pecas comuns das telas. Medidas da tela de referencia (1080 de altura). */
namespace RallyUi
{
	/** Cor escrita em sRGB, como no jogo original; a Unreal trabalha em linear. */
	FLinearColor Tone(float R, float G, float B, float A = 1.f);
	FLinearColor Tone(const rally::Vec3& C);

	extern const FLinearColor Ink, Solid, Paper, Soft, Red, Amber, Green, Quiet, Faint, Blue, Good;

	/** Altura da letra em pixels da tela de referencia. */
	FSlateFontInfo Font(float Pixels, bool bHeavy = true);
	const FSlateBrush* Plain();
	FSlateBrush Plate(const FLinearColor& Fill, float Radius, const FLinearColor& Edge = FLinearColor::Transparent, float Width = 0.f);

	FText Words(const FString& Text);
	/** 1:23.45; "--:--" sem tempo. */
	FString Clock(float Seconds);
	/** 12.345 */
	FString Coins(int32 Value);

	enum class EKind : uint8 { Quiet, Main, Chosen };
	TSharedRef<SWidget> Label(const FString& Text, float Pixels, const FLinearColor& Color = Paper, bool bHeavy = true, bool bWrap = false);
	TSharedRef<SWidget> Label(TFunction<FString()> Text, float Pixels, const FLinearColor& Color = Paper, bool bHeavy = true, bool bWrap = false);
	TSharedRef<SWidget> Button(const FString& Text, TFunction<void()> Pressed, EKind Kind = EKind::Quiet, float Pixels = 38.f, float Width = 0.f, float Height = 84.f, bool bEnabled = true);
	/** Nome, seta, valor, seta. */
	TSharedRef<SWidget> Stepper(const FString& Name, TFunction<FString()> Value, TFunction<void(int32)> Step, TFunction<FLinearColor()> Swatch = nullptr);
	TSharedRef<SWidget> Slider(const FString& Name, float Value, TFunction<void(float, bool)> Changed, TFunction<FString(float)> Show = nullptr);
	/** Barra de 0 a 1 com nome. */
	TSharedRef<SWidget> Meter(const FString& Name, float Value);
	TSharedRef<SWidget> Card(const TSharedRef<SWidget>& Inside, const FLinearColor& Fill = Ink, float Padding = 26.f);

	/** Desenho direto dos paineis, em medidas da tela de referencia. */
	struct FPainter
	{
		const FGeometry& Area;
		FSlateWindowElementList& Out;
		int32 Layer;
		float Alpha = 1.f;

		void Box(float X, float Y, float W, float H, const FLinearColor& Color, float Radius = 0.f, const FLinearColor& Edge = FLinearColor::Transparent, float Width = 0.f) const;
		void Disc(float X, float Y, float R, const FLinearColor& Color, const FLinearColor& Edge = FLinearColor::Transparent, float Width = 0.f) const { Box(X - R, Y - R, R * 2.f, R * 2.f, Color, R, Edge, Width); }
		void Line(const TArray<FVector2f>& Points, const FLinearColor& Color, float Thick) const;
		/** Angulos em graus, 0 para cima, sentido horario. */
		void Arc(float X, float Y, float R, float From, float To, const FLinearColor& Color, float Thick) const;
		/** Side: 0 comeca em X, 0.5 centrado, 1 termina em X. Y e o meio da letra. */
		void Text(const FString& Words, float X, float Y, float Pixels, const FLinearColor& Color, float Side = 0.5f, bool bHeavy = true) const;
		static float Wide(const FString& Words, float Pixels, bool bHeavy = true);
	};
}
