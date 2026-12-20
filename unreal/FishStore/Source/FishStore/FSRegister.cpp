#include "FSRegister.h"
#include "FSStore.h"
#include "FSPeople.h"
#include "FSPlayer.h"
#include "FSBox.h"
#include "FSHUD.h"
#include "FSGame.h"
#include "FSCatalog.h"
#include "FSShelf.h"
#include "FSMk.h"
#include "Components/TextRenderComponent.h"

namespace { float Snap(float V) { return FMath::RoundToFloat(V * 100.f) / 100.f; } }

AFSRegister::AFSRegister() { PrimaryActorTick.bCanEverTick = true; }

const TArray<float>& AFSRegister::Denoms()
{
	static const TArray<float> D = {20.f, 10.f, 5.f, 1.f, 0.25f, 0.10f, 0.05f, 0.01f};
	return D;
}

void AFSRegister::Setup(AFSStore* InStore)
{
	Store = InStore;
	USceneComponent* R = GetRootComponent();
	// counter with a dark top and a conveyor belt on the customer side
	Mk::Box(this, R, FVector(0.8f, 0.95f, 2.2f), Mk::Mat(Mk::S(0.2f, 0.35f, 0.5f), 0.5f), FVector(0, 0.475f, 0));
	Mk::Box(this, R, FVector(0.86f, 0.04f, 2.26f), Mk::Mat(Mk::S(0.12f, 0.12f, 0.13f), 0.3f), FVector(0, 0.97f, 0));
	Mk::Box(this, R, FVector(0.34f, 0.012f, 1.5f), Mk::Mat(Mk::S(0.05f, 0.05f, 0.05f), 0.8f), FVector(0.18f, 0.995f, 0.3f));
	// till, screen and card terminal
	Mk::Box(this, R, FVector(0.4f, 0.12f, 0.4f), Mk::S(0.18f, 0.18f, 0.2f), FVector(-0.22f, 1.05f, -0.38f));
	Mk::Box(this, R, FVector(0.05f, 0.26f, 0.32f), Mk::S(0.1f, 0.1f, 0.12f), FVector(-0.2f, 1.25f, -0.38f));
	Screen = Mk::Label(this, R, TEXT("OPEN"), 0.05f, FVector(0.03f, 1.28f, -0.38f), FLinearColor(0.4f, 1.f, 0.5f), 0.f);
	Mk::Box(this, R, FVector(0.1f, 0.03f, 0.16f), Mk::S(0.15f, 0.15f, 0.17f), FVector(-0.26f, 1.0f, 0.62f));
	Mk::Box(this, R, FVector(0.15f, 0.09f, 0.15f), Mk::S(0.16f, 0.16f, 0.18f), FVector(-0.2f, 1.03f, -1.0f));   // receipt printer
	Mk::Label(this, R, TEXT("CHECKOUT"), 0.12f, FVector(0, 2.3f, 0), FLinearColor(1, 0.9f, 0.4f), 0.f);
	ItemsRoot = Mk::Node(this, R);
	Mk::Collider(this, R, FVector(0.86f, 1.0f, 2.26f), FVector(0, 0.5f, 0));
	if (UFSGame::Get(this)->UpgradeLevel(TEXT("comfy_queue")) > 0) AddLounge();
}

void AFSRegister::AddLounge()
{
	if (bLounge) return;
	bLounge = true;
	USceneComponent* R = GetRootComponent();
	for (int32 I = 0; I < 2; ++I)   // benches along the queue
		Mk::Box(this, R, FVector(1.2f, 0.45f, 0.4f), Mk::Mat(Mk::S(0.45f, 0.3f, 0.18f), 0.6f), FVector(1.6f + I * 1.4f, 0.225f, 2.4f));
	Mk::Box(this, R, FVector(0.9f, 0.55f, 0.05f), Mk::Mat(Mk::S(0.1f, 0.3f, 0.6f), 0.3f, 0.f, 1.5f), FVector(2.2f, 1.8f, 3.0f));   // fish TV
}

