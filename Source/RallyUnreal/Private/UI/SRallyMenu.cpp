#include "UI/SRallyMenu.h"

#include "Framework/Application/SlateApplication.h"
#include "HAL/PlatformMisc.h"
#include "InputCoreTypes.h"
#include "RallyAccount.h"
#include "RallyContent.h"
#include "RallyPlayerController.h"
#include "RallyProfile.h"
#include "UI/RallyUi.h"
#include "UI/SRallyRoute.h"
#include "Widgets/Images/SImage.h"
#include "Widgets/Layout/SBox.h"
#include "Widgets/Layout/SSafeZone.h"
#include "Widgets/Layout/SScrollBox.h"
#include "Widgets/Layout/SSpacer.h"
#include "Widgets/SBoxPanel.h"
#include "Widgets/SOverlay.h"

using namespace RallyUi;

namespace
{
const TCHAR* const LevelNames[] = {TEXT("FÁCIL"), TEXT("MÉDIA"), TEXT("DIFÍCIL")};

const TCHAR* const TouchHints[] = {
	TEXT("Arraste um dedo fora dos botões para olhar em volta. Dois toques voltam a câmera."),
	TEXT("A altura do dedo no acelerador define a força: saia das curvas com ele pela metade."),
	TEXT("Mude o lugar e o tamanho dos botões em OPÇÕES, CONTROLES."),
	TEXT("Prefere setas ou inclinar o celular? Troque em OPÇÕES, CONTROLES, DIREÇÃO NA TELA."),
	TEXT("Preso ou capotado? O botão PISTA põe o carro de volta na estrada.")};
const TCHAR* const KeyHints[] = {
	TEXT("W acelera, S freia, A e D viram. Espaço puxa o freio de mão."),
	TEXT("C troca a câmera. Segure V para ver a frente do carro."),
	TEXT("L liga o traçado ideal: verde é acelerar, vermelho é frear."),
	TEXT("T troca o câmbio. No manual, E sobe a marcha e Q desce."),
	TEXT("Preso ou capotado? R põe o carro de volta na estrada.")};

FString LapsText(int32 Laps) { return FString::Printf(TEXT("%d %s"), Laps, Laps == 1 ? TEXT("VOLTA") : TEXT("VOLTAS")); }

/** Primeiro elemento que aceita foco, para o controle e as setas terem por onde comecar. */
TSharedPtr<SWidget> FirstFocus(const TSharedRef<SWidget>& From)
{
	FChildren* Children = From->GetChildren();
	for (int32 I = 0; Children && I < Children->Num(); ++I)
	{
		const TSharedRef<SWidget> Child = Children->GetChildAt(I);
		if (!Child->GetVisibility().IsVisible() || !Child->IsEnabled()) continue;
		if (Child->SupportsKeyboardFocus()) return Child;
		if (TSharedPtr<SWidget> Found = FirstFocus(Child)) return Found;
	}
	return nullptr;
}
}

void SRallyMenu::Construct(const FArguments& InArgs)
{
	Player = InArgs._Player;
	Account = URallyAccount::Get(Player.Get());
	ShownMap = Profile().Data.Map();
	Controls = Profile().Data.Controls();
	ChildSlot[SAssignNew(Holder, SBox)];
	SetVisibility(EVisibility::SelfHitTestInvisible);
	ProfileHandle = Profile().OnChanged.AddSP(this, &SRallyMenu::HandleProfile);
	if (Account.IsValid()) AccountHandle = Account->OnChanged.AddSP(this, &SRallyMenu::HandleAccount);
}

SRallyMenu::~SRallyMenu()
{
	if (URallyProfile* Data = URallyProfile::Get(Player.Get())) Data->OnChanged.Remove(ProfileHandle);
	if (Account.IsValid()) Account->OnChanged.Remove(AccountHandle);
}

URallyProfile& SRallyMenu::Profile() const { return *URallyProfile::Get(Player.Get()); }
URallySession& SRallyMenu::Session() const { return *URallySession::Get(Player.Get()); }

void SRallyMenu::ShowFor(ERallyState State)
{
	SetVisibility(EVisibility::SelfHitTestInvisible);
	const URallyContent* Content = URallyContent::Get(Player.Get());
	if (!Content || !Content->LoadError.IsEmpty() || Content->Cars().empty() || Content->Maps().empty()) { Show(EPage::Error); return; }
	switch (State)
	{
	case ERallyState::Loading: ++Hint; Show(EPage::Loading); break;
	case ERallyState::Menu: Show(Target); break;
	case ERallyState::Paused: Show(EPage::Pause); break;
	case ERallyState::Finished: Show(EPage::Finish); break;
	default: Show(EPage::None); break;
	}
}

