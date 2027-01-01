#include "UI/RallyUi.h"

#include "Fonts/FontMeasure.h"
#include "Framework/Application/SlateApplication.h"
#include "Rendering/SlateRenderer.h"
#include "Styling/CoreStyle.h"
#include "Widgets/Images/SImage.h"
#include "Widgets/Input/SButton.h"
#include "Widgets/Input/SSlider.h"
#include "Widgets/Layout/SBorder.h"
#include "Widgets/Layout/SBox.h"
#include "Widgets/SBoxPanel.h"
#include "Widgets/SOverlay.h"
#include "Widgets/Text/STextBlock.h"

namespace RallyUi
{
FLinearColor Tone(float R, float G, float B, float A)
{
	FLinearColor C = FLinearColor::FromSRGBColor(FLinearColor(R, G, B).ToFColor(false));
	C.A = A;
	return C;
}
FLinearColor Tone(const rally::Vec3& C) { return Tone(C.x, C.y, C.z); }

const FLinearColor Ink = Tone(0.035f, 0.055f, 0.085f, 0.66f);
const FLinearColor Solid = Tone(0.035f, 0.055f, 0.085f, 0.92f);
const FLinearColor Paper = Tone(0.95f, 0.97f, 1.f);
const FLinearColor Soft = Tone(0.95f, 0.97f, 1.f, 0.66f);
const FLinearColor Red = Tone(0.93f, 0.20f, 0.13f);
const FLinearColor Amber = Tone(1.f, 0.74f, 0.24f);
const FLinearColor Green = Tone(0.09f, 0.44f, 0.30f, 0.97f);
const FLinearColor Quiet = Tone(0.72f, 0.82f, 1.f, 0.17f);
const FLinearColor Faint = Tone(0.72f, 0.82f, 1.f, 0.07f);
const FLinearColor Blue = Tone(0.35f, 0.78f, 1.f);
const FLinearColor Good = Tone(0.30f, 0.78f, 0.46f);

FSlateFontInfo Font(float Pixels, bool bHeavy)
{
	static const FName Heavy(TEXT("Bold")), Light(TEXT("Regular"));
	// A Slate mede a letra em pontos a 96 por polegada, pela altura do quadrado; 0,72 da a mesma altura do original.
	return FCoreStyle::GetDefaultFontStyle(bHeavy ? Heavy : Light, Pixels * 0.72f);
}

const FSlateBrush* Plain()
{
	static const FSlateColorBrush Brush(FLinearColor::White);
	return &Brush;
}

FSlateBrush Plate(const FLinearColor& Fill, float Radius, const FLinearColor& Edge, float Width)
{
	FSlateBrush Brush;
	Brush.DrawAs = ESlateBrushDrawType::RoundedBox;
	Brush.TintColor = FSlateColor(Fill);
	Brush.OutlineSettings = FSlateBrushOutlineSettings(Radius, FSlateColor(Edge), Width);
	return Brush;
}

FText Words(const FString& Text) { return FText::FromString(Text); }

FString Clock(float Seconds)
{
	if (!(Seconds > 0.f)) return TEXT("--:--");
	const int32 Cents = FMath::FloorToInt32(Seconds * 100.f);
	return FString::Printf(TEXT("%d:%02d.%02d"), Cents / 6000, Cents / 100 % 60, Cents % 100);
}

FString Coins(int32 Value)
{
	FString Digits = FString::FromInt(FMath::Abs(Value));
	for (int32 At = Digits.Len() - 3; At > 0; At -= 3) Digits.InsertAt(At, TEXT("."));
	return Value < 0 ? TEXT("-") + Digits : Digits;
}

TSharedRef<SWidget> Label(TFunction<FString()> Text, float Pixels, const FLinearColor& Color, bool bHeavy, bool bWrap)
{
	return SNew(STextBlock).Text_Lambda([Text = MoveTemp(Text)] { return FText::FromString(Text()); }).Font(Font(Pixels, bHeavy)).ColorAndOpacity(FSlateColor(Color)).AutoWrapText(bWrap);
}

TSharedRef<SWidget> Label(const FString& Text, float Pixels, const FLinearColor& Color, bool bHeavy, bool bWrap)
{
	return SNew(STextBlock).Text(Words(Text)).Font(Font(Pixels, bHeavy)).ColorAndOpacity(FSlateColor(Color)).AutoWrapText(bWrap);
}

namespace
{
FButtonStyle MakeButton(const FLinearColor& Fill, const FLinearColor& Edge)
{
	const FLinearColor Over = FMath::Lerp(Fill, FLinearColor(1.f, 1.f, 1.f, FMath::Min(1.f, Fill.A + 0.15f)), 0.15f);
	return FButtonStyle()
		.SetNormal(Plate(Fill, 20.f, Edge, 2.f)).SetHovered(Plate(Over, 20.f, Paper, 3.f)).SetPressed(Plate(Over * 0.8f, 20.f, Amber, 3.f))
		.SetDisabled(Plate(Faint, 20.f)).SetNormalPadding(FMargin(0.f)).SetPressedPadding(FMargin(0.f, 2.f, 0.f, 0.f));
}
/** Os estilos vivem ate o fim do programa: a Slate guarda o endereco. */
const FButtonStyle* StyleOf(EKind Kind)
{
	static const FButtonStyle Plain_ = MakeButton(Quiet, FLinearColor::Transparent), Main = MakeButton(Red, FLinearColor::Transparent), Chosen = MakeButton(Green, Amber);
	return Kind == EKind::Main ? &Main : Kind == EKind::Chosen ? &Chosen : &Plain_;
}
}

TSharedRef<SWidget> Button(const FString& Text, TFunction<void()> Pressed, EKind Kind, float Pixels, float Width, float Height, bool bEnabled)
{
	const TSharedRef<SButton> Made = SNew(SButton)
		.ButtonStyle(StyleOf(Kind))
		.HAlign(HAlign_Center).VAlign(VAlign_Center)
		.ContentPadding(FMargin(26.f, 6.f))
		.IsEnabled(bEnabled)
		.OnClicked_Lambda([Pressed = MoveTemp(Pressed)]
		{
			// A tela pode ser refeita aqui dentro, e com ela este botao: a copia segura a funcao ate o fim.
			const TFunction<void()> Run = Pressed;
			Run();
			return FReply::Handled();
		})
		[
			SNew(STextBlock).Text(Words(Text)).Font(Font(Pixels)).ColorAndOpacity(FSlateColor(bEnabled ? Paper : Soft)).Justification(ETextJustify::Center)
		];
	return SNew(SBox).MinDesiredWidth(Width > 0.f ? Width : 84.f).HeightOverride(Height)[Made];
}

TSharedRef<SWidget> Stepper(const FString& Name, TFunction<FString()> Value, TFunction<void(int32)> Step, TFunction<FLinearColor()> Swatch)
{
	TSharedRef<SWidget> Middle = Label(MoveTemp(Value), 34.f);
	if (Swatch) Middle = SNew(SBox).WidthOverride(150.f).HeightOverride(44.f)[SNew(SImage).Image(Plain()).ColorAndOpacity_Lambda([Swatch = MoveTemp(Swatch)] { return FSlateColor(Swatch()); })];
	return Card(SNew(SHorizontalBox)
		+ SHorizontalBox::Slot().FillWidth(1.f).VAlign(VAlign_Center)[Label(Name, 32.f, Soft)]
		+ SHorizontalBox::Slot().AutoWidth()[Button(TEXT("<"), [Step] { Step(-1); }, EKind::Quiet, 40.f, 84.f, 72.f)]
		+ SHorizontalBox::Slot().AutoWidth()[SNew(SBox).WidthOverride(330.f).HAlign(HAlign_Center).VAlign(VAlign_Center)[Middle]]
		+ SHorizontalBox::Slot().AutoWidth()[Button(TEXT(">"), [Step] { Step(1); }, EKind::Quiet, 40.f, 84.f, 72.f)], Faint, 10.f);
}

TSharedRef<SWidget> Slider(const FString& Name, float Value, TFunction<void(float, bool)> Changed, TFunction<FString(float)> Show)
{
	static const FSliderStyle Style = []
	{
		FSlateBrush Knob = Plate(Paper, 22.f);
		Knob.ImageSize = FVector2f(44.f, 44.f);
		const FSlateBrush Bar = Plate(Quiet, 6.f);
		return FSliderStyle().SetNormalBarImage(Bar).SetHoveredBarImage(Bar).SetDisabledBarImage(Bar).SetNormalThumbImage(Knob).SetHoveredThumbImage(Knob).SetDisabledThumbImage(Knob).SetBarThickness(12.f);
	}();
	// O valor fica com as funcoes, para o texto acompanhar o dedo e gravar so ao soltar.
	const TSharedRef<float> Now = MakeShared<float>(Value);
	if (!Show) Show = [](float V) { return FString::Printf(TEXT("%d%%"), FMath::RoundToInt32(V * 100.f)); };
	return Card(SNew(SHorizontalBox)
		+ SHorizontalBox::Slot().FillWidth(1.f).VAlign(VAlign_Center)[Label(Name, 32.f, Soft)]
		+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)
		[
			SNew(SBox).WidthOverride(400.f).HeightOverride(72.f)
			[
				SNew(SSlider).Style(&Style).Value(Value).StepSize(0.05f).IndentHandle(true)
				.OnValueChanged_Lambda([Now, Changed](float V) { *Now = V; Changed(V, false); })
				.OnMouseCaptureEnd_Lambda([Now, Changed] { Changed(*Now, true); })
				.OnControllerCaptureEnd_Lambda([Now, Changed] { Changed(*Now, true); })
			]
		]
		+ SHorizontalBox::Slot().AutoWidth()[SNew(SBox).WidthOverride(130.f).HAlign(HAlign_Right).VAlign(VAlign_Center)[Label([Now, Show] { return Show(*Now); }, 32.f)]], Faint, 10.f);
}