FVector AFSRegister::CustomerSpot() const { return GetActorTransform().TransformPosition(Mk::G(0.75f, 0, 0.6f)); }
FVector AFSRegister::CashierSpot() const { return GetActorTransform().TransformPosition(Mk::G(-0.8f, 0, 0)); }
FVector AFSRegister::QueueSpot(int32 I) const
{
	if (I == 0) return CustomerSpot();
	return GetActorTransform().TransformPosition(Mk::G(0.75f + (I - 1) * 0.8f, 0, 1.6f));
}

int32 AFSRegister::Join(AFSCustomer* C)
{
	Queue.Add(C);
	return Queue.Num() - 1;
}

void AFSRegister::Leave(AFSCustomer* C)
{
	if (C == Cust) ClearCounter();
	const int32 I = Queue.Find(C);
	if (I != INDEX_NONE)
	{
		Queue.RemoveAt(I);
		for (int32 K = 0; K < Queue.Num(); ++K) if (Queue[K]) Queue[K]->MoveInQueue(K);
	}
}

AFSCustomer* AFSRegister::FrontWaiting() const
{
	if (Queue.Num() == 0) return nullptr;
	AFSCustomer* C = Queue[0];
	return (C && IsValid(C) && C->State == TEXT("waiting")) ? C : nullptr;
}

void AFSRegister::ClearCounter()
{
	Mk::ClearChildren(ItemsRoot);
	Units.Empty();
	ChangeGiven.Empty();
	CardEntry.Empty();
	Given = 0.f;
	Cust = nullptr;
	Phase = TEXT("idle");
}

void AFSRegister::PutItemsOnCounter(AFSCustomer* C)
{
	ClearCounter();
	Cust = C;
	const FFSCatalog& Cat = FFSCatalog::Get();
	int32 N = 0;
	for (const FFSCartItem& It : C->Cart)
	{
		const int32 Reps = It.Kind == TEXT("fish") ? 1 : It.Qty;
		for (int32 Q = 0; Q < Reps; ++Q)
		{
			FUnit U;
			U.Price = It.Price * (It.Kind == TEXT("fish") ? It.Qty : 1);
			U.Name = Cat.ItemName(It.Id);
			if (It.Kind == TEXT("fish") && It.Qty > 1) U.Name = FString::Printf(TEXT("%s x%d"), *U.Name, It.Qty);
			U.Node = Mk::Node(this, ItemsRoot, FVector(0.18f, 1.0f, 0.95f - N * 0.16f));
			if (const FFSProduct* P = Cat.Products.Find(It.Id)) AFSShelf::MakeItem(this, U.Node, *P, FVector(0.08f, 0.1f, 0.08f), FVector::ZeroVector);
			else
			{
				UMaterialInterface* Bag = Mk::Clear(Mk::S(0.8f, 0.92f, 1.f, 0.35f));
				Mk::Sphere(this, U.Node, 0.06f, Bag ? Bag : Mk::Mat(Mk::S(0.7f, 0.85f, 0.95f)), FVector(0, 0.07f, 0), FVector(1, 1.3f, 1));
			}
			Units.Add(U);
			++N;
		}
	}
	Phase = TEXT("scan");
}

void AFSRegister::ScanUnit(int32 I)
{
	if (Phase != TEXT("scan") || !Units.IsValidIndex(I) || Units[I].bScanned) return;
	Units[I].bScanned = true;
	int32 K = 0;
	for (const FUnit& U : Units) if (U.bScanned) ++K;
	if (Units[I].Node) Units[I].Node->SetRelativeLocation(Mk::G(0.18f + ((K - 1) % 2) * 0.1f - 0.05f, 1.0f, -0.55f - ((K - 1) / 2) * 0.1f));
	if (AllScanned()) StartPayment();
}

bool AFSRegister::AllScanned() const
{
	for (const FUnit& U : Units) if (!U.bScanned) return false;
	return true;
}

