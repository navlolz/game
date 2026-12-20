#pragma once
// First-person player: walk, sprint, crouch, jump, look, pick up and carry boxes, use things
// (port of scripts/player.gd). Keys come from the rebindable bindings in UFSGame.

#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "FSPlayer.generated.h"

class UCameraComponent;
class USceneComponent;
class AFSBox;
class AFSInteractable;
class AFSStore;

UCLASS()
class FISHSTORE_API AFSPlayer : public ACharacter
{
	GENERATED_BODY()
public:
	AFSPlayer();
	virtual void Tick(float Dt) override;

	UPROPERTY() TObjectPtr<AFSStore> Store;
	UPROPERTY() TObjectPtr<UCameraComponent> Cam;
	UPROPERTY() TObjectPtr<USceneComponent> Hand;
	UPROPERTY() TObjectPtr<AFSBox> Held;
	UPROPERTY() TObjectPtr<AFSInteractable> LookTarget;
	FVector LookHit = FVector::ZeroVector;
	bool bEnabled = true;     // false while a menu is open

	void PickUp(AFSBox* Box);
	void Drop();
	void ReleaseHeld();       // the held box was used up / placed: destroy it
	FString PromptText() const;

private:
	bool Pressed(FName Action) const;
	bool Down(FName Action) const;
	void Use(FName Action);
	void UpdateLook();
	bool bCrouchToggle = false;
	float EyeH = 162.f;
	float StepT = 0.f;
};