TSharedRef<SWidget> Meter(const FString& Name, float Value)
{
	const float Full = FMath::Clamp(Value, 0.f, 1.f);
	return SNew(SHorizontalBox)
		+ SHorizontalBox::Slot().AutoWidth()[SNew(SBox).WidthOverride(210.f)[Label(Name, 26.f, Soft)]]
		+ SHorizontalBox::Slot().FillWidth(1.f).VAlign(VAlign_Center)
		[
			SNew(SBox).HeightOverride(14.f)
			[
				SNew(SOverlay)
				+ SOverlay::Slot()[SNew(SImage).Image(Plain()).ColorAndOpacity(FSlateColor(Quiet))]
				+ SOverlay::Slot()
				[
					SNew(SHorizontalBox)
					+ SHorizontalBox::Slot().FillWidth(FMath::Max(Full, 0.001f))[SNew(SImage).Image(Plain()).ColorAndOpacity(FSlateColor(Amber))]
					+ SHorizontalBox::Slot().FillWidth(FMath::Max(1.f - Full, 0.001f))
				]
			]
		];
}

TSharedRef<SWidget> Card(const TSharedRef<SWidget>& Inside, const FLinearColor& Fill, float Padding)
{
	static const FSlateBrush White = Plate(FLinearColor::White, 26.f);
	return SNew(SBorder).BorderImage(&White).BorderBackgroundColor(FSlateColor(Fill)).Padding(FMargin(Padding))[Inside];
}

