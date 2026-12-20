#include "FSShelf.h"
#include "FSCatalog.h"
#include "FSGame.h"
#include "FSMk.h"
#include "FSStore.h"
#include "FSPlayer.h"
#include "FSBox.h"
#include "Components/TextRenderComponent.h"

void AFSShelf::Setup(AFSStore* InStore, TSharedPtr<FFSFixtureData> InData)
{
	Store = InStore;
	FData = InData;
	if (const FFSFixture* Spec = FFSCatalog::Get().Fixtures.Find(FData->Type))
	{
		W = Spec->W; Levels = Spec->Levels; Cols = Spec->Cols;
	}
	if (Slots().Num() != Levels * Cols) Slots().SetNum(Levels * Cols);
	Build();
	RefreshAll();
}

void AFSShelf::Build()
{
	USceneComponent* R = GetRootComponent();
	UMaterialInterface* Metal = Mk::Mat(Mk::S(0.8f, 0.82f, 0.85f), 0.35f, 0.7f);
	const float Top = 0.12f + Levels * LEVEL_H;
	// gondola shelving: pegboard back, uprights, shelves with a lip, store-blue kick plate
	Mk::Box(this, R, FVector(W - 0.032f, Top, 0.02f), Mk::Mat(Mk::S(0.85f, 0.83f, 0.78f), 0.8f), FVector(0, Top * 0.5f, -DEPTH * 0.5f + 0.012f));
	for (int32 SX = -1; SX <= 1; SX += 2)
	{
		Mk::Box(this, R, FVector(0.04f, Top + 0.04f, 0.05f), Metal, FVector(SX * (W * 0.5f - 0.038f), (Top + 0.04f) * 0.5f, -DEPTH * 0.5f + 0.03f));
		Mk::Box(this, R, FVector(0.015f, Top, DEPTH), Mk::Mat(Mk::S(0.9f, 0.91f, 0.93f), 0.5f, 0.3f), FVector(SX * (W * 0.5f - 0.0075f), Top * 0.5f, 0));
	}
	UMaterialInterface* ShelfMat = Mk::Mat(Mk::S(0.93f, 0.94f, 0.95f), 0.4f, 0.4f);
	for (int32 L = 0; L <= Levels; ++L)
	{
		const float Y = 0.1f + L * LEVEL_H;
		Mk::Box(this, R, FVector(W - 0.03f, 0.02f, DEPTH - 0.02f), ShelfMat, FVector(0, Y, 0));
		Mk::Box(this, R, FVector(W - 0.03f, 0.045f, 0.012f), ShelfMat, FVector(0, Y - 0.012f, DEPTH * 0.5f - 0.006f));
	}
	Mk::Box(this, R, FVector(W, 0.1f, 0.012f), Mk::Mat(Mk::S(0.12f, 0.35f, 0.6f), 0.35f, 0.4f), FVector(0, 0.05f, DEPTH * 0.5f - 0.01f));
	for (int32 I = 0; I < Levels * Cols; ++I)
	{
		SlotNodes.Add(Mk::Node(this, R, SlotPos(I)));
		Mk::Box(this, R, FVector(W / Cols - 0.06f, 0.04f, 0.004f), Mk::Mat(Mk::S(1, 0.98f, 0.85f), 0.3f), SlotPos(I) + FVector(0, -0.035f, DEPTH * 0.5f + 0.002f));
		Tags.Add(Mk::Label(this, R, TEXT(""), 0.022f, SlotPos(I) + FVector(0, -0.035f, DEPTH * 0.5f + 0.006f), FLinearColor(0.05f, 0.05f, 0.05f)));
	}
	Mk::Collider(this, R, FVector(W, Top, DEPTH), FVector(0, Top * 0.5f, 0));
}

FVector AFSShelf::SlotPos(int32 I) const
{
	const int32 L = I / Cols, C = I % Cols;
	return FVector(-W * 0.5f + (C + 0.5f) * W / Cols, 0.1f + 0.0125f + L * LEVEL_H, 0);
}

int32 AFSShelf::SlotAt(const FVector& WorldHit) const
{
	const FVector LP = Mk::ToG(GetActorTransform().InverseTransformPosition(WorldHit));
	const int32 C = FMath::Clamp((int32)((LP.X + W * 0.5f) / (W / Cols)), 0, Cols - 1);
	const int32 L = FMath::Clamp((int32)((LP.Y - 0.1f) / LEVEL_H), 0, Levels - 1);
	return L * Cols + C;
}

