#pragma once
// Checkout counter with a customer queue (port of scripts/world/register.gd). The front customer puts
// their items on the belt; the player (in the HUD's checkout screen) or a hired cashier scans them,
// takes cash and counts the change, or types the total on the card terminal.
// Local layout (Godot metres): the counter runs along z; customers stand on +x, the cashier on -x.

#include "CoreMinimal.h"
#include "FSInteractable.h"
#include "FSRegister.generated.h"

class AFSCustomer;
class AFSEmployee;
class UTextRenderComponent;

UCLASS()
class FISHSTORE_API AFSRegister : public AFSInteractable
{
	GENERATED_BODY()
public:
	AFSRegister();
	void Setup(AFSStore* InStore);
	virtual void Tick(float Dt) override;

	UPROPERTY() TArray<TObjectPtr<AFSCustomer>> Queue;
	UPROPERTY() TObjectPtr<AFSEmployee> Cashier;
	UPROPERTY() TObjectPtr<AFSCustomer> Cust;    // customer whose items are on the counter
	bool bPlayerBusy = false;

	struct FUnit { FString Name; float Price = 0; bool bScanned = false; USceneComponent* Node = nullptr; };
	TArray<FUnit> Units;
	FName Phase = TEXT("idle");   // idle, scan, pay_cash, change, pay_card, card, done
	float Given = 0.f;
	TArray<float> ChangeGiven;
	FString CardEntry;
	static const TArray<float>& Denoms();

	FVector CustomerSpot() const;
	FVector CashierSpot() const;
	FVector QueueSpot(int32 I) const;
	int32 Join(AFSCustomer* C);
	void Leave(AFSCustomer* C);
	AFSCustomer* FrontWaiting() const;

	void ScanUnit(int32 I);
	bool AllScanned() const;
	void TakeCash();
	void AddChange(float V);
	void RemoveChange(int32 I);
	float ChangeDue() const;
	float ChangeCounted() const;
	void GiveChange();
	void TakeCard();
	void KeyPress(const FString& K);
	void Finish(AFSCustomer* C, float Received);
	void AddLounge();

	virtual FString GetPrompt(AFSPlayer* P, const FVector& Hit) override;
	virtual void Interact(AFSPlayer* P, FName Action, const FVector& Hit) override;

	static TArray<float> Breakdown(float Amount, bool bAllowHundreds = true);

private:
	void PutItemsOnCounter(AFSCustomer* C);
	void ClearCounter();
	void StartPayment();
	void CashierStep();
	float CashierT = 0.f, DoneT = 0.f;
	UPROPERTY() TObjectPtr<USceneComponent> ItemsRoot;
	UPROPERTY() TObjectPtr<UTextRenderComponent> Screen;
	bool bLounge = false;
};