void FPainter::Box(float X, float Y, float W, float H, const FLinearColor& Color, float Radius, const FLinearColor& Edge, float Width) const
{
	if (W <= 0.f || H <= 0.f) return;
	const FLinearColor Tint = Color.CopyWithNewOpacity(Color.A * Alpha);
	const FPaintGeometry Where = Area.ToPaintGeometry(FVector2f(W, H), FSlateLayoutTransform(FVector2f(X, Y)));
	if (Radius <= 0.f)
	{
		FSlateDrawElement::MakeBox(Out, Layer, Where, Plain(), ESlateDrawEffect::None, Tint);
		return;
	}
	// O elemento copia raio e contorno do pincel na hora; ele nao precisa durar.
	const FSlateBrush Brush = Plate(FLinearColor::White, FMath::Min(Radius, FMath::Min(W, H) * 0.5f), Edge.CopyWithNewOpacity(Edge.A * Alpha), Width);
	FSlateDrawElement::MakeBox(Out, Layer, Where, &Brush, ESlateDrawEffect::None, Tint);
}

void FPainter::Line(const TArray<FVector2f>& Points, const FLinearColor& Color, float Thick) const
{
	if (Points.Num() > 1) FSlateDrawElement::MakeLines(Out, Layer, Area.ToPaintGeometry(), Points, ESlateDrawEffect::None, Color.CopyWithNewOpacity(Color.A * Alpha), true, Thick);
}

void FPainter::Arc(float X, float Y, float R, float From, float To, const FLinearColor& Color, float Thick) const
{
	if (To <= From) return;
	const int32 Parts = FMath::Max(2, FMath::CeilToInt32((To - From) / 7.f));
	TArray<FVector2f> Points;
	Points.Reserve(Parts + 1);
	for (int32 I = 0; I <= Parts; ++I)
	{
		const float A = FMath::DegreesToRadians(FMath::Lerp(From, To, static_cast<float>(I) / Parts));
		Points.Emplace(X + FMath::Sin(A) * R, Y - FMath::Cos(A) * R);
	}
	Line(Points, Color, Thick);
}

float FPainter::Wide(const FString& Words, float Pixels, bool bHeavy)
{
	return static_cast<float>(FSlateApplication::Get().GetRenderer()->GetFontMeasureService()->Measure(Words, Font(Pixels, bHeavy)).X);
}

void FPainter::Text(const FString& Words, float X, float Y, float Pixels, const FLinearColor& Color, float Side, bool bHeavy) const
{
	if (Words.IsEmpty()) return;
	const FSlateFontInfo Face = Font(Pixels, bHeavy);
	const FVector2f Size(FSlateApplication::Get().GetRenderer()->GetFontMeasureService()->Measure(Words, Face));
	FSlateDrawElement::MakeText(Out, Layer, Area.ToPaintGeometry(Size, FSlateLayoutTransform(FVector2f(X - Size.X * Side, Y - Size.Y * 0.5f))), Words, Face, ESlateDrawEffect::None, Color.CopyWithNewOpacity(Color.A * Alpha));
}
}
