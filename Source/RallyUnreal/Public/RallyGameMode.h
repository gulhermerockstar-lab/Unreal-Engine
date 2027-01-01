#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "RallyGameMode.generated.h"

/** Modo unico do jogo: escolhe controlador e interface e abre o menu. As regras da corrida ficam em URallySession. */
UCLASS()
class RALLYUNREAL_API ARallyGameMode : public AGameModeBase
{
	GENERATED_BODY()
public:
	ARallyGameMode();
	virtual void StartPlay() override;
};
