#pragma once

#include "CoreMinimal.h"
#include "GameFramework/HUD.h"
#include "RallyHud.generated.h"

class SRallyMenu;
class SRallyPanel;
class SRallyTouch;
class SWidget;

/** Cria a interface (Slate, sem Blueprints): painel da corrida, botoes de toque e menus. Dono: interface. */
UCLASS()
class RALLYUNREAL_API ARallyHud : public AHUD
{
	GENERATED_BODY()
public:
	virtual void BeginPlay() override;
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;

	/** Liga o editor de posicao dos botoes; ao fechar, volta para as opcoes. */
	void EditControls(bool bOn);

private:
	void HandleState();
	void HandleMessage(const FString& Text);
	void HandleBackground();

	TSharedPtr<SWidget> Root;
	TSharedPtr<SRallyPanel> Panel;
	TSharedPtr<SRallyTouch> Touch;
	TSharedPtr<SRallyMenu> Menu;
	FDelegateHandle StateHandle, MessageHandle, BackgroundHandle;
};