void AFSRegister::StartPayment()
{
	AFSCustomer* C = Cust;
	if (!C) return;
	const float Total = C->Total();
	if (C->bPaysCash)
	{
		if (C->Given < 0.f)
		{
			const float Opts[] = {FMath::CeilToFloat(Total), FMath::CeilToFloat(Total / 5.f) * 5.f, FMath::CeilToFloat(Total / 10.f) * 10.f,
				FMath::CeilToFloat(Total / 20.f) * 20.f, FMath::CeilToFloat(Total / 50.f) * 50.f, FMath::CeilToFloat(Total / 100.f) * 100.f};
			float G = Opts[FMath::RandRange(0, 5)];
			if (G < Total) G += 1.f;
			C->Given = G;
		}
		Given = C->Given;
		Phase = TEXT("pay_cash");
	}
	else Phase = TEXT("pay_card");
}

void AFSRegister::TakeCash()
{
	if (Phase != TEXT("pay_cash")) return;
	Phase = TEXT("change");
	if (ChangeDue() < 0.005f)
	{
		// exact money: nothing to give back
		ChangeGiven.Empty();
	}
}

float AFSRegister::ChangeDue() const { return Cust ? Snap(Given - Cust->Total()) : 0.f; }

float AFSRegister::ChangeCounted() const
{
	float T = 0;
	for (float V : ChangeGiven) T += V;
	return Snap(T);
}

void AFSRegister::AddChange(float V) { if (Phase == TEXT("change")) ChangeGiven.Add(V); }
void AFSRegister::RemoveChange(int32 I) { if (ChangeGiven.IsValidIndex(I)) ChangeGiven.RemoveAt(I); }

void AFSRegister::GiveChange()
{
	if (Phase != TEXT("change") || !Cust) return;
	UFSGame* G = UFSGame::Get(this);
	AFSCustomer* C = Cust;
	const float Diff = Snap(ChangeCounted() - ChangeDue());
	if (FMath::Abs(Diff) < 0.005f)
	{
		G->Notify(TEXT("Perfect change!"), FLinearColor(0.5f, 1, 0.6f));
		G->Track(TEXT("perfect_change"));
		C->bPerfectChange = true;
	}
	else if (Diff > 0.f) G->Notify(FString::Printf(TEXT("You gave %s too much change!"), *Mk::Money(Diff)), FLinearColor(1, 0.7f, 0.4f));
	else
	{
		G->Notify(FString::Printf(TEXT("You short-changed the customer by %s! They're annoyed."), *Mk::Money(-Diff)), FLinearColor(1, 0.5f, 0.4f));
		C->Complaints.Add(TEXT("Wrong change"));
		G->ChangeRep(-2.f);
		G->Complain(TEXT("Wrong change"));
		C->bHappy = false;
	}
	Finish(C, Given - ChangeCounted());
}

void AFSRegister::TakeCard()
{
	if (Phase != TEXT("pay_card")) return;
	Phase = TEXT("card");
	CardEntry.Empty();
}

void AFSRegister::KeyPress(const FString& K)
{
	if (Phase != TEXT("card") || !Cust) return;
	if (K == TEXT("C")) CardEntry.Empty();
	else if (K == TEXT("OK"))
	{
		const int32 Cents = CardEntry.IsEmpty() ? -1 : FCString::Atoi(*CardEntry);
		if (Cents == FMath::RoundToInt(Cust->Total() * 100.f))
		{
			Phase = TEXT("done");
			DoneT = 0.7f;
			return;
		}
		UFSGame::Get(this)->Notify(FString::Printf(TEXT("Wrong amount entered - the total is %s."), *Mk::Money(Cust->Total())), FLinearColor(1, 0.6f, 0.4f));
		CardEntry.Empty();
	}
	else if (CardEntry.Len() < 7)
	{
		CardEntry += K;
		CardEntry = FString::FromInt(FCString::Atoi(*CardEntry));
		if (CardEntry == TEXT("0")) CardEntry.Empty();
	}
}

