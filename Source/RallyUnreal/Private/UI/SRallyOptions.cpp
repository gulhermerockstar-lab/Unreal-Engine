// Opcoes e conta: continuacao de SRallyMenu.
#include "RallyAccount.h"
#include "RallyCar.h"
#include "RallyGraphics.h"
#include "RallyHud.h"
#include "RallyPlayerController.h"
#include "RallyProfile.h"
#include "RallyWorld.h"
#include "UI/RallyUi.h"
#include "UI/SRallyMenu.h"
#include "Widgets/Input/SEditableTextBox.h"
#include "Widgets/Layout/SBox.h"
#include "Widgets/Layout/SScrollBox.h"
#include "Widgets/SBoxPanel.h"

using namespace RallyUi;

namespace
{
const TCHAR* const LineNames[] = {TEXT("DESLIGADO"), TEXT("SÓ NAS FREADAS"), TEXT("COMPLETO")};
const TCHAR* const ClockNames[] = {TEXT("AUTOMÁTICO"), TEXT("MANHÃ"), TEXT("DIA"), TEXT("ENTARDECER"), TEXT("NOITE"), TEXT("CICLO")};
const TCHAR* const WeatherNames[] = {TEXT("AUTOMÁTICO"), TEXT("LIMPO"), TEXT("NUBLADO"), TEXT("CHUVA"), TEXT("TEMPESTADE"), TEXT("NEBLINA"), TEXT("NEVE")};
const TCHAR* const TierNames[] = {TEXT("AUTOMÁTICA"), TEXT("BAIXA"), TEXT("MÉDIA"), TEXT("ALTA"), TEXT("ULTRA")};
const TCHAR* const SteerNames[] = {TEXT("VOLANTE"), TEXT("SETAS"), TEXT("INCLINAR")};

int32 Turn(int32 Value, int32 Way, int32 Count) { return ((Value + Way) % Count + Count) % Count; }
FString OnOff(bool bOn) { return bOn ? TEXT("LIGADO") : TEXT("DESLIGADO"); }
void Row(const TSharedRef<SVerticalBox>& List, const TSharedRef<SWidget>& Item) { List->AddSlot().AutoHeight().Padding(0.f, 0.f, 0.f, 10.f)[Item]; }
}

TSharedRef<SWidget> SRallyMenu::BuildOptions()
{
	static const TCHAR* const Tabs[] = {TEXT("JOGO"), TEXT("ÁUDIO"), TEXT("GRÁFICOS"), TEXT("CONTROLES")};
	const TSharedRef<SVerticalBox> Names = SNew(SVerticalBox), List = SNew(SVerticalBox);
	for (int32 I = 0; I < 4; ++I) Row(Names, Button(Tabs[I], [this, I] { Tab = I; Refresh(); }, I == Tab ? EKind::Chosen : EKind::Quiet, 34.f, 340.f, 92.f));
	if (Tab == 0) FillGame(List); else if (Tab == 1) FillSound(List); else if (Tab == 2) FillGraphics(List); else FillControls(List);
	return Frame(TEXT("OPÇÕES"), SNew(SHorizontalBox)
		+ SHorizontalBox::Slot().AutoWidth().Padding(0.f, 0.f, 24.f, 0.f)[Names]
		+ SHorizontalBox::Slot().FillWidth(1.f)[SNew(SScrollBox) + SScrollBox::Slot()[List]], true);
}

