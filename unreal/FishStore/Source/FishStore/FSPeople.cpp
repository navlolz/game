#include "FSPeople.h"
#include "FSStore.h"
#include "FSRegister.h"
#include "FSTank.h"
#include "FSShelf.h"
#include "FSBox.h"
#include "FSPlayer.h"
#include "FSGame.h"
#include "FSCatalog.h"
#include "FSMk.h"
#include "Components/TextRenderComponent.h"
#include "Camera/CameraComponent.h"

namespace
{
	FLinearColor Pick(std::initializer_list<const TCHAR*> Hex)
	{
		TArray<const TCHAR*> A(Hex);
		return FSHexColor(A[FMath::RandRange(0, A.Num() - 1)]);
	}
}

// ================================================================== person
AFSPerson::AFSPerson()
{
	PrimaryActorTick.bCanEverTick = true;
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
}

void AFSPerson::BuildPerson(const FLinearColor& Shirt, const FLinearColor& Pants, const FLinearColor& Skin, const FLinearColor& Hair, bool bStaff)
{
	USceneComponent* R = GetRootComponent();
	BodyRoot = Mk::Node(this, R);
	const float Build = FMath::FRandRange(0.9f, 1.15f);
	BodyRoot->SetRelativeScale3D(FVector(1.f, Build * 0.97f, FMath::FRandRange(0.93f, 1.06f)));
	UMaterialInterface* SkinM = Mk::Mat(Skin, 0.6f);
	UMaterialInterface* ShirtM = Mk::Mat(Shirt, 0.9f);
	UMaterialInterface* PantsM = Mk::Mat(Pants, 0.9f);
	UMaterialInterface* ShoeM = Mk::Mat(Pick({TEXT("ebebe6"), TEXT("141417"), TEXT("4d331f"), TEXT("595c66")}), 0.7f);
	UMaterialInterface* HairM = Mk::Mat(Hair, 0.8f);
	// legs swing from the hips (person faces Unreal +X / Godot +x)
	for (int32 S = -1; S <= 1; S += 2)
	{
		USceneComponent* Hip = Mk::Node(this, BodyRoot, FVector(0, 0.86f, S * 0.1f));
		Mk::Cyl(this, Hip, 0.065f, 0.82f, PantsM, FVector(0, -0.41f, 0));
		Mk::Box(this, Hip, FVector(0.24f, 0.07f, 0.1f), ShoeM, FVector(0.05f, -0.83f, 0));
		Legs.Add(Hip);
	}
	Mk::Box(this, BodyRoot, FVector(0.22f, 0.2f, 0.36f), PantsM, FVector(0, 0.92f, 0));
	Mk::Box(this, BodyRoot, FVector(0.24f, 0.52f, 0.4f), ShirtM, FVector(0, 1.25f, 0));
	if (bStaff)   // store apron
		Mk::Box(this, BodyRoot, FVector(0.02f, 0.62f, 0.3f), Mk::Mat(Mk::S(0.1f, 0.42f, 0.62f), 0.9f), FVector(0.125f, 1.08f, 0));
	Mk::Cyl(this, BodyRoot, 0.05f, 0.08f, SkinM, FVector(0, 1.54f, 0));
	Mk::Sphere(this, BodyRoot, 0.11f, SkinM, FVector(0, 1.67f, 0), FVector(1.f, 1.15f, 0.95f));
	for (int32 S = -1; S <= 1; S += 2)
		Mk::Sphere(this, BodyRoot, 0.014f, Mk::Mat(FLinearColor(0.02f, 0.02f, 0.02f), 0.2f), FVector(0.1f, 1.69f, S * 0.04f));
	Mk::Sphere(this, BodyRoot, 0.115f, HairM, FVector(-0.015f, 1.72f, 0), FVector(1.f, 0.8f, 1.f));
	if (bStaff)
	{
		Mk::Cyl(this, BodyRoot, 0.12f, 0.06f, Mk::Mat(Mk::S(0.1f, 0.42f, 0.62f), 0.8f), FVector(0, 1.79f, 0));
		Mk::Box(this, BodyRoot, FVector(0.12f, 0.015f, 0.2f), Mk::Mat(Mk::S(0.1f, 0.42f, 0.62f), 0.8f), FVector(0.12f, 1.765f, 0));
	}
	for (int32 S = -1; S <= 1; S += 2)
	{
		USceneComponent* Sh = Mk::Node(this, BodyRoot, FVector(0, 1.47f, S * 0.24f));
		Mk::Cyl(this, Sh, 0.045f, 0.3f, ShirtM, FVector(0, -0.15f, 0));
		Mk::Cyl(this, Sh, 0.04f, 0.3f, SkinM, FVector(0, -0.43f, 0));
		Arms.Add(Sh);
	}
	HandNode = Mk::Node(this, BodyRoot, FVector(0.35f, 1.0f, 0));
	Bubble = Mk::Label(this, R, TEXT(""), 0.09f, FVector(0, 2.12f, 0), FLinearColor::White, 0.f);
}