void SRallyMenu::Show(EPage Next)
{
	// Fora da garagem, o carro a vista volta a ser o escolhido.
	const bool bGarage = Next == EPage::Garage || Next == EPage::Look || Next == EPage::Parts;
	if (!bGarage && Next != EPage::Loading && Profile().PreviewCar != INDEX_NONE)
	{
		const bool bOther = Profile().PreviewCar != Profile().Data.Car();
		Profile().PreviewCar = INDEX_NONE;
		if (bOther && Session().State() == ERallyState::Menu) CarChanged();
	}
	if (bGarage && Profile().PreviewCar == INDEX_NONE) Profile().PreviewCar = Profile().Data.Car();
	if (Next == EPage::Account) { bErasing = bChanging = false; Password.Reset(); Fresh.Reset(); }
	Page = Next;
	Refresh();
}

void SRallyMenu::Refresh()
{
	TSharedRef<SWidget> Content = SNullWidget::NullWidget;
	switch (Page)
	{
	case EPage::Loading: Content = BuildLoading(); break;
	case EPage::Error: Content = BuildError(); break;
	case EPage::Home: Content = BuildHome(); break;
	case EPage::Garage: Content = BuildGarage(); break;
	case EPage::Look: Content = BuildLook(); break;
	case EPage::Parts: Content = BuildParts(); break;
	case EPage::Maps: Content = BuildMaps(); break;
	case EPage::Options: Content = BuildOptions(); break;
	case EPage::Account: Content = BuildAccount(); break;
	case EPage::Pause: Content = BuildPause(); break;
	case EPage::Finish: Content = BuildFinish(); break;
	default: break;
	}
	Holder->SetContent(Content);
	if (Page != EPage::None) Focus();
}

void SRallyMenu::Focus()
{
	// No quadro seguinte: a tela nova ainda nao foi posicionada.
	RegisterActiveTimer(0.f, FWidgetActiveTimerDelegate::CreateLambda([Weak = TWeakPtr<SRallyMenu>(SharedThis(this))](double, float)
	{
		const TSharedPtr<SRallyMenu> This = Weak.Pin();
		if (This.IsValid() && This->Player.IsValid() && This->Page != EPage::None && This->GetVisibility().IsVisible())
		{
			// No toque, so o menu recebe o foco (para o botao voltar), sem destacar um botao nem abrir o teclado.
			const TSharedPtr<SWidget> First = This->Player->bTouching ? nullptr : FirstFocus(This->Holder.ToSharedRef());
			FSlateApplication::Get().SetAllUserFocus(First.IsValid() ? First : TSharedPtr<SWidget>(This));
		}
		return EActiveTimerReturnType::Stop;
	}));
}

void SRallyMenu::HandleProfile()
{
	if (!Player.IsValid()) return;
	// A conta pode trocar tudo por baixo da tela aberta, inclusive a posicao dos botoes.
	const std::string Now = Profile().Data.Controls();
	if (Now != Controls)
	{
		Controls = Now;
		const ERallyState State = Session().State();
		if (State != ERallyState::Racing && State != ERallyState::Countdown) Player->ReloadControls();
	}
	ShownMap = FMath::Clamp(ShownMap, 0, FMath::Max(0, static_cast<int32>(Profile().Data.Maps().size()) - 1));
}

void SRallyMenu::HandleAccount()
{
	if (!Account.IsValid() || Page != EPage::Account) return;
	// Refazer a tela apaga o que esta sendo digitado: so quando muda a etapa.
	const uint8 Now = static_cast<uint8>(Account->State()) * 2 + (Account->IsBusy() ? 1 : 0);
	if (Now == AccountState) return;
	if (Account->State() == ERallyAccount::SignedIn && !Account->IsBusy() && AccountState / 2 != static_cast<uint8>(ERallyAccount::SignedIn))
	{
		// Entrou: carro, mapa e controles agora sao os da conta.
		Password.Reset();
		Fresh.Reset();
		ShownMap = Profile().Data.Map();
		Player->ReloadControls();
		Target = EPage::Account;
		Session().ShowMenu();
	}
	AccountState = Now;
	if (Page == EPage::Account) Refresh();
}

void SRallyMenu::Back()
{
	switch (Page)
	{
	case EPage::Look: case EPage::Parts: Show(EPage::Garage); break;
	case EPage::Options: Show(Before); break;
	case EPage::Pause: Session().SetPaused(false); break;
	case EPage::Finish: Leave(EPage::Home); break;
	case EPage::Garage: case EPage::Maps: case EPage::Account: Show(EPage::Home); break;
	default: break;
	}
}

FReply SRallyMenu::OnKeyDown(const FGeometry& MyGeometry, const FKeyEvent& InKeyEvent)
{
	const FKey Key = InKeyEvent.GetKey();
	if (Page != EPage::None && !InKeyEvent.IsRepeat() && (Key == EKeys::Escape || Key == EKeys::Android_Back || Key == EKeys::Gamepad_FaceButton_Right || (Page == EPage::Pause && (Key == EKeys::P || Key == EKeys::Gamepad_Special_Right))))
	{
		Back();
		return FReply::Handled();
	}
	return SCompoundWidget::OnKeyDown(MyGeometry, InKeyEvent);
}

