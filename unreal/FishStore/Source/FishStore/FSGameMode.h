#pragma once
// Game mode: no default pawn (the store spawns the player when a game starts), our HUD, and the
// store actor that builds the world.

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "FSGameMode.generated.h"

UCLASS()
class FISHSTORE_API AFSGameMode : public AGameModeBase
{
	GENERATED_BODY()
public:
	AFSGameMode();
	virtual void StartPlay() override;
	virtual void HandleStartingNewPlayer_Implementation(APlayerController* NewPlayer) override;
};