void AFSPerson::GoTo(const FVector& Target)
{
	FVector From = GetActorLocation();
	Path = Store ? Store->Nav.FindPath(From, Target) : TArray<FVector>{Target};
	PathI = 0;
	bArrived = Path.Num() == 0;
	bTurnTo = false;
}

void AFSPerson::Face(const FVector& Target)
{
	const FVector D = Target - GetActorLocation();
	if (FVector2D(D.X, D.Y).Size() < 1.f) return;
	FaceYaw = D.Rotation().Yaw;
	bTurnTo = true;
}

void AFSPerson::Say(const FString& Text, float Time, FLinearColor Color)
{
	if (!Bubble) return;
	Bubble->SetText(FText::FromString(Text));
	Bubble->SetTextRenderColor(Color.ToFColor(true));
	BubbleT = Time;
}

void AFSPerson::WalkProcess(float Dt)
{
	const bool bMoving = !bArrived && Path.IsValidIndex(PathI);
	if (bMoving)
	{
		FVector P = GetActorLocation();
		FVector T = Path[PathI];
		T.Z = 0.f;
		FVector D = T - FVector(P.X, P.Y, 0.f);
		const float Dist = D.Size();
		const float Step = WalkSpeed * Dt;
		if (Dist <= Step)
		{
			SetActorLocation(FVector(T.X, T.Y, 0.f));
			if (++PathI >= Path.Num()) bArrived = true;
		}
		else
		{
			D /= Dist;
			SetActorLocation(FVector(P.X, P.Y, 0.f) + D * Step);
			const FRotator Want(0.f, D.Rotation().Yaw, 0.f);
			SetActorRotation(FMath::RInterpTo(GetActorRotation(), Want, Dt, 8.f));
		}
		WalkT += Dt * WalkSpeed / 100.f * 4.2f;
	}
	else
	{
		WalkT = FMath::FInterpTo(WalkT, FMath::RoundToFloat(WalkT / PI) * PI, Dt, 6.f);
		if (bTurnTo) SetActorRotation(FMath::RInterpTo(GetActorRotation(), FRotator(0.f, FaceYaw, 0.f), Dt, 6.f));
	}
	const float Swing = FMath::Sin(WalkT) * 28.f;
	for (int32 I = 0; I < Legs.Num(); ++I) Legs[I]->SetRelativeRotation(FRotator(I == 0 ? Swing : -Swing, 0.f, 0.f));
	for (int32 I = 0; I < Arms.Num(); ++I) Arms[I]->SetRelativeRotation(FRotator(I == 0 ? -Swing * 0.7f : Swing * 0.7f, 0.f, 0.f));
	if (Bubble)
	{
		BubbleT -= Dt;
		if (BubbleT <= 0.f) Bubble->SetText(FText::GetEmpty());
		else if (Store && Store->Player && Store->Player->Cam)
		{
			const FVector To = Store->Player->Cam->GetComponentLocation() - Bubble->GetComponentLocation();
			Bubble->SetWorldRotation(FRotator(0.f, To.Rotation().Yaw, 0.f));
		}
	}
}

void AFSPerson::Tick(float Dt)
{
	Super::Tick(Dt);
	WalkProcess(Dt);
}