void SRallyMenu::Leave(EPage Next)
{
	Target = Next;
	Session().ShowMenu();
}

void SRallyMenu::Race(bool bFree)
{
	if (Profile().Data.OwnsMap(ShownMap) && ShownMap != Profile().Data.Map()) Profile().Data.PickMap(ShownMap);
	Target = EPage::Home;
	Profile().PreviewCar = INDEX_NONE;
	Session().StartRace(bFree);
}

void SRallyMenu::PreviewCar(int32 Car)
{
	const int32 Count = static_cast<int32>(Profile().Data.Cars().size());
	Profile().PreviewCar = (Car % Count + Count) % Count;
	CarChanged();
	Refresh();
}

void SRallyMenu::CarChanged() { Session().RefreshCar(); }

TSharedRef<SWidget> SRallyMenu::Frame(const FString& Title, const TSharedRef<SWidget>& Inside, bool bWide)
{
	const TSharedRef<SHorizontalBox> Body = SNew(SHorizontalBox);
	if (bWide) Body->AddSlot().FillWidth(1.f)[Inside];
	else
	{
		Body->AddSlot().AutoWidth()[SNew(SBox).WidthOverride(900.f)[Inside]];
		Body->AddSlot().FillWidth(1.f)[SNew(SSpacer)];
	}
	return SNew(SOverlay)
		+ SOverlay::Slot()[SNew(SImage).Image(Plain()).ColorAndOpacity(FSlateColor(bWide ? Solid : FLinearColor::Transparent)).Visibility(bWide ? EVisibility::Visible : EVisibility::Collapsed)]
		+ SOverlay::Slot()
		[
			SNew(SSafeZone).Padding(FMargin(48.f, 30.f))
			[
				SNew(SVerticalBox)
				+ SVerticalBox::Slot().AutoHeight().Padding(0.f, 0.f, 0.f, 22.f)
				[
					SNew(SHorizontalBox)
					+ SHorizontalBox::Slot().AutoWidth()[Button(TEXT("VOLTAR"), [this] { Back(); }, EKind::Quiet, 34.f, 200.f)]
					+ SHorizontalBox::Slot().FillWidth(1.f).VAlign(VAlign_Center).Padding(30.f, 0.f)[Label(Title, 62.f)]
					+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)
					[
						Card(Label([this] { return Profile().Data.Infinite ? FString(TEXT("MOEDAS: LIVRE")) : Coins(Profile().Data.Coins()) + TEXT(" MOEDAS"); }, 38.f, Amber), Ink, 18.f)
					]
				]
				+ SVerticalBox::Slot().FillHeight(1.f)[Body]
			]
		];
}

TSharedRef<SWidget> SRallyMenu::BuildLoading()
{
	const bool bTouch = Player->bTouching;
	const FString Line = bTouch ? TouchHints[Hint % UE_ARRAY_COUNT(TouchHints)] : KeyHints[Hint % UE_ARRAY_COUNT(KeyHints)];
	const rally::ProfileData& Data = Profile().Data;
	return SNew(SOverlay)
		+ SOverlay::Slot()[SNew(SImage).Image(Plain()).ColorAndOpacity(FSlateColor(Tone(0.03f, 0.05f, 0.085f)))]
		+ SOverlay::Slot().VAlign(VAlign_Center).Padding(134.f, 0.f)
		[
			SNew(SVerticalBox)
			+ SVerticalBox::Slot().AutoHeight()[Label(TEXT("CARREGANDO O MAPA"), 36.f, Amber)]
			+ SVerticalBox::Slot().AutoHeight().Padding(0.f, 6.f, 0.f, 20.f)[Label(RallyText::ToUE(Data.Maps()[Data.Map()].Name), 116.f)]
			+ SVerticalBox::Slot().AutoHeight().HAlign(HAlign_Left)
			[
				SNew(SBox).WidthOverride(760.f).HeightOverride(22.f)
				[
					SNew(SOverlay)
					+ SOverlay::Slot()[SNew(SImage).Image(Plain()).ColorAndOpacity(FSlateColor(Quiet))]
					+ SOverlay::Slot().HAlign(HAlign_Left)
					[
						SNew(SBox).WidthOverride_Lambda([this] { return FOptionalSize(760.f * FMath::Clamp(Session().LoadingProgress(), 0.f, 1.f)); })
						[SNew(SImage).Image(Plain()).ColorAndOpacity(FSlateColor(Red))]
					]
				]
			]
			+ SVerticalBox::Slot().AutoHeight().Padding(0.f, 60.f, 0.f, 0.f).HAlign(HAlign_Left)[Card(Label(Line, 34.f, Paper, false), Faint, 22.f)]
		];
}

