#include "RallyGameMode.h"

#include "RallyHud.h"
#include "RallyPlayerController.h"
#include "RallySession.h"

ARallyGameMode::ARallyGameMode()
{
	DefaultPawnClass = nullptr; // os carros sao criados pela sessao
	PlayerControllerClass = ARallyPlayerController::StaticClass();
	HUDClass = ARallyHud::StaticClass();
}

void ARallyGameMode::StartPlay()
{
	Super::StartPlay();
	if (URallySession* Session = URallySession::Get(this)) Session->ShowMenu();
}
