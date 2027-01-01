#pragma once

#include "CoreMinimal.h"
#include "RallySession.h"
#include <string>
#include "Widgets/DeclarativeSyntaxSupport.h"
#include "Widgets/SCompoundWidget.h"

class ARallyPlayerController;
class SBox;
class SVerticalBox;
class URallyAccount;
class URallyProfile;

/** Todas as telas de menu. Cada tela e refeita quando muda algo que altera a lista de botoes; os valores se atualizam sozinhos. */
class SRallyMenu : public SCompoundWidget
{
public:
	SLATE_BEGIN_ARGS(SRallyMenu) {}
		SLATE_ARGUMENT(TWeakObjectPtr<ARallyPlayerController>, Player)
	SLATE_END_ARGS()

	void Construct(const FArguments& InArgs);
	virtual ~SRallyMenu() override;
	void ShowFor(ERallyState State);

	virtual bool SupportsKeyboardFocus() const override { return true; }
	virtual FReply OnKeyDown(const FGeometry& MyGeometry, const FKeyEvent& InKeyEvent) override;

private:
	enum class EPage : uint8 { None, Loading, Error, Home, Garage, Look, Parts, Maps, Options, Account, Pause, Finish };

	void Show(EPage Next);
	void Refresh();
	void Back();
	void Focus();
	/** Volta ao menu (carregando o mapa se preciso) e abre a tela pedida. */
	void Leave(EPage Next);
	void Race(bool bFree);
	void PreviewCar(int32 Car);
	void CarChanged();

	TSharedRef<SWidget> BuildLoading();
	TSharedRef<SWidget> BuildError();
	TSharedRef<SWidget> BuildHome();
	TSharedRef<SWidget> BuildGarage();
	TSharedRef<SWidget> BuildLook();
	TSharedRef<SWidget> BuildParts();
	TSharedRef<SWidget> BuildMaps();
	TSharedRef<SWidget> BuildOptions();
	void FillGame(const TSharedRef<SVerticalBox>& List);
	void FillSound(const TSharedRef<SVerticalBox>& List);
	void FillGraphics(const TSharedRef<SVerticalBox>& List);
	void FillControls(const TSharedRef<SVerticalBox>& List);
	TSharedRef<SWidget> BuildAccount();
	TSharedRef<SWidget> BuildPause();
	TSharedRef<SWidget> BuildFinish();

	/** Titulo com voltar e moedas em cima; conteudo embaixo. bWide ocupa a tela toda, senao deixa o carro a vista. */
	TSharedRef<SWidget> Frame(const FString& Title, const TSharedRef<SWidget>& Inside, bool bWide);
	TSharedRef<SWidget> Field(const FString& Hint, FString& Into, bool bPassword);

	void HandleProfile();
	void HandleAccount();

	URallyProfile& Profile() const;
	URallySession& Session() const;

	TWeakObjectPtr<ARallyPlayerController> Player;
	TWeakObjectPtr<URallyAccount> Account;
	TSharedPtr<SBox> Holder;
	EPage Page = EPage::None, Target = EPage::Home, Before = EPage::Home;
	int32 Tab = 0, ShownMap = 0, Hint = 0;
	bool bErasing = false, bChanging = false;
	uint8 AccountState = 255;
	FString Tag, Password, Fresh;
	std::string Controls;
	FDelegateHandle ProfileHandle, AccountHandle;
};
