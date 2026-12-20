#include "FSGameMode.h"
#include "FSHUD.h"
#include "FSStore.h"
#include "Engine/World.h"
#include "GameFramework/PlayerController.h"

AFSGameMode::AFSGameMode()
{
	DefaultPawnClass = nullptr;
	HUDClass = AFSHUD::StaticClass();
	PlayerControllerClass = APlayerController::StaticClass();
}

void AFSGameMode::HandleStartingNewPlayer_Implementation(APlayerController* NewPlayer)
{
	// no pawn yet: the main menu shows first, the store spawns and possesses the player on start
	// (the HUD was already created in PostLogin)
}

void AFSGameMode::StartPlay()
{
	Super::StartPlay();
	FActorSpawnParameters P;
	P.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
	GetWorld()->SpawnActor<AFSStore>(AFSStore::StaticClass(), FTransform::Identity, P);
}