TSharedRef<SWidget> SRallyMenu::BuildError()
{
	const URallyContent* Content = URallyContent::Get(Player.Get());
	const FString Why = Content && !Content->LoadError.IsEmpty() ? Content->LoadError : FString(TEXT("Content/Data/cars.json ou maps.json vazio."));
	return SNew(SOverlay)
		+ SOverlay::Slot()[SNew(SImage).Image(Plain()).ColorAndOpacity(FSlateColor(Tone(0.03f, 0.05f, 0.085f)))]
		+ SOverlay::Slot().VAlign(VAlign_Center).Padding(134.f, 0.f)
		[
			SNew(SVerticalBox)
			+ SVerticalBox::Slot().AutoHeight()[Label(TEXT("FALTAM DADOS DO JOGO"), 60.f, Red)]
			+ SVerticalBox::Slot().AutoHeight().Padding(0.f, 20.f)[Label(Why, 32.f, Paper, false, true)]
		];
}

TSharedRef<SWidget> SRallyMenu::BuildHome()
{
	rally::ProfileData& Data = Profile().Data;
	ShownMap = Data.Map();
	const rally::MapInfo& Map = Data.Maps()[Data.Map()];
	const TSharedRef<SVerticalBox> List = SNew(SVerticalBox);
	auto Add = [&List](const TSharedRef<SWidget>& Item, float Under = 14.f) { List->AddSlot().AutoHeight().Padding(0.f, 0.f, 0.f, Under)[Item]; };
	Add(Label(TEXT("RALLY"), 130.f), 0.f);
	Add(Label(RallyText::ToUE(Data.CarName(Data.Car())) + TEXT("  •  ") + RallyText::ToUE(Map.Name), 32.f, Soft, false), 26.f);
	if (!Map.Explore) Add(Button(TEXT("CORRER"), [this] { Race(false); }, EKind::Main, 52.f, 560.f, 112.f));
	Add(Button(TEXT("PASSEIO LIVRE"), [this] { Race(true); }, Map.Explore ? EKind::Main : EKind::Quiet, 38.f, 560.f));
	Add(Button(TEXT("GARAGEM"), [this] { Show(EPage::Garage); }, EKind::Quiet, 38.f, 560.f));
	Add(Button(TEXT("MAPAS E CORRIDA"), [this] { Show(EPage::Maps); }, EKind::Quiet, 38.f, 560.f));
	Add(Button(TEXT("OPÇÕES"), [this] { Before = EPage::Home; Show(EPage::Options); }, EKind::Quiet, 38.f, 560.f));
	if (Account.IsValid() && Account->State() != ERallyAccount::Disabled)
		Add(Button(Account->State() == ERallyAccount::SignedIn ? TEXT("CONTA: ") + Account->Gamertag() : FString(TEXT("ENTRAR NA CONTA")), [this] { Show(EPage::Account); }, EKind::Quiet, 38.f, 560.f));
#if !PLATFORM_ANDROID && !PLATFORM_IOS
	Add(Button(TEXT("SAIR DO JOGO"), [] { FPlatformMisc::RequestExit(false); }, EKind::Quiet, 32.f, 560.f, 70.f));
#endif
	return SNew(SSafeZone).Padding(FMargin(70.f, 24.f))
		[
			SNew(SHorizontalBox)
			+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)[Card(List, Ink, 40.f)]
			+ SHorizontalBox::Slot().FillWidth(1.f).HAlign(HAlign_Right).VAlign(VAlign_Top)
			[
				Card(SNew(SVerticalBox)
					+ SVerticalBox::Slot().AutoHeight()[Label([this] { return Profile().Data.Infinite ? FString(TEXT("MOEDAS: LIVRE")) : Coins(Profile().Data.Coins()) + TEXT(" MOEDAS"); }, 42.f, Amber)]
					+ SVerticalBox::Slot().AutoHeight()[Label(TEXT("Melhor volta: ") + Clock(Data.BestLap(Data.Map())), 28.f, Soft, false)]
					+ SVerticalBox::Slot().AutoHeight()[Label(LapsText(Data.LapsOn(Map)) + TEXT(": ") + Clock(Data.BestRace(Data.Map(), Data.LapsOn(Map))), 28.f, Soft, false)], Ink, 24.f)
			]
		];
}