void SRallyMenu::FillGame(const TSharedRef<SVerticalBox>& List)
{
	Row(List, Stepper(TEXT("CÂMBIO"), [this] { return FString(Profile().Data.Manual() ? TEXT("MANUAL") : TEXT("AUTOMÁTICO")); }, [this](int32)
	{
		Profile().Data.SetManual(!Profile().Data.Manual());
		if (ARallyCar* Car = Session().Player()) Car->bManual = Profile().Data.Manual();
	}));
	Row(List, Stepper(TEXT("TRAÇADO IDEAL"), [this] { return FString(LineNames[Profile().Data.Line()]); }, [this](int32 Way) { Profile().Data.SetLine(Profile().Data.Line() + Way); }));
	Row(List, Stepper(TEXT("BATIDA ENTRE CARROS"), [this] { return OnOff(Profile().Data.Contact()); }, [this](int32) { Profile().Data.SetContact(!Profile().Data.Contact()); }));
	Row(List, Stepper(TEXT("HORA"), [this] { return FString(ClockNames[Profile().Data.Clock()]); }, [this](int32 Way)
	{
		Profile().Data.SetClock(Turn(Profile().Data.Clock(), Way, 6));
		if (ARallyWorld* World = Session().Scenery()) World->SetClock(Profile().Data.Clock());
	}));
	Row(List, Stepper(TEXT("CLIMA"), [this] { return FString(WeatherNames[Profile().Data.Weather()]); }, [this](int32 Way)
	{
		Profile().Data.SetWeather(Turn(Profile().Data.Weather(), Way, 7));
		if (ARallyWorld* World = Session().Scenery()) World->SetWeather(Profile().Data.Weather());
	}));
	auto Save = [this] { Profile().Data.SaveOptions(Player->Options); };
	Row(List, Stepper(TEXT("PAINEL"), [this] { return FString(Player->Options.Panel == 0 ? TEXT("RELÓGIOS") : TEXT("SIMPLES")); }, [this, Save](int32) { Player->Options.Panel ^= 1; Save(); }));
	Row(List, Stepper(TEXT("MINIMAPA"), [this] { return FString(Player->Options.MapKind == 0 ? TEXT("GIRANDO") : TEXT("INTEIRO")); }, [this, Save](int32) { Player->Options.MapKind ^= 1; Save(); }));
	Row(List, Button(TEXT("SORTEAR NOMES DOS CARROS"), [this] { Profile().Data.DrawNames(); }));
}

void SRallyMenu::FillSound(const TSharedRef<SVerticalBox>& List)
{
	const rally::ProfileData& Data = Profile().Data;
	Row(List, Slider(TEXT("VOLUME GERAL"), Data.Volume(), [this](float V, bool bSave) { Profile().Data.SetVolume(V, bSave); }));
	Row(List, Slider(TEXT("MOTOR"), Data.EngineVolume(), [this](float V, bool bSave) { Profile().Data.SetEngineVolume(V, bSave); }));
	Row(List, Slider(TEXT("MÚSICA"), Data.MusicVolume(), [this](float V, bool bSave) { Profile().Data.SetMusicVolume(V, bSave); }));
	Row(List, Slider(TEXT("AMBIENTE"), Data.AmbientVolume(), [this](float V, bool bSave) { Profile().Data.SetAmbientVolume(V, bSave); }));
}

void SRallyMenu::FillGraphics(const TSharedRef<SVerticalBox>& List)
{
	Row(List, Stepper(TEXT("QUALIDADE"), [this]
	{
		const int32 Tier = Profile().Data.Quality();
		const URallyGraphics* Graphics = URallyGraphics::Get(Player.Get());
		return Tier < 0 && Graphics ? FString::Printf(TEXT("AUTO (%s)"), TierNames[static_cast<int32>(Graphics->Tier()) + 1]) : FString(TierNames[Tier + 1]);
	}, [this](int32 Way)
	{
		Profile().Data.SetQuality(Turn(Profile().Data.Quality() + 1, Way, 5) - 1);
		if (URallyGraphics* Graphics = URallyGraphics::Get(Player.Get())) Graphics->SetTier(Profile().Data.Quality());
	}));
	Row(List, Stepper(TEXT("QUADROS POR SEGUNDO"), [this] { const int32 Rate = Profile().Data.FrameRate(); return Rate == 0 ? FString(TEXT("AUTOMÁTICO")) : FString::FromInt(Rate); }, [this](int32 Way)
	{
		static constexpr int32 Rates[] = {0, 30, 60};
		const int32 Rate = Profile().Data.FrameRate(), Now = Rate == 30 ? 1 : Rate == 60 ? 2 : 0;
		Profile().Data.SetFrameRate(Rates[Turn(Now, Way, 3)]);
		if (URallyGraphics* Graphics = URallyGraphics::Get(Player.Get())) Graphics->SetFrameRate(Profile().Data.FrameRate());
	}));
	Row(List, Stepper(TEXT("MEDIDOR DE FPS"), [this] { return OnOff(Profile().Data.Meter()); }, [this](int32) { Profile().Data.SetMeter(!Profile().Data.Meter()); }));
	Row(List, Label(URallyGraphics::DescribeRenderer(), 27.f, Soft, false, true));
}

