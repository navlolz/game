#pragma once
// Store shelf with product slots (port of scripts/world/shelf.gd).

#include "CoreMinimal.h"
#include "FSInteractable.h"
#include "FSTypes.h"
#include "FSShelf.generated.h"

struct FFSProduct;
class UTextRenderComponent;

UCLASS()
class FISHSTORE_API AFSShelf : public AFSInteractable
{
	GENERATED_BODY()
public:
	void Setup(AFSStore* InStore, TSharedPtr<FFSFixtureData> InData);

	static constexpr float LEVEL_H = 0.42f;
	static constexpr float DEPTH = 0.5f;
	TSharedPtr<FFSFixtureData> FData;
	TArray<FFSShelfSlot>& Slots() const { return FData->Slots; }
	float W = 1.3f;
	int32 Levels = 3, Cols = 2;

	FVector SlotPos(int32 I) const;           // Godot local metres
	int32 SlotAt(const FVector& WorldHit) const;
	void RefreshSlot(int32 I);
	void RefreshAll();
	bool IsEmptyShelf() const;
	int32 SlotWith(const FString& Pid) const;
	int32 Take(int32 I, int32 N);
	int32 Add(int32 I, const FString& Pid, int32 N);
	FVector ApproachPoint() const;

	/** Little product models (bottles, bags, boxes, pots) - also used for the storage rack and customers. */
	static void MakeItem(AActor* Owner, USceneComponent* Parent, const FFSProduct& P, const FVector& Size, const FVector& Pos);

	virtual FString GetPrompt(AFSPlayer* P, const FVector& Hit) override;
	virtual void Interact(AFSPlayer* P, FName Action, const FVector& Hit) override;

	TMap<int32, TWeakObjectPtr<AActor>> Claims;   // slot -> stocker refilling it

private:
	void Build();
	TArray<USceneComponent*> SlotNodes;
	TArray<UTextRenderComponent*> Tags;
};