void AFSShelf::MakeItem(AActor* Owner, USceneComponent* Parent, const FFSProduct& P, const FVector& Sz, const FVector& Pos)
{
	const FLinearColor C = P.Color;
	const FLinearColor White = Mk::S(0.97f, 0.97f, 0.97f);
	if (P.Shape == TEXT("bottle"))
	{
		Mk::Cyl(Owner, Parent, Sz.X * 0.48f, Sz.Y * 0.8f, Mk::Mat(C, 0.3f), Pos + FVector(0, Sz.Y * 0.4f, 0));
		Mk::Cyl(Owner, Parent, Sz.X * 0.3f, Sz.Y * 0.2f, Mk::Mat(White, 0.3f), Pos + FVector(0, Sz.Y * 0.9f, 0));
		Mk::Cyl(Owner, Parent, Sz.X * 0.5f, Sz.Y * 0.3f, Mk::Mat(White, 0.4f), Pos + FVector(0, Sz.Y * 0.4f, 0));
	}
	else if (P.Shape == TEXT("bag"))
	{
		Mk::Box(Owner, Parent, FVector(Sz.X, Sz.Y, Sz.Z * 0.6f), C, Pos + FVector(0, Sz.Y * 0.5f, 0));
		Mk::Box(Owner, Parent, FVector(Sz.X * 0.7f, Sz.Y * 0.35f, Sz.Z * 0.62f), White, Pos + FVector(0, Sz.Y * 0.6f, 0));
	}
	else if (P.Shape == TEXT("pot"))
	{
		Mk::Cyl(Owner, Parent, Sz.X * 0.32f, Sz.Y * 0.35f, Mk::Mat(Mk::S(0.15f, 0.15f, 0.15f)), Pos + FVector(0, Sz.Y * 0.17f, 0));
		for (int32 K = 0; K < 3; ++K)
		{
			UStaticMeshComponent* Leaf = Mk::Box(Owner, Parent, FVector(Sz.X * 0.12f, Sz.Y * 0.7f, 0.01f), C, Pos + FVector(0, Sz.Y * 0.6f, 0));
			Leaf->SetRelativeRotation(FRotator(0.f, K * 60.f, 14.f));
		}
	}
	else if (P.Shape == TEXT("tank"))
	{
		UMaterialInterface* Gl = Mk::Clear(Mk::S(0.7f, 0.9f, 1.f, 0.35f));
		Mk::Box(Owner, Parent, Sz * FVector(0.95f, 0.85f, 0.9f), Gl ? Gl : Mk::Mat(Mk::S(0.6f, 0.8f, 0.9f)), Pos + FVector(0, Sz.Y * 0.43f, 0));
		Mk::Box(Owner, Parent, FVector(Sz.X * 0.95f, Sz.Y * 0.06f, Sz.Z * 0.9f), Mk::S(0.1f, 0.1f, 0.1f), Pos + FVector(0, Sz.Y * 0.88f, 0));
	}
	else if (P.Shape == TEXT("decor"))
	{
		Mk::Box(Owner, Parent, Sz * FVector(1, 0.9f, 1), Mk::S(0.85f, 0.8f, 0.7f), Pos + FVector(0, Sz.Y * 0.45f, 0));
		Mk::Sphere(Owner, Parent, Sz.X * 0.3f, Mk::Mat(C), Pos + FVector(0, Sz.Y * 0.5f, Sz.Z * 0.4f), FVector(1, 1, 0.4f));
	}
	else
	{
		Mk::Box(Owner, Parent, Sz, C, Pos + FVector(0, Sz.Y * 0.5f, 0));
		Mk::Box(Owner, Parent, FVector(Sz.X * 1.01f, Sz.Y * 0.25f, Sz.Z * 1.01f), White, Pos + FVector(0, Sz.Y * 0.7f, 0));
	}
}

void AFSShelf::RefreshSlot(int32 I)
{
	if (!SlotNodes.IsValidIndex(I)) return;
	Mk::ClearChildren(SlotNodes[I]);
	const FFSShelfSlot& S = Slots()[I];
	const FFSCatalog& Cat = FFSCatalog::Get();
	const FFSProduct* P = Cat.Products.Find(S.Pid);
	if (!P)
	{
		Tags[I]->SetText(FText::FromString(TEXT("(empty)")));
		return;
	}
	UFSGame* G = UFSGame::Get(this);
	Tags[I]->SetText(FText::FromString(FString::Printf(TEXT("%s  %s"), *P->Name.Left(18), *Mk::Money(G ? G->GetPrice(S.Pid) : P->Price))));
	const int32 Cap = Cat.SlotCapacity(S.Pid);
	int32 NX = 3, NZ = 4;
	FVector Size(0.07f, 0.13f, 0.07f);
	if (P->Size == TEXT("m")) { NX = 2; NZ = 3; Size = FVector(0.15f, 0.17f, 0.12f); }
	else if (P->Size == TEXT("l")) { NX = 1; NZ = 3; Size = FVector(0.26f, 0.24f, 0.13f); }
	else if (P->Size == TEXT("xl")) { NX = 1; NZ = 1; Size = FVector(0.48f, 0.32f, 0.36f); }
	const float SW = W / Cols - 0.06f;
	for (int32 K = 0; K < FMath::Min(S.Count, Cap); ++K)
	{
		const int32 IZ = K / NX, IX = K % NX;
		const float X = -SW * 0.5f + (IX + 0.5f) * SW / NX;
		const float Z = DEPTH * 0.5f - 0.06f - IZ * (DEPTH - 0.08f) / NZ;
		MakeItem(this, SlotNodes[I], *P, Size, FVector(X, 0, Z));
	}
}