void SRallyMenu::FillControls(const TSharedRef<SVerticalBox>& List)
{
	auto Save = [this] { Profile().Data.SaveOptions(Player->Options); };
	Row(List, Stepper(TEXT("DIREÇÃO NA TELA"), [this] { return FString(SteerNames[Player->Options.Steering]); }, [this, Save](int32 Way) { Player->Options.Steering = Turn(Player->Options.Steering, Way, 3); Save(); }));
	Row(List, Label([this] { return FString(Player->Options.Steering == 2 ? TEXT("Gire o celular como um volante. NIVELAR, na tela, acerta o meio. Sem o sensor, aparece o volante.") : TEXT("")); }, 27.f, Soft, false, true));
	Row(List, Slider(TEXT("SENSIBILIDADE"), Player->Options.Sensitivity - 0.5f, [this, Save](float V, bool bSave) { Player->Options.Sensitivity = 0.5f + V; if (bSave) Save(); },
		[](float V) { return FString::Printf(TEXT("%d%%"), FMath::RoundToInt32((0.5f + V) * 100.f)); }));
	Row(List, Slider(TEXT("FOLGA DO ANALÓGICO"), Player->Options.DeadZone / 0.3f, [this, Save](float V, bool bSave) { Player->Options.DeadZone = V * 0.3f; if (bSave) Save(); },
		[](float V) { return FString::Printf(TEXT("%d%%"), FMath::RoundToInt32(V * 30.f)); }));
	Row(List, Stepper(TEXT("VIBRAÇÃO"), [this] { return OnOff(Player->Options.Rumble); }, [this, Save](int32) { Player->Options.Rumble = !Player->Options.Rumble; Save(); }));
	Row(List, Button(TEXT("EDITAR CONTROLES DA TELA"), [this] { if (ARallyHud* Hud = Cast<ARallyHud>(Player->GetHUD())) Hud->EditControls(true); }, EKind::Main));
}

TSharedRef<SWidget> SRallyMenu::Field(const FString& Hint_, FString& Into, bool bPassword)
{
	FString* const Out = &Into;
	return SNew(SBox).WidthOverride(700.f).HeightOverride(84.f)
	[
		SNew(SEditableTextBox)
		.Text(Words(Into)).HintText(Words(Hint_)).IsPassword(bPassword).Font(Font(36.f, false)).Padding(FMargin(22.f, 18.f))
		.VirtualKeyboardType(bPassword ? EKeyboardType::Keyboard_Password : EKeyboardType::Keyboard_Default)
		.OnTextChanged_Lambda([Out](const FText& Text) { *Out = Text.ToString(); })
	];
}