TSharedRef<SWidget> SRallyMenu::BuildGarage()
{
	rally::ProfileData& Data = Profile().Data;
	const int32 Car = Profile().ShownCar();
	const bool bMine = Data.OwnsCar(Car);
	const rally::CarSpec Spec = Profile().SpecOf(Car);
	const TSharedRef<SVerticalBox> List = SNew(SVerticalBox);
	auto Add = [&List](const TSharedRef<SWidget>& Item, float Under = 12.f) { List->AddSlot().AutoHeight().Padding(0.f, 0.f, 0.f, Under)[Item]; };
	Add(SNew(SHorizontalBox)
		+ SHorizontalBox::Slot().AutoWidth()[Button(TEXT("<"), [this, Car] { PreviewCar(Car - 1); }, EKind::Quiet, 50.f, 110.f, 100.f)]
		+ SHorizontalBox::Slot().FillWidth(1.f).HAlign(HAlign_Center).VAlign(VAlign_Center)[Label(FString::Printf(TEXT("%d DE %d"), Car + 1, static_cast<int32>(Data.Cars().size())), 34.f, Soft)]
		+ SHorizontalBox::Slot().AutoWidth()[Button(TEXT(">"), [this, Car] { PreviewCar(Car + 1); }, EKind::Quiet, 50.f, 110.f, 100.f)]);
	Add(Label(RallyText::ToUE(Data.CarShop(Car)), 28.f, Amber), 0.f);
	Add(Label(RallyText::ToUE(Data.CarName(Car)), 64.f), 0.f);
	Add(Label(RallyText::ToUE(Spec.Kind), 30.f, Soft), 8.f);
	Add(Label(RallyText::ToUE(Spec.Summary), 27.f, Paper, false, true), 18.f);
	Add(Meter(TEXT("VELOCIDADE"), Spec.SpeedScore()));
	Add(Meter(TEXT("FORÇA"), Spec.PowerScore()));
	Add(Meter(TEXT("ADERÊNCIA"), Spec.GripScore()));
	Add(Meter(TEXT("FORA DA PISTA"), Spec.OffRoadScore()));
	Add(Label(FString::Printf(TEXT("%d cv   %d km/h   %d kg"), Spec.Horsepower(), FMath::RoundToInt32(Spec.TopSpeedKmh()), FMath::RoundToInt32(Spec.Mass)), 30.f, Soft), 22.f);
	if (!bMine)
	{
		const bool bCan = Data.CanPay(Spec.Price);
		Add(Button(TEXT("COMPRAR POR ") + Coins(Spec.Price), [this, Car]
		{
			if (!Profile().Data.BuyCar(Car)) return;
			Profile().Data.PickCar(Car);
			CarChanged();
			Refresh();
		}, EKind::Main, 42.f, 0.f, 100.f, bCan));
		if (!bCan) Add(Label(FString::Printf(TEXT("Faltam %s moedas. Corra para ganhar mais."), *Coins(Spec.Price - Data.Coins())), 28.f, Soft, false));
	}
	else
	{
		const bool bUsing = Data.Car() == Car;
		Add(Button(bUsing ? TEXT("CARRO ESCOLHIDO") : TEXT("USAR ESTE CARRO"), [this, Car] { Profile().Data.PickCar(Car); Refresh(); }, bUsing ? EKind::Chosen : EKind::Main, 42.f, 0.f, 100.f));
		Add(SNew(SHorizontalBox)
			+ SHorizontalBox::Slot().FillWidth(1.f).Padding(0.f, 0.f, 6.f, 0.f)[Button(TEXT("VISUAL"), [this] { Show(EPage::Look); })]
			+ SHorizontalBox::Slot().FillWidth(1.f).Padding(6.f, 0.f, 0.f, 0.f)[Button(TEXT("OFICINA"), [this] { Show(EPage::Parts); })]);
	}
	return Frame(TEXT("GARAGEM"), Card(SNew(SScrollBox) + SScrollBox::Slot()[List]), false);
}

TSharedRef<SWidget> SRallyMenu::BuildLook()
{
	const int32 Car = Profile().ShownCar();
	const TSharedRef<SScrollBox> List = SNew(SScrollBox);
	for (int32 Part = 0; Part < rally::CarLook::EditableParts; ++Part)
	{
		const bool bColor = Part == rally::CarLook::PaintPart || Part == rally::CarLook::RimPart || Part == rally::CarLook::DecalColorPart;
		TFunction<FLinearColor()> Swatch;
		if (bColor) Swatch = [this, Car, Part]
		{
			const rally::CarLook& Look = Profile().Data.Look(Car);
			return Tone(Part == rally::CarLook::PaintPart ? Look.PaintColor() : Part == rally::CarLook::RimPart ? Look.RimColor() : Look.DecalTint());
		};
		List->AddSlot().Padding(0.f, 0.f, 0.f, 10.f)[Stepper(UTF8_TO_TCHAR(rally::CarLook::PartName(Part)),
			[this, Car, Part] { return RallyText::ToUE(Profile().Data.Look(Car).ValueName(Part)); },
			[this, Car, Part](int32 Way) { Profile().Data.Look(Car).Step(Part, Way); Profile().Data.SaveLook(Car); CarChanged(); }, MoveTemp(Swatch))];
	}
	List->AddSlot().Padding(0.f, 10.f)[Button(TEXT("VOLTAR AO ORIGINAL"), [this, Car] { Profile().Data.ResetLook(Car); CarChanged(); })];
	return Frame(TEXT("VISUAL"), Card(List), false);
}