// ================================================================== customer
void AFSCustomer::Setup(AFSStore* InStore, const TArray<FFSWant>& InWants)
{
	Store = InStore;
	Wants = InWants;
	WalkSpeed = FMath::FRandRange(120.f, 160.f);
	BuildPerson(
		Pick({TEXT("2f3e56"), TEXT("3b3b3f"), TEXT("7a2e36"), TEXT("5b6b3a"), TEXT("9aa0a6"), TEXT("e9e6df"), TEXT("c9a227"), TEXT("2d6e73"),
			TEXT("4a6fa5"), TEXT("c48b9f"), TEXT("2f5233"), TEXT("1d1d1f"), TEXT("b5651d"), TEXT("6d5f8a"), TEXT("d8cbb3")}),
		Pick({TEXT("2b3a55"), TEXT("3d5a80"), TEXT("1f2a3c"), TEXT("b8a27a"), TEXT("1b1b1d"), TEXT("5a5a5e"), TEXT("4b3a2a"), TEXT("6b7b8c")}),
		Pick({TEXT("f1c27d"), TEXT("e0ac69"), TEXT("c68642"), TEXT("8d5524"), TEXT("ffdbac"), TEXT("6b4226"), TEXT("f3d3b8"), TEXT("a8714a")}),
		Pick({TEXT("2c1b10"), TEXT("090806"), TEXT("6a4e3a"), TEXT("b07a4a"), TEXT("d8c09a"), TEXT("8e8680"), TEXT("504444"), TEXT("3b2418"), TEXT("c9c6c2")}),
		false);
	bPaysCash = FMath::FRand() < 0.5f;
	UFSGame* G = UFSGame::Get(this);
	Patience = 100.f * (G->UpgradeLevel(TEXT("store_music")) > 0 ? 1.5f : 1.f) * (G->UpgradeLevel(TEXT("comfy_queue")) > 0 ? 2.f : 1.f);
	NextItem();
}

void AFSCustomer::AddComplaint(const FString& Text, const FString& Reason, float Rep)
{
	UFSGame* G = UFSGame::Get(this);
	Complaints.Add(Reason);
	Say(Text, 3.f, FLinearColor(1, 0.6f, 0.5f));
	G->Complain(Reason);
	G->ChangeRep(-Rep);
	bHappy = false;
}

void AFSCustomer::NextItem()
{
	UFSGame* G = UFSGame::Get(this);
	if (G->bLockedOut) Wants.Empty();
	if (Wants.Num() == 0)
	{
		if (Cart.Num() == 0) Leave();
		else
		{
			State = TEXT("to_queue");
			QueueIndex = Store->Register->Join(this);
			GoTo(Store->Register->QueueSpot(QueueIndex));
		}
		return;
	}
	Current = Wants[0];
	Wants.RemoveAt(0);
	State = TEXT("to_item");
	TargetNode = nullptr;
	const FString Name = FFSCatalog::Get().ItemName(Current.Id);
	if (Current.Kind == TEXT("product"))
	{
		int32 Slot;
		AFSShelf* S = Store->FindShelfWith(Current.Id, Slot);
		if (!S)
		{
			AddComplaint(TEXT("Out of stock: ") + Name, TEXT("Out of stock"), 0.4f);
			DelayNext();
			return;
		}
		TargetNode = S;
		GoTo(S->ApproachPoint());
	}
	else
	{
		AFSTank* T = Store->FindTankWith(Current.Id);
		if (!T)
		{
			AddComplaint(FString::Printf(TEXT("No %s?!"), *Name), TEXT("Fish out of stock"), 0.4f);
			DelayNext();
			return;
		}
		TargetNode = T;
		GoTo(T->ApproachPoint());
	}
}

float AFSCustomer::Tolerance() const
{
	UFSGame* G = UFSGame::Get(this);
	float T = FMath::FRandRange(1.f, 1.45f) * (0.9f + G->Reputation / 500.f);
	if (G->UpgradeLevel(TEXT("store_music")) > 0) T *= 1.1f;
	return T;
}

