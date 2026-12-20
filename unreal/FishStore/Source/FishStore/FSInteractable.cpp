#include "FSInteractable.h"
#include "Components/SceneComponent.h"

AFSInteractable::AFSInteractable()
{
	PrimaryActorTick.bCanEverTick = false;
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
}

FString AFSInteractable::GetPrompt(AFSPlayer* P, const FVector& Hit)
{
	return PromptFn ? PromptFn(P, Hit) : FString();
}

void AFSInteractable::Interact(AFSPlayer* P, FName Action, const FVector& Hit)
{
	if (InteractFn) InteractFn(P, Action, Hit);
}
