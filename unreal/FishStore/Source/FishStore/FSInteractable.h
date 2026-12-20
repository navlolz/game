#pragma once
// Anything the player can look at and use. Subclasses override GetPrompt / Interact; simple things
// (the open sign, the computer, storage rack, build markers) just set PromptFn / InteractFn.

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "FSInteractable.generated.h"

class AFSPlayer;
class AFSStore;

UCLASS()
class FISHSTORE_API AFSInteractable : public AActor
{
	GENERATED_BODY()
public:
	AFSInteractable();

	virtual FString GetPrompt(AFSPlayer* P, const FVector& Hit);
	virtual void Interact(AFSPlayer* P, FName Action, const FVector& Hit);

	TFunction<FString(AFSPlayer*, const FVector&)> PromptFn;
	TFunction<void(AFSPlayer*, FName, const FVector&)> InteractFn;

	UPROPERTY() TObjectPtr<AFSStore> Store;
};
