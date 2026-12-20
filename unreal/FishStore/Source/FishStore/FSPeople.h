#pragma once
// People who walk around the store: customers and staff (port of walker.gd, customer.gd, employee.gd).

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "FSTypes.h"
#include "FSPeople.generated.h"

class AFSStore;
class AFSTank;
class AFSShelf;
class AFSBox;
class UTextRenderComponent;

/** Base: a simple person built from shapes that follows paths on the store's walking grid. */
UCLASS()
class FISHSTORE_API AFSPerson : public AActor
{
	GENERATED_BODY()
public:
	AFSPerson();
	virtual void Tick(float Dt) override;

	UPROPERTY() TObjectPtr<AFSStore> Store;
	float WalkSpeed = 140.f;   // cm/s
	bool bArrived = true;

	void GoTo(const FVector& Target);
	void Face(const FVector& Target);
	void Say(const FString& Text, float Time = 2.5f, FLinearColor Color = FLinearColor::White);
	void BuildPerson(const FLinearColor& Shirt, const FLinearColor& Pants, const FLinearColor& Skin, const FLinearColor& Hair, bool bStaff);

protected:
	TArray<FVector> Path;
	int32 PathI = 0;
	float WalkT = 0.f, BubbleT = 0.f;
	float FaceYaw = 0.f;
	bool bTurnTo = false;
	UPROPERTY() TObjectPtr<USceneComponent> BodyRoot;
	UPROPERTY() TObjectPtr<USceneComponent> HandNode;   // carried things go here
	UPROPERTY() TObjectPtr<UTextRenderComponent> Bubble;
	TArray<USceneComponent*> Legs, Arms;
	void WalkProcess(float Dt);
};

struct FFSCartItem { FString Kind, Id; int32 Qty = 1; float Price = 0; };
struct FFSWant { FString Kind, Id; int32 Qty = 1; };

UCLASS()
class FISHSTORE_API AFSCustomer : public AFSPerson
{
	GENERATED_BODY()
public:
	void Setup(AFSStore* InStore, const TArray<FFSWant>& InWants);
	virtual void Tick(float Dt) override;

	TArray<FFSWant> Wants;
	TArray<FFSCartItem> Cart;
	TArray<FString> Complaints;
	FName State = TEXT("enter");
	bool bHappy = true;
	bool bPaysCash = false;
	bool bPerfectChange = false;
	float Given = -1.f;          // cash handed over (decided once)
	int32 QueueIndex = -1;

	float Total() const;
	int32 ItemCount() const;
	void MoveInQueue(int32 I);
	void FinishCheckout();
	void RefreshHands();
	void AddComplaint(const FString& Text, const FString& Reason, float Rep);

private:
	float WaitT = 0.f, Patience = 100.f;
	FFSWant Current;
	TWeakObjectPtr<AActor> TargetNode;
	bool bReviewed = false;
	void NextItem();
	void DelayNext() { State = TEXT("thinking"); WaitT = 1.2f; }
	float Tolerance() const;
	void AtItem();
	void Leave();
	void Abandon();
};

UCLASS()
class FISHSTORE_API AFSEmployee : public AFSPerson
{
	GENERATED_BODY()
public:
	void Setup(AFSStore* InStore, const FFSEmployee& InInfo);
	virtual void Tick(float Dt) override;
	virtual void EndPlay(const EEndPlayReason::Type Reason) override;
	FFSEmployee Info;

	// current task (filled in by AFSStore::Find*Task)
	struct FTask
	{
		FName Kind;              // dead, medicine, feed, water, scrub, fishbox | stock, haul
		FString Label, Pid;
		TWeakObjectPtr<AFSTank> Tank;
		TWeakObjectPtr<AFSShelf> Shelf;
		TWeakObjectPtr<AFSBox> Box;
		int32 Slot = -1, Qty = 0;
		bool IsValid() const { return !Kind.IsNone(); }
	};
	FTask Task;

private:
	FName State = TEXT("idle");
	float WaitT = 1.f;
	bool bResting = false;
	UPROPERTY() TObjectPtr<AFSBox> Carried;
	void Cashier(float Dt);
	void Aquarist(float Dt);
	void Stocker(float Dt);
	void ReleaseTask();
	void DropCarried();
};