TArray<float> AFSRegister::Breakdown(float Amount, bool bAllowHundreds)
{
	TArray<float> Out;
	int32 Cents = FMath::RoundToInt(Amount * 100.f);
	static const int32 Dens[] = {10000, 5000, 2000, 1000, 500, 100, 25, 10, 5, 1};
	for (int32 D : Dens)
	{
		if (!bAllowHundreds && D == 10000) continue;
		while (Cents >= D) { Out.Add(D / 100.f); Cents -= D; }
	}
	return Out;
}

void AFSRegister::Finish(AFSCustomer* C, float Received)
{
	UFSGame* G = UFSGame::Get(this);
	const FFSCatalog& Cat = FFSCatalog::Get();
	G->Earn(Received);
	G->Today.Customers++;
	G->Track(TEXT("customers"));
	for (const FFSCartItem& It : C->Cart)
	{
		if (It.Kind == TEXT("fish"))
		{
			G->Today.FishSold += It.Qty;
			G->Track(TEXT("fish_sold"), It.Qty);
			if (const FFSFish* F = Cat.Fish.Find(It.Id)) if (F->Water == TEXT("salt")) G->Track(TEXT("salt_sold"), It.Qty);
		}
		else
		{
			G->Today.ItemsSold += It.Qty;
			G->Track(TEXT("items_sold"), It.Qty);
		}
	}
	Leave(C);
	C->FinishCheckout();
}

void AFSRegister::CashierStep()
{
	if (Phase == TEXT("scan"))
	{
		for (int32 I = 0; I < Units.Num(); ++I)
			if (!Units[I].bScanned) { ScanUnit(I); return; }
	}
	else if (Phase == TEXT("pay_cash")) TakeCash();
	else if (Phase == TEXT("change"))
	{
		for (float V : Breakdown(ChangeDue(), false)) AddChange(V);
		GiveChange();
	}
	else if (Phase == TEXT("pay_card")) TakeCard();
	else if (Phase == TEXT("card") && Cust)
	{
		CardEntry = FString::FromInt(FMath::RoundToInt(Cust->Total() * 100.f));
		KeyPress(TEXT("OK"));
	}
}

void AFSRegister::Tick(float Dt)
{
	Super::Tick(Dt);
	if (Cashier && !IsValid(Cashier)) Cashier = nullptr;
	if (Cust && !IsValid(Cust)) ClearCounter();
	for (int32 I = Queue.Num() - 1; I >= 0; --I) if (!Queue[I] || !IsValid(Queue[I])) Queue.RemoveAt(I);
	AFSCustomer* C = FrontWaiting();
	if (C && Cust != C) PutItemsOnCounter(C);
	if (Phase == TEXT("done"))
	{
		DoneT -= Dt;
		if (DoneT <= 0.f && Cust) Finish(Cust, Cust->Total());
	}
	else if (Cust && Cashier && !bPlayerBusy)
	{
		CashierT += Dt;
		if (CashierT >= 0.7f) { CashierT = 0.f; CashierStep(); }
	}
	else CashierT = 0.f;
	if (Screen) Screen->SetText(FText::FromString(Queue.Num() > 0 ? FString::Printf(TEXT("%d in line"), Queue.Num()) : FString(TEXT("OPEN"))));
}

FString AFSRegister::GetPrompt(AFSPlayer* P, const FVector& Hit)
{
	if (Cashier) return FString::Printf(TEXT("Register (cashier %s is working)"), *Cashier->Info.Name);
	AFSCustomer* C = FrontWaiting();
	if (!C) return TEXT("[E] Stand at the register (no customers waiting)");
	return FString::Printf(TEXT("[E] Check out customer (%d items)"), C->ItemCount());
}

void AFSRegister::Interact(AFSPlayer* P, FName Action, const FVector& Hit)
{
	if (Action != TEXT("interact") || Cashier) return;
	if (P && P->Held)
	{
		UFSGame::Get(this)->Notify(TEXT("Put the box down first (Q)."), FLinearColor(1, 0.8f, 0.4f));
		return;
	}
	if (Store && Store->Hud) Store->Hud->OpenRegister(this);
}