void AFSCustomer::AtItem()
{
	UFSGame* G = UFSGame::Get(this);
	const FFSCatalog& Cat = FFSCatalog::Get();
	AActor* T = TargetNode.Get();
	if (!T) { NextItem(); return; }
	Face(T->GetActorLocation());
	const float Price = G->GetPrice(Current.Id);
	if (Price > Cat.MarketPrice(Current.Id) * Tolerance())
	{
		AddComplaint(TEXT("Too expensive!"), TEXT("Prices too high"), 0.6f);
		DelayNext();
		return;
	}
	if (AFSShelf* S = Cast<AFSShelf>(T))
	{
		const int32 I = S->SlotWith(Current.Id);
		if (I < 0) AddComplaint(TEXT("Out of stock: ") + Cat.ItemName(Current.Id), TEXT("Out of stock"), 0.4f);
		else
		{
			const int32 N = S->Take(I, Current.Qty);
			Cart.Add({TEXT("product"), Current.Id, N, Price});
			RefreshHands();
		}
	}
	else if (AFSTank* Tank = Cast<AFSTank>(T))
	{
		if (Tank->DeadCount() > 0) AddComplaint(TEXT("Ew! Dead fish in the tank!"), TEXT("Dead fish on display"), 1.5f);
		else if (Tank->Quality() < 45.f || Tank->TD().Algae > 60.f) AddComplaint(TEXT("Gross, that tank is filthy!"), TEXT("Dirty tanks"), 1.f);
		else
		{
			const int32 N = Tank->TakeFish(Current.Id, Current.Qty);
			if (N > 0)
			{
				Cart.Add({TEXT("fish"), Current.Id, N, Price});
				RefreshHands();
				Say(FString::Printf(TEXT("Ooh, %s!"), *Cat.ItemName(Current.Id)), 2.f, FLinearColor(0.7f, 1, 0.8f));
			}
			else AddComplaint(FString::Printf(TEXT("All the %s look sick..."), *Cat.ItemName(Current.Id)), TEXT("Sick fish"), 0.8f);
		}
	}
	DelayNext();
}

float AFSCustomer::Total() const
{
	float T = 0;
	for (const FFSCartItem& C : Cart) T += C.Price * C.Qty;
	return FMath::RoundToFloat(T * 100.f) / 100.f;
}

int32 AFSCustomer::ItemCount() const
{
	int32 N = 0;
	for (const FFSCartItem& C : Cart) N += C.Qty;
	return N;
}

void AFSCustomer::MoveInQueue(int32 I)
{
	QueueIndex = I;
	if (State == TEXT("to_queue") || State == TEXT("queue") || State == TEXT("waiting"))
	{
		State = TEXT("to_queue");
		GoTo(Store->Register->QueueSpot(I));
	}
}

void AFSCustomer::RefreshHands()
{
	if (!HandNode) return;
	Mk::ClearChildren(HandNode);
	if (Cart.Num() == 0) return;
	bool bFish = false, bProduct = false;
	for (const FFSCartItem& C : Cart) (C.Kind == TEXT("fish") ? bFish : bProduct) = true;
	if (State == TEXT("leave"))
	{
		// paid: a store bag
		Mk::Box(this, HandNode, FVector(0.08f, 0.32f, 0.26f), Mk::Mat(Mk::S(0.1f, 0.42f, 0.62f), 0.8f), FVector(-0.1f, -0.2f, 0.3f));
		return;
	}
	if (bProduct)   // shopping basket
	{
		Mk::Box(this, HandNode, FVector(0.3f, 0.16f, 0.22f), Mk::Mat(Mk::S(0.85f, 0.15f, 0.12f), 0.5f), FVector(-0.1f, -0.15f, 0.3f));
		for (int32 I = 0; I < FMath::Min(Cart.Num(), 3); ++I)
			if (const FFSProduct* P = FFSCatalog::Get().Products.Find(Cart[I].Id))
				Mk::Box(this, HandNode, FVector(0.07f, 0.09f, 0.07f), P->Color, FVector(-0.18f + I * 0.08f, -0.05f, 0.3f));
	}
	if (bFish)      // a bag of water with fish
	{
		UMaterialInterface* Bag = Mk::Clear(Mk::S(0.8f, 0.92f, 1.f, 0.35f));
		Mk::Sphere(this, HandNode, 0.09f, Bag ? Bag : Mk::Mat(Mk::S(0.7f, 0.85f, 0.95f)), FVector(-0.05f, -0.15f, -0.3f), FVector(1, 1.3f, 1));
		for (const FFSCartItem& C : Cart)
			if (const FFSFish* F = FFSCatalog::Get().Fish.Find(C.Id))
			{
				Mk::Sphere(this, HandNode, 0.02f, Mk::Mat(F->C1), FVector(-0.05f, -0.16f, -0.3f), FVector(1, 0.5f, 0.4f));
				break;
			}
	}
}

void AFSCustomer::FinishCheckout()
{
	if (bHappy)
	{
		Say(TEXT("Thanks!"), 2.f, FLinearColor(0.7f, 1, 0.7f));
		UFSGame::Get(this)->ChangeRep(0.6f);
	}
	Leave();
	RefreshHands();
}

