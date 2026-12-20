#include "FSBox.h"
#include "FSCatalog.h"
#include "FSMk.h"
#include "FSStore.h"
#include "FSPlayer.h"
#include "Components/BoxComponent.h"
#include "Components/TextRenderComponent.h"

AFSBox::AFSBox()
{
	Body = CreateDefaultSubobject<UBoxComponent>(TEXT("Body"));
	RootComponent = Body;
	Body->SetCollisionProfileName(TEXT("PhysicsActor"));
	Body->SetBoxExtent(FVector(25, 20, 17));
}

void AFSBox::Setup(AFSStore* InStore, const FFSBoxSave& C)
{
	Store = InStore;
	Type = C.Type;
	Id = C.Id;
	Count = C.Count;
	bDelivery = C.bDelivery;
	const FFSCatalog& Cat = FFSCatalog::Get();
	FVector Size(0.5f, 0.34f, 0.4f);   // Godot x, y (height), z
	FLinearColor Col = Mk::S(0.72f, 0.55f, 0.35f);
	FLinearColor Stripe = FLinearColor::White;
	if (Type == TEXT("fish"))
	{
		Size = FVector(0.46f, 0.3f, 0.36f);
		Col = Mk::S(0.95f, 0.96f, 0.97f);   // styrofoam
		Stripe = Mk::S(0.2f, 0.55f, 0.9f);
	}
	else if (Type == TEXT("fixture"))
	{
		const FFSFixture* F = Cat.Fixtures.Find(Id);
		Size = FVector(F ? FMath::Clamp(F->W * 0.7f, 0.7f, 1.6f) : 1.f, 0.6f, 0.55f);
		Stripe = Mk::S(0.1f, 0.42f, 0.62f);
	}
	else if (const FFSProduct* P = Cat.Products.Find(Id)) Stripe = P->Color;
	Half = Mk::BoxScale(Size) * 50.f;
	Body->SetBoxExtent(Half);
	Body->SetMassOverrideInKg(NAME_None, Type == TEXT("fixture") ? 25.f : 6.f, true);
	Body->SetLinearDamping(0.5f);
	Body->SetAngularDamping(1.0f);
	Mk::Box(this, Body, Size, Mk::Mat(Col, 0.85f), FVector::ZeroVector);
	Mk::Box(this, Body, FVector(Size.X + 0.004f, 0.06f, Size.Z + 0.004f), Mk::Mat(Stripe, 0.6f), FVector(0, Size.Y * 0.18f, 0));
	if (Type != TEXT("fish"))   // packing tape
		Mk::Box(this, Body, FVector(Size.X + 0.002f, 0.003f, 0.06f), Mk::Mat(Mk::S(0.78f, 0.62f, 0.38f), 0.2f), FVector(0, Size.Y * 0.5f, 0));
	for (int32 S = -1; S <= 1; S += 2)
		Labels.Add(Mk::Label(this, Body, TEXT(""), 0.035f, FVector(0, Size.Y * 0.32f, S * (Size.Z * 0.5f + 0.004f)),
			FLinearColor(0.08f, 0.08f, 0.1f), S > 0 ? 90.f : -90.f));
	Body->SetSimulatePhysics(true);
	Refresh();
}

FString AFSBox::Title() const
{
	const FFSCatalog& Cat = FFSCatalog::Get();
	if (Type == TEXT("fish")) return FString::Printf(TEXT("LIVE FISH: %s x%d"), *Cat.ItemName(Id), Count);
	if (Type == TEXT("fixture")) return Cat.ItemName(Id);
	return FString::Printf(TEXT("%s x%d"), *Cat.ItemName(Id), Count);
}

void AFSBox::Refresh()
{
	FString T = Title();
	if (T.Len() > 28) T = T.Left(26) + TEXT("..");
	for (UTextRenderComponent* L : Labels) L->SetText(FText::FromString(T));
}

void AFSBox::Consume(int32 N)
{
	Count -= N;
	if (Count <= 0)
	{
		if (Store) Store->OnBoxGone(this);
		Destroy();
	}
	else Refresh();
}

void AFSBox::AddUnits(int32 N)
{
	Count += N;
	Refresh();
}

FFSBoxSave AFSBox::ToSave() const
{
	FFSBoxSave S;
	S.Type = Type; S.Id = Id; S.Count = Count; S.bDelivery = bDelivery;
	S.Pos = Mk::ToG(GetActorLocation());
	return S;
}

void AFSBox::SetHeld(bool bHeld)
{
	Body->SetSimulatePhysics(!bHeld);
	Body->SetCollisionEnabled(bHeld ? ECollisionEnabled::NoCollision : ECollisionEnabled::QueryAndPhysics);
}

FString AFSBox::GetPrompt(AFSPlayer* P, const FVector& Hit)
{
	if (P && P->Held) return Title();
	return TEXT("[E] Pick up: ") + Title();
}

void AFSBox::Interact(AFSPlayer* P, FName Action, const FVector& Hit)
{
	if (Action == TEXT("interact") && P && !P->Held) P->PickUp(this);
}