TSharedRef<SWidget> SRallyMenu::BuildAccount()
{
	const TSharedRef<SVerticalBox> List = SNew(SVerticalBox);
	URallyAccount* Who = Account.Get();
	if (!Who) return Frame(TEXT("CONTA"), List, true);
	AccountState = static_cast<uint8>(Who->State()) * 2 + (Who->IsBusy() ? 1 : 0);
	const bool bFree = !Who->IsBusy();
	auto Press = [&List, bFree](const FString& Name, TFunction<void()> Run, EKind Kind = EKind::Quiet) { Row(List, SNew(SBox).WidthOverride(700.f)[Button(Name, MoveTemp(Run), Kind, 36.f, 700.f, 88.f, bFree)]); };

	switch (Who->State())
	{
	case ERallyAccount::SignedOut:
		Row(List, Label(TEXT("Com uma conta, carros, moedas e recordes ficam guardados e aparecem nos seus outros aparelhos."), 30.f, Soft, false, true));
		Row(List, Field(TEXT("Gamertag"), Tag, false));
		Row(List, Field(TEXT("Senha"), Password, true));
		Press(TEXT("ENTRAR"), [this] { Account->SignIn(Tag, Password); }, EKind::Main);
		Press(TEXT("CRIAR CONTA NOVA"), [this] { Account->SignUp(Tag, Password); });
		break;
	case ERallyAccount::MustChangePassword:
		Row(List, Label(TEXT("Esta senha é provisória. Escolha uma nova para continuar."), 30.f, Soft, false, true));
		Row(List, Field(TEXT("Senha atual"), Password, true));
		Row(List, Field(TEXT("Senha nova (8 ou mais)"), Fresh, true));
		Press(TEXT("TROCAR SENHA"), [this] { Account->ChangePassword(Password, Fresh); }, EKind::Main);
		Press(TEXT("SAIR DA CONTA"), [this] { Account->SignOut(); });
		break;
	case ERallyAccount::SignedIn:
		Row(List, Label(Who->Gamertag() + (Who->IsAdmin() ? TEXT("  (administrador)") : TEXT("")), 56.f));
		Row(List, Label([this]
		{
			if (!Account.IsValid()) return FString();
			switch (Account->Sync())
			{
			case ERallySync::Saving: return FString(TEXT("Salvando na conta..."));
			case ERallySync::Offline: return FString(TEXT("Sem internet. O jogo salva na conta quando ela voltar."));
			case ERallySync::Refused: return FString(TEXT("O último progresso não foi aceito pela conta."));
			default: return FString(TEXT("Tudo salvo na conta"));
			}
		}, 30.f, Good, false));
		if (bErasing)
		{
			Row(List, Label(TEXT("Excluir apaga a conta e o progresso guardado nela, para sempre. Digite a senha para confirmar."), 30.f, Red, false, true));
			Row(List, Field(TEXT("Senha"), Password, true));
			Press(TEXT("EXCLUIR PARA SEMPRE"), [this] { Account->Erase(Password); }, EKind::Main);
			Press(TEXT("CANCELAR"), [this] { bErasing = false; Password.Reset(); Refresh(); });
		}
		else if (bChanging)
		{
			Row(List, Field(TEXT("Senha atual"), Password, true));
			Row(List, Field(TEXT("Senha nova (8 ou mais)"), Fresh, true));
			Press(TEXT("TROCAR SENHA"), [this] { Account->ChangePassword(Password, Fresh); }, EKind::Main);
			Press(TEXT("CANCELAR"), [this] { bChanging = false; Password.Reset(); Fresh.Reset(); Refresh(); });
		}
		else
		{
			Press(TEXT("TROCAR SENHA"), [this] { bChanging = true; Refresh(); });
			Press(TEXT("SAIR DA CONTA"), [this] { Account->SignOut(); });
			Press(TEXT("EXCLUIR CONTA"), [this] { bErasing = true; Refresh(); });
		}
		break;
	default:
		Row(List, Label(TEXT("Esta versão do jogo foi feita sem servidor de contas. O progresso fica só neste aparelho."), 32.f, Soft, false, true));
		break;
	}
	Row(List, Label([this] { return !Account.IsValid() ? FString() : Account->IsBusy() ? FString(TEXT("Aguarde...")) : Account->Notice(); }, 32.f, Amber, false, true));
	return Frame(TEXT("CONTA"), SNew(SScrollBox) + SScrollBox::Slot().HAlign(HAlign_Left)[SNew(SBox).WidthOverride(1000.f)[List]], true);
}