void AFSCustomer::Leave()
{
	if (!bReviewed && Store)
	{
		bReviewed = true;
		Store->CustomerLeftStore(this);
	}
	State = TEXT("leave");
	GoTo(Store->ExitPoint);
}

void AFSCustomer::Abandon()
{
	UFSGame* G = UFSGame::Get(this);
	Store->Register->Leave(this);
	AddComplaint(TEXT("I've waited forever! I'm leaving."), TEXT("Long checkout lines"), 3.f);
	for (const FFSCartItem& C : Cart)
		if (C.Kind == TEXT("product")) G->Backstock.FindOrAdd(C.Id) += C.Qty;
	Cart.Empty();
	RefreshHands();
	Leave();
}

void AFSCustomer::Tick(float Dt)
{
	Super::Tick(Dt);
	if (!Store) return;
	if (State == TEXT("thinking"))
	{
		WaitT -= Dt;
		if (WaitT <= 0.f) NextItem();
	}
	else if (State == TEXT("to_item"))
	{
		if (bArrived)
		{
			State = TEXT("browse");
			WaitT = FMath::FRandRange(1.f, 2.2f);
			if (AActor* T = TargetNode.Get()) Face(T->GetActorLocation());
		}
	}
	else if (State == TEXT("browse"))
	{
		WaitT -= Dt;
		if (WaitT <= 0.f) AtItem();
	}
	else if (State == TEXT("to_queue"))
	{
		if (bArrived)
		{
			State = QueueIndex == 0 ? TEXT("waiting") : TEXT("queue");
			Face(Store->Register->GetActorLocation());
		}
	}
	else if (State == TEXT("queue") || State == TEXT("waiting"))
	{
		if (Store->Register->Cust != this) Patience -= Dt;
		if (Patience <= 0.f) Abandon();
	}
	else if (State == TEXT("leave"))
	{
		if (bArrived)
		{
			Store->CustomerLeft(this);
			Destroy();
		}
	}
}

// ================================================================== employee
void AFSEmployee::Setup(AFSStore* InStore, const FFSEmployee& InInfo)
{
	Store = InStore;
	Info = InInfo;
	WalkSpeed = 150.f;
	BuildPerson(FSHexColor(TEXT("2a6f97")), FSHexColor(TEXT("2b2b30")),
		Pick({TEXT("f1c27d"), TEXT("e0ac69"), TEXT("c68642"), TEXT("8d5524"), TEXT("ffdbac"), TEXT("6b4226")}),
		Pick({TEXT("2c1b10"), TEXT("090806"), TEXT("6a4e3a"), TEXT("b07a4a"), TEXT("d8c09a")}), true);
	WaitT = FMath::FRandRange(0.5f, 2.f);
}

void AFSEmployee::EndPlay(const EEndPlayReason::Type Reason)
{
	ReleaseTask();
	if (Store && Store->Register && Store->Register->Cashier == this) Store->Register->Cashier = nullptr;
	Super::EndPlay(Reason);
}

void AFSEmployee::Tick(float Dt)
{
	Super::Tick(Dt);
	if (!Store) return;
	if (Carried)
	{
		Carried->SetActorLocationAndRotation(GetActorTransform().TransformPosition(FVector(38.f, 0.f, 100.f)), GetActorRotation());
	}
	if (Info.Type == TEXT("cashier")) Cashier(Dt);
	else if (Info.Type == TEXT("aquarist")) Aquarist(Dt);
	else if (Info.Type == TEXT("stocker")) Stocker(Dt);
}

void AFSEmployee::Cashier(float Dt)
{
	if (State == TEXT("idle"))
	{
		GoTo(Store->Register->CashierSpot());
		State = TEXT("going");
	}
	else if (State == TEXT("going") && bArrived)
	{
		State = TEXT("working");
		Face(Store->Register->CustomerSpot());
		Store->Register->Cashier = this;
		Say(TEXT("Next customer, please!"), 2.f);
	}
}

void AFSEmployee::ReleaseTask()
{
	if (AFSTank* T = Task.Tank.Get()) if (T->ClaimedBy == this) T->ClaimedBy = nullptr;
	if (AFSBox* B = Task.Box.Get()) if (B->ClaimedBy == this) B->ClaimedBy = nullptr;
	if (AFSShelf* S = Task.Shelf.Get()) if (Store) Store->StockClaims.Remove(FString::Printf(TEXT("%d_%d"), S->FData->Uid, Task.Slot));
	Task = FTask();
	State = TEXT("idle");
	WaitT = 0.5f;
}