TSharedRef<SWidget> SRallyMenu::BuildParts()
{
	rally::ProfileData& Data = Profile().Data;
	const int32 Car = Profile().ShownCar();
	const rally::CarSpec& Stock = Data.Cars()[Car];
	const rally::CarParts& Parts = Data.Parts(Car);
	const rally::CarSpec Now = Profile().SpecOf(Car);
	const TSharedRef<SScrollBox> List = SNew(SScrollBox);
	List->AddSlot().Padding(0.f, 0.f, 0.f, 14.f)[Label(FString::Printf(TEXT("%d cv   %d km/h   %d kg"), Now.Horsepower(), FMath::RoundToInt32(Now.TopSpeedKmh()), FMath::RoundToInt32(Now.Mass)), 34.f, Amber)];
	for (int32 Part = 0; Part < rally::CarParts::Count; ++Part)
	{
		// Um botao por nivel: os comprados montam e desmontam; o seguinte se compra.
		const TSharedRef<SHorizontalBox> Row = SNew(SHorizontalBox);
		const int32 Next = Parts.Next(Part);
		for (int32 Level = 0; Level <= rally::CarParts::Top(Part); ++Level)
		{
			if (Level > Parts.Owned[Part] && Level != Next) continue;
			const bool bBuy = Level == Next;
			const int32 Price = bBuy ? rally::CarParts::Price(Stock, Part, Level) : 0;
			const FString Name = RallyText::ToUE(rally::CarParts::LevelName(Stock, Part, Level));
			Row->AddSlot().AutoWidth().Padding(0.f, 0.f, 10.f, 0.f)[Button(bBuy ? Name + TEXT("  ") + Coins(Price) : Name, [this, Car, Part, Level, bBuy]
			{
				if (bBuy) Profile().Data.BuyPart(Car, Part, Level); else Profile().Data.FitPart(Car, Part, Level);
				CarChanged();
				Refresh();
			}, bBuy ? EKind::Main : Parts.Fitted[Part] == Level ? EKind::Chosen : EKind::Quiet, 26.f, 0.f, 70.f, !bBuy || Data.CanPay(Price))];
		}
		const int32 Seen = Next > 0 ? Next : Parts.Fitted[Part];
		List->AddSlot().Padding(0.f, 0.f, 0.f, 12.f)[Card(SNew(SVerticalBox)
			+ SVerticalBox::Slot().AutoHeight()[Label(UTF8_TO_TCHAR(rally::CarParts::Name(Part)), 34.f)]
			+ SVerticalBox::Slot().AutoHeight().Padding(0.f, 2.f, 0.f, 8.f)[Label(RallyText::ToUE(rally::CarParts::LevelName(Stock, Part, Seen)) + TEXT(": ") + RallyText::ToUE(rally::CarParts::Effect(Stock, Part, Seen)), 26.f, Soft, false, true)]
			+ SVerticalBox::Slot().AutoHeight()[SNew(SScrollBox).Orientation(Orient_Horizontal).ScrollBarVisibility(EVisibility::Collapsed) + SScrollBox::Slot()[Row]], Faint, 16.f)];
	}
	return Frame(TEXT("OFICINA"), Card(List), false);
}