void AFSShelf::RefreshAll() { for (int32 I = 0; I < Slots().Num(); ++I) RefreshSlot(I); }

bool AFSShelf::IsEmptyShelf() const
{
	for (const FFSShelfSlot& S : Slots()) if (S.Count > 0) return false;
	return true;
}

int32 AFSShelf::SlotWith(const FString& Pid) const
{
	for (int32 I = 0; I < Slots().Num(); ++I) if (Slots()[I].Pid == Pid && Slots()[I].Count > 0) return I;
	return -1;
}

int32 AFSShelf::Take(int32 I, int32 N)
{
	FFSShelfSlot& S = Slots()[I];
	const int32 K = FMath::Min(N, S.Count);
	S.Count -= K;
	RefreshSlot(I);
	return K;
}

int32 AFSShelf::Add(int32 I, const FString& Pid, int32 N)
{
	FFSShelfSlot& S = Slots()[I];
	if (!S.Pid.IsEmpty() && S.Pid != Pid && S.Count > 0) return 0;
	S.Pid = Pid;
	const int32 K = FMath::Min(N, FFSCatalog::Get().SlotCapacity(Pid) - S.Count);
	if (K <= 0) return 0;
	S.Count += K;
	RefreshSlot(I);
	return K;
}

FVector AFSShelf::ApproachPoint() const
{
	return GetActorTransform().TransformPosition(Mk::G(0, 0, DEPTH * 0.5f + 0.65f));
}

FString AFSShelf::GetPrompt(AFSPlayer* P, const FVector& Hit)
{
	const FFSCatalog& Cat = FFSCatalog::Get();
	const int32 I = SlotAt(Hit);
	const FFSShelfSlot& S = Slots()[I];
	const FString Desc = S.Pid.IsEmpty() ? FString(TEXT("Empty slot"))
		: FString::Printf(TEXT("%s (%d/%d)"), *Cat.ItemName(S.Pid), S.Count, Cat.SlotCapacity(S.Pid));
	AFSBox* Box = P ? P->Held : nullptr;
	if (!Box)
	{
		if (!S.Pid.IsEmpty() && S.Count > 0) return Desc + TEXT("   [E] Take 1 out   [F] Take all out   [R] Pack up shelf");
		if (!S.Pid.IsEmpty()) return Desc + TEXT("   [F] Clear label   [R] Pack up shelf");
		return Desc + TEXT("   [R] Pack up shelf");
	}
	if (Box->Type != TEXT("product")) return Desc;
	if (S.Pid.IsEmpty() || S.Pid == Box->Id || S.Count == 0) return Desc + TEXT("   [E] Stock 1   [F] Take 1 back");
	return Desc + TEXT("   (different product)");
}

void AFSShelf::Interact(AFSPlayer* P, FName Action, const FVector& Hit)
{
	UFSGame* G = UFSGame::Get(this);
	const int32 I = SlotAt(Hit);
	FFSShelfSlot& S = Slots()[I];
	AFSBox* Box = P ? P->Held : nullptr;
	if (Action == TEXT("pack") && !Box)
	{
		if (Store) Store->PackFixture(this);
		return;
	}
	if (!Box)
	{
		if (Action == TEXT("secondary") && !S.Pid.IsEmpty() && S.Count == 0)
		{
			S.Pid.Empty();
			RefreshSlot(I);
		}
		else if (!S.Pid.IsEmpty() && S.Count > 0 && (Action == TEXT("interact") || Action == TEXT("secondary")) && Store)
		{
			// take items off the shelf into a box in your hands (E = one, F = the whole slot)
			const FString Pid = S.Pid;
			const int32 N = Take(I, Action == TEXT("interact") ? 1 : S.Count);
			FFSBoxSave C;
			C.Type = TEXT("product"); C.Id = Pid; C.Count = N;
			AFSBox* NB = Store->SpawnBox(C, P->GetActorLocation() + FVector(0, 0, 100));
			P->PickUp(NB);
			if (S.Count == 0)
			{
				S.Pid.Empty();
				RefreshSlot(I);
			}
		}
		return;
	}
	if (Box->Type != TEXT("product")) return;
	const FString Pid = Box->Id;
	if (Action == TEXT("interact"))
	{
		if (!S.Pid.IsEmpty() && S.Pid != Pid && S.Count > 0)
		{
			G->Notify(TEXT("This slot holds a different product. Take it out first (E / F with empty hands)."), FLinearColor(1, 0.7f, 0.4f));
			return;
		}
		if (Add(I, Pid, 1) == 1) Box->Consume(1);
		else G->Notify(TEXT("This slot is full."), FLinearColor(1, 0.7f, 0.4f));
	}
	else if (Action == TEXT("secondary") && S.Pid == Pid && S.Count > 0)
	{
		Take(I, 1);
		Box->AddUnits(1);
	}
}