void AFSEmployee::DropCarried()
{
	if (!Carried) return;
	Carried->SetHeld(false);
	Carried->ClaimedBy = nullptr;
	Carried = nullptr;
}

void AFSEmployee::Aquarist(float Dt)
{
	UFSGame* G = UFSGame::Get(this);
	const FFSCatalog& Cat = FFSCatalog::Get();
	if (State == TEXT("idle"))
	{
		WaitT -= Dt;
		if (WaitT > 0.f) return;
		Task = Store->FindTankTask(this);
		if (!Task.IsValid()) Task = Store->FindFishBoxTask(this);
		if (!Task.IsValid())
		{
			// nothing needs doing: wait in the back room, out of the customers' way
			WaitT = 2.f;
			if (!bResting)
			{
				bResting = true;
				State = TEXT("to_back");
				GoTo(Store->AquaristRestPoint());
			}
			return;
		}
		bResting = false;
		if (Task.Kind == TEXT("fishbox"))
		{
			State = TEXT("to_fishbox");
			WaitT = 25.f;
			GoTo(Task.Box->GetActorLocation());
			return;
		}
		State = TEXT("going");
		GoTo(Task.Tank->ApproachPoint());
	}
	else if (State == TEXT("to_back"))
	{
		if (bArrived) { Face(Store->StorageRackPos); State = TEXT("idle"); }
	}
	else if (State == TEXT("going"))
	{
		if (!Task.Tank.IsValid()) { ReleaseTask(); return; }
		if (bArrived)
		{
			Face(Task.Tank->GetActorLocation());
			State = TEXT("working");
			WaitT = 3.f;
			Say(Task.Label + TEXT("..."), 3.f, FLinearColor(0.7f, 0.9f, 1));
		}
	}
	else if (State == TEXT("working"))
	{
		WaitT -= Dt;
		if (WaitT <= 0.f)
		{
			if (Task.Tank.IsValid()) Store->DoTankTask(Task);
			ReleaseTask();
		}
	}
	else if (State == TEXT("to_fishbox"))
	{
		WaitT -= Dt;
		AFSBox* B = Task.Box.Get();
		if (!B || (Store->Player && Store->Player->Held == B) || WaitT <= 0.f || !Task.Tank.IsValid()) { ReleaseTask(); return; }
		if (bArrived || FVector::Dist2D(GetActorLocation(), B->GetActorLocation()) < 100.f)
		{
			B->SetHeld(true);
			Carried = B;
			Say(FString::Printf(TEXT("Bringing %s to a tank"), *Cat.ItemName(B->Id)), 2.f, FLinearColor(0.7f, 0.9f, 1));
			State = TEXT("carry_fish");
			GoTo(Task.Tank->ApproachPoint());
		}
	}
	else if (State == TEXT("carry_fish"))
	{
		if (!Carried || !Task.Tank.IsValid()) { DropCarried(); ReleaseTask(); return; }
		if (bArrived) { Face(Task.Tank->GetActorLocation()); State = TEXT("releasing"); WaitT = 1.2f; }
	}
	else if (State == TEXT("releasing"))
	{
		WaitT -= Dt;
		if (WaitT > 0.f) return;
		AFSTank* T = Task.Tank.Get();
		if (!Carried || !T) { DropCarried(); ReleaseTask(); return; }
		const FString Sp = Carried->Id;
		const FFSFish* F = Cat.Fish.Find(Sp);
		if (F && T->CanAddFish(Sp).IsEmpty() && T->Bioload() + F->Size <= T->Spec->Cap)
		{
			T->AddFish(Sp);
			WaitT = 0.6f;
			if (Carried->Count <= 1)
			{
				AFSBox* B = Carried;
				Carried = nullptr;
				B->Consume(1);
				Say(TEXT("All fish released"), 2.f, FLinearColor(0.7f, 0.9f, 1));
				ReleaseTask();
			}
			else Carried->Consume(1);
			return;
		}
		// this tank is full: try another one, or leave the box in the back
		if (T->ClaimedBy == this) T->ClaimedBy = nullptr;
		if (AFSTank* T2 = Store->TankForFish(Sp, this))
		{
			Task.Tank = T2;
			T2->ClaimedBy = this;
			State = TEXT("carry_fish");
			GoTo(T2->ApproachPoint());
			return;
		}
		Say(FString::Printf(TEXT("No room for more %s"), *Cat.ItemName(Sp)), 2.5f, FLinearColor(1, 0.8f, 0.5f));
		State = TEXT("box_to_back");
		GoTo(Store->AquaristRestPoint());
	}
	else if (State == TEXT("box_to_back"))
	{
		if (bArrived || !Carried)
		{
			if (Carried) Carried->NoRoomUntil = FPlatformTime::Seconds() + 60.0;
			DropCarried();
			ReleaseTask();
		}
	}
}