TSharedRef<SWidget> SRallyMenu::BuildMaps()
{
	rally::ProfileData& Data = Profile().Data;
	const rally::MapInfo& Map = Data.Maps()[ShownMap];
	const bool bMine = Data.OwnsMap(ShownMap);
	const TSharedRef<SScrollBox> Names = SNew(SScrollBox);
	for (int32 I = 0; I < static_cast<int32>(Data.Maps().size()); ++I)
	{
		const rally::MapInfo& M = Data.Maps()[I];
		const FString Name = RallyText::ToUE(M.Name);
		Names->AddSlot().Padding(0.f, 0.f, 0.f, 12.f)[Button(Data.OwnsMap(I) ? Name : Name + TEXT("   ") + Coins(M.Price), [this, I]
		{
			ShownMap = I;
			if (Profile().Data.OwnsMap(I)) Profile().Data.PickMap(I);
			Refresh();
		}, I == ShownMap ? EKind::Chosen : EKind::Quiet, 32.f, 520.f, 82.f)];
	}

	const TSharedRef<SVerticalBox> List = SNew(SVerticalBox);
	auto Add = [&List](const TSharedRef<SWidget>& Item, float Under = 10.f) { List->AddSlot().AutoHeight().Padding(0.f, 0.f, 0.f, Under)[Item]; };
	Add(SNew(SHorizontalBox)
		+ SHorizontalBox::Slot().FillWidth(1.f)
		[
			SNew(SVerticalBox)
			+ SVerticalBox::Slot().AutoHeight()[Label(RallyText::ToUE(Map.Name), 58.f)]
			+ SVerticalBox::Slot().AutoHeight().Padding(0.f, 4.f, 0.f, 12.f)[Label(RallyText::ToUE(Map.Summary), 28.f, Paper, false, true)]
			+ SVerticalBox::Slot().AutoHeight()[Label([this, Map] { const rally::ProfileData& D = Profile().Data; return Map.Explore ? FString(TEXT("Mundo aberto, só passeio")) : FString::Printf(TEXT("%.1f km por volta   Melhor volta %s   %s %s"), Map.Length / 1000.f, *Clock(D.BestLap(ShownMap)), *LapsText(D.LapsOn(Map)), *Clock(D.BestRace(ShownMap, D.LapsOn(Map)))); }, 27.f, Amber, false, true)]
		]
		+ SHorizontalBox::Slot().AutoWidth()[SNew(SBox).WidthOverride(340.f).HeightOverride(250.f)[SNew(SRallyRoute).Track(URallyContent::Get(Player.Get())->LoadTrack(RallyText::ToUE(Map.Key)))]]);
	if (!Map.Explore)
	{
		Add(Stepper(TEXT("VOLTAS"), [this, Map] { const rally::ProfileData& D = Profile().Data; return LapsText(D.LapsOn(Map)); }, [this](int32 Way) { Profile().Data.StepLaps(Way); }));
		Add(Stepper(TEXT("ADVERSÁRIOS"), [this] { const int32 N = Profile().Data.Rivals(); return N == 0 ? FString(TEXT("NENHUM")) : FString::FromInt(N); }, [this](int32 Way) { Profile().Data.StepRivals(Way); }));
		Add(Stepper(TEXT("DIFICULDADE"), [this] { return FString(LevelNames[static_cast<int32>(Profile().Data.Level())]); }, [this](int32 Way) { Profile().Data.SetLevel(static_cast<rally::Difficulty>((static_cast<int32>(Profile().Data.Level()) + Way + 3) % 3)); }));
		Add(Label([this, Map] { const rally::ProfileData& D = Profile().Data; return TEXT("Prêmio do primeiro lugar: ") + Coins(rally::ProfileData::Reward(1, Map, D.Level(), false, D.LapsOn(Map), D.Rivals())) + TEXT(" moedas"); }, 28.f, Soft, false), 16.f);
	}
	if (!Map.Exported) Add(Label(TEXT("Este mapa não foi gerado nesta versão do jogo."), 30.f, Red, true, true));
	else if (!bMine)
	{
		Add(Button(TEXT("COMPRAR POR ") + Coins(Map.Price), [this] { if (Profile().Data.BuyMap(ShownMap)) { Profile().Data.PickMap(ShownMap); Refresh(); } }, EKind::Main, 42.f, 0.f, 100.f, Data.CanPay(Map.Price)));
		if (!Data.CanPay(Map.Price)) Add(Label(FString::Printf(TEXT("Faltam %s moedas."), *Coins(Map.Price - Data.Coins())), 28.f, Soft, false));
	}
	else
	{
		const TSharedRef<SHorizontalBox> Go = SNew(SHorizontalBox);
		if (!Map.Explore) Go->AddSlot().FillWidth(1.f).Padding(0.f, 0.f, 12.f, 0.f)[Button(TEXT("CORRER"), [this] { Race(false); }, EKind::Main, 46.f, 0.f, 100.f)];
		Go->AddSlot().FillWidth(1.f)[Button(TEXT("PASSEIO LIVRE"), [this] { Race(true); }, Map.Explore ? EKind::Main : EKind::Quiet, 36.f, 0.f, 100.f)];
		Add(Go);
	}
	return Frame(TEXT("MAPAS"), SNew(SHorizontalBox)
		+ SHorizontalBox::Slot().AutoWidth().Padding(0.f, 0.f, 24.f, 0.f)[Names]
		+ SHorizontalBox::Slot().FillWidth(1.f)[Card(SNew(SScrollBox) + SScrollBox::Slot()[List], Faint)], true);
}

