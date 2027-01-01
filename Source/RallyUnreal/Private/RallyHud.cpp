#include "RallyHud.h"

#include "Engine/GameViewportClient.h"
#include "Engine/World.h"
#include "Misc/CoreDelegates.h"
#include "RallyPlayerController.h"
#include "RallySession.h"
#include "RallyUnreal.h"
#include "UI/SRallyMenu.h"
#include "UI/SRallyPanel.h"
#include "UI/SRallyTouch.h"
#include "Widgets/Layout/SSafeZone.h"
#include "Widgets/SOverlay.h"

void ARallyHud::BeginPlay()
{
	Super::BeginPlay();
	ARallyPlayerController* Player = Cast<ARallyPlayerController>(GetOwningPlayerController());
	UGameViewportClient* View = GetWorld()->GetGameViewport();
	URallySession* Session = URallySession::Get(this);
	if (!Player || !View || !Session)
	{
		UE_LOG(LogRally, Error, TEXT("Interface nao criada: falta ARallyPlayerController, janela ou sessao."));
		return;
	}
	// A tela de referencia tem 1080 de altura: a curva de escala padrao da Unreal (lado menor, 1080 = 1) ja faz isso.
	Root = SNew(SOverlay)
		+ SOverlay::Slot()
		[
			SNew(SSafeZone)
			[
				SNew(SOverlay)
				+ SOverlay::Slot()[SAssignNew(Panel, SRallyPanel).Player(Player)]
				+ SOverlay::Slot()[SAssignNew(Touch, SRallyTouch).Player(Player)]
			]
		]
		+ SOverlay::Slot()[SAssignNew(Menu, SRallyMenu).Player(Player)];
	View->AddViewportWidgetContent(Root.ToSharedRef(), 10);

	StateHandle = Session->OnStateChanged.AddUObject(this, &ARallyHud::HandleState);
	MessageHandle = Session->OnMessage.AddUObject(this, &ARallyHud::HandleMessage);
	BackgroundHandle = FCoreDelegates::ApplicationWillEnterBackgroundDelegate.AddUObject(this, &ARallyHud::HandleBackground);
	HandleState();
}

void ARallyHud::EndPlay(const EEndPlayReason::Type Reason)
{
	FCoreDelegates::ApplicationWillEnterBackgroundDelegate.Remove(BackgroundHandle);
	if (URallySession* Session = URallySession::Get(this))
	{
		Session->OnStateChanged.Remove(StateHandle);
		Session->OnMessage.Remove(MessageHandle);
	}
	UGameViewportClient* View = GetWorld() ? GetWorld()->GetGameViewport() : nullptr;
	if (Root.IsValid() && View) View->RemoveViewportWidgetContent(Root.ToSharedRef());
	Panel.Reset();
	Touch.Reset();
	Menu.Reset();
	Root.Reset();
	Super::EndPlay(Reason);
}

void ARallyHud::HandleState()
{
	ARallyPlayerController* Player = Cast<ARallyPlayerController>(GetOwningPlayerController());
	const URallySession* Session = URallySession::Get(this);
	if (!Player || !Session || !Root.IsValid()) return;
	const ERallyState State = Session->State();
	const bool bDriving = State == ERallyState::Racing || State == ERallyState::Countdown;
	Panel->SetVisibility(bDriving ? EVisibility::HitTestInvisible : EVisibility::Collapsed);
	Touch->SetEditing(false);
	Touch->SetVisibility(bDriving ? EVisibility::Visible : EVisibility::Collapsed);
	if (State == ERallyState::Countdown) Panel->Restart();
	// O menu escolhe o foco depois que o controlador arruma a entrada.
	Player->SetMenuOpen(!bDriving);
	Menu->ShowFor(State);
}

void ARallyHud::HandleMessage(const FString& Text)
{
	if (Panel.IsValid()) Panel->Notify(Text);
}

void ARallyHud::HandleBackground()
{
	URallySession* Session = URallySession::Get(this);
	if (Session && (Session->State() == ERallyState::Racing || Session->State() == ERallyState::Countdown)) Session->SetPaused(true);
}

void ARallyHud::EditControls(bool bOn)
{
	if (!Root.IsValid()) return;
	Touch->SetEditing(bOn);
	Touch->SetVisibility(bOn ? EVisibility::Visible : EVisibility::Collapsed);
	Menu->SetVisibility(bOn ? EVisibility::Collapsed : EVisibility::SelfHitTestInvisible);
}