void AFSEmployee::Stocker(float Dt)
{
	UFSGame* G = UFSGame::Get(this);
	const FFSCatalog& Cat = FFSCatalog::Get();
	if (State == TEXT("idle"))
	{
		WaitT -= Dt;
		if (WaitT > 0.f) return;
		Task = Store->FindStockTask(this);
		if (!Task.IsValid()) { WaitT = 4.f; return; }
		if (Task.Kind == TEXT("haul"))
		{
			State = TEXT("to_box");
			WaitT = 25.f;
			GoTo(Task.Box->GetActorLocation());
			return;
		}
		State = TEXT("to_storage");
		GoTo(Store->StoragePoint);
	}
	else if (State == TEXT("to_box"))
	{
		WaitT -= Dt;
		AFSBox* B = Task.Box.Get();
		if (!B || (Store->Player && Store->Player->Held == B) || WaitT <= 0.f) { ReleaseTask(); return; }
		if (bArrived || FVector::Dist2D(GetActorLocation(), B->GetActorLocation()) < 100.f)
		{
			// pick the box up; its contents count as stored right away (safe if the game saves now)
			G->Backstock.FindOrAdd(B->Id) += B->Count;
			Say(TEXT("Taking ") + Cat.ItemName(B->Id) + TEXT(" to storage"), 2.f);
			B->SetHeld(true);
			B->Count = 0;   // already in storage
			Carried = B;
			State = TEXT("haul_to_storage");
			GoTo(Store->StoragePoint);
		}
	}
	else if (State == TEXT("haul_to_storage"))
	{
		if (bArrived)
		{
			Face(Store->StorageRackPos);
			if (Carried)
			{
				AFSBox* B = Carried;
				Carried = nullptr;
				Store->OnBoxGone(B);
				B->Destroy();
			}
			Store->RefreshStorageVis();
			ReleaseTask();
		}
	}
	else if (State == TEXT("to_storage"))
	{
		if (bArrived) { State = TEXT("grab"); WaitT = 1.5f; Face(Store->StorageRackPos); }
	}
	else if (State == TEXT("grab"))
	{
		WaitT -= Dt;
		if (WaitT > 0.f) return;
		const int32 Have = G->Backstock.FindRef(Task.Pid);
		Task.Qty = FMath::Min(Have, Task.Qty);
		if (Task.Qty <= 0) { ReleaseTask(); return; }
		if (Have - Task.Qty <= 0) G->Backstock.Remove(Task.Pid);
		else G->Backstock.Add(Task.Pid, Have - Task.Qty);
		Store->RefreshStorageVis();
		Say(FString::Printf(TEXT("Got %d %s"), Task.Qty, *Cat.ItemName(Task.Pid)), 2.f);
		if (!Task.Shelf.IsValid()) { G->Backstock.FindOrAdd(Task.Pid) += Task.Qty; ReleaseTask(); return; }
		State = TEXT("to_shelf");
		GoTo(Task.Shelf->ApproachPoint());
	}
	else if (State == TEXT("to_shelf"))
	{
		if (!Task.Shelf.IsValid()) { G->Backstock.FindOrAdd(Task.Pid) += Task.Qty; ReleaseTask(); return; }
		if (bArrived) { Face(Task.Shelf->GetActorLocation()); State = TEXT("stocking"); WaitT = 2.f; }
	}
	else if (State == TEXT("stocking"))
	{
		WaitT -= Dt;
		if (WaitT > 0.f) return;
		int32 Added = 0;
		if (AFSShelf* S = Task.Shelf.Get()) Added = S->Add(Task.Slot, Task.Pid, Task.Qty);
		if (Task.Qty - Added > 0) G->Backstock.FindOrAdd(Task.Pid) += Task.Qty - Added;
		ReleaseTask();
	}
}