TSharedRef<SWidget> SRallyMenu::BuildPause()
{
	const TSharedRef<SVerticalBox> List = SNew(SVerticalBox);
	auto Add = [&List](const FString& Name, TFunction<void()> Run, EKind Kind = EKind::Quiet) { List->AddSlot().AutoHeight().Padding(0.f, 0.f, 0.f, 14.f)[Button(Name, MoveTemp(Run), Kind, 38.f, 620.f, 88.f)]; };
	List->AddSlot().AutoHeight().HAlign(HAlign_Center).Padding(0.f, 0.f, 0.f, 24.f)[Label(TEXT("PAUSA"), 76.f)];
	Add(TEXT("CONTINUAR"), [this] { Session().SetPaused(false); }, EKind::Main);
	Add(TEXT("VOLTAR À PISTA"), [this] { Session().SetPaused(false); Session().Respawn(); });
	if (!Session().IsFreeRoam()) Add(TEXT("RECOMEÇAR"), [this] { Session().Restart(); });
	Add(TEXT("OPÇÕES"), [this] { Before = EPage::Pause; Show(EPage::Options); });
	Add(TEXT("MAPAS"), [this] { Leave(EPage::Maps); });
	Add(TEXT("MENU"), [this] { Leave(EPage::Home); });
	return SNew(SOverlay)
		+ SOverlay::Slot()[SNew(SImage).Image(Plain()).ColorAndOpacity(FSlateColor(Ink))]
		+ SOverlay::Slot().HAlign(HAlign_Center).VAlign(VAlign_Center)[Card(List, Solid, 44.f)];
}

TSharedRef<SWidget> SRallyMenu::BuildFinish()
{
	URallySession& Run = Session();
	const rally::RaceProgress* Mine = Run.Progress(0);
	const TSharedRef<SVerticalBox> List = SNew(SVerticalBox), Order = SNew(SVerticalBox);
	auto Add = [&List](const TSharedRef<SWidget>& Item, float Under = 10.f) { List->AddSlot().AutoHeight().Padding(0.f, 0.f, 0.f, Under)[Item]; };
	Add(Label(Run.Position() == 1 ? FString(TEXT("VITÓRIA!")) : FString::Printf(TEXT("%dº LUGAR"), Run.Position()), 92.f, Run.Position() == 1 ? Amber : Paper), 4.f);
	if (Mine)
	{
		Add(Label(TEXT("Tempo  ") + Clock(Mine->FinishTime), 40.f));
		Add(Label(TEXT("Melhor volta  ") + Clock(Mine->BestLap), 34.f, Soft));
	}
	if (Run.NewRecord()) Add(Label(TEXT("NOVO RECORDE!"), 42.f, Good));
	const rally::DriftScore& Drift = Run.Drift();
	if (Drift.Coins > 0) Add(Label(FString::Printf(TEXT("Drift: %s pontos, +%d moedas"), *Coins(Drift.Total), Drift.Coins), 32.f, Soft));
	Add(Label(FString::Printf(TEXT("+%s MOEDAS"), *Coins(Run.Earned())), 56.f, Amber), 30.f);
	Add(Button(TEXT("CORRER DE NOVO"), [this] { Session().Restart(); }, EKind::Main, 42.f, 620.f, 100.f));
	Add(Button(TEXT("GARAGEM"), [this] { Leave(EPage::Garage); }, EKind::Quiet, 36.f, 620.f));
	Add(Button(TEXT("MAPAS"), [this] { Leave(EPage::Maps); }, EKind::Quiet, 36.f, 620.f));
	Add(Button(TEXT("MENU"), [this] { Leave(EPage::Home); }, EKind::Quiet, 36.f, 620.f));

	Order->AddSlot().AutoHeight().Padding(0.f, 0.f, 0.f, 16.f)[Label(TEXT("CLASSIFICAÇÃO"), 44.f)];
	int32 Place = 0;
	for (const int32 I : Run.Standing())
	{
		const rally::RaceProgress* Theirs = Run.Progress(I);
		const FLinearColor Color = I == 0 ? Amber : Paper;
		Order->AddSlot().AutoHeight().Padding(0.f, 0.f, 0.f, 8.f)
		[
			SNew(SHorizontalBox)
			+ SHorizontalBox::Slot().AutoWidth()[SNew(SBox).WidthOverride(70.f)[Label(FString::FromInt(++Place), 32.f, Color)]]
			+ SHorizontalBox::Slot().FillWidth(1.f)[Label(Run.NameOf(I), 32.f, Color, I == 0)]
			+ SHorizontalBox::Slot().AutoWidth()[Label(Theirs && Theirs->Finished ? Clock(Theirs->FinishTime) : FString(TEXT("correndo")), 32.f, Color, false)]
		];
	}
	return SNew(SOverlay)
		+ SOverlay::Slot()[SNew(SImage).Image(Plain()).ColorAndOpacity(FSlateColor(Ink))]
		+ SOverlay::Slot().HAlign(HAlign_Center).VAlign(VAlign_Center)
		[
			SNew(SHorizontalBox)
			+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center).Padding(0.f, 0.f, 30.f, 0.f)[Card(List, Solid, 40.f)]
			+ SHorizontalBox::Slot().AutoWidth().VAlign(VAlign_Center)[SNew(SBox).WidthOverride(700.f).Visibility(Run.Racers() > 1 ? EVisibility::Visible : EVisibility::Collapsed)[Card(Order, Solid, 40.f)]]
		];
}
