#pragma once
// A cardboard box (products / fixtures) or styrofoam fish box that can be carried, dropped and used
// (port of scripts/world/box.gd).

#include "CoreMinimal.h"
#include "FSInteractable.h"
#include "FSTypes.h"
#include "FSBox.generated.h"

class UBoxComponent;
class UTextRenderComponent;

UCLASS()
class FISHSTORE_API AFSBox : public AFSInteractable
{
	GENERATED_BODY()
public:
	AFSBox();
	void Setup(AFSStore* InStore, const FFSBoxSave& C);

	FString Type, Id;
	int32 Count = 1;
	bool bDelivery = false;    // fresh off the truck: stockers may carry it to storage
	UPROPERTY() TObjectPtr<AActor> ClaimedBy;
	double NoRoomUntil = 0;    // aquarists skip fish boxes no tank has room for, for a while

	FString Title() const;
	void Consume(int32 N);
	void AddUnits(int32 N);
	FFSBoxSave ToSave() const;
	void SetHeld(bool bHeld);
	FVector HalfSize() const { return Half; }

	virtual FString GetPrompt(AFSPlayer* P, const FVector& Hit) override;
	virtual void Interact(AFSPlayer* P, FName Action, const FVector& Hit) override;

	UPROPERTY() TObjectPtr<UBoxComponent> Body;

private:
	FVector Half;
	TArray<UTextRenderComponent*> Labels;
	void Refresh();
};
