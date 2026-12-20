#include "FSTruck.h"
#include "FSMk.h"

AFSTruck::AFSTruck()
{
	PrimaryActorTick.bCanEverTick = true;
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
}

void AFSTruck::Setup(float InZ, float InDockX)
{
	Z = InZ;
	DockX = InDockX;
	USceneComponent* R = GetRootComponent();
	// box truck facing +x: cab in front, cargo box behind with the company name
	Mk::Box(this, R, FVector(4.2f, 2.3f, 2.2f), Mk::Mat(Mk::S(0.93f, 0.93f, 0.9f), 0.5f), FVector(-0.9f, 1.65f, 0));
	Mk::Box(this, R, FVector(4.21f, 0.35f, 2.21f), Mk::Mat(Mk::S(0.1f, 0.42f, 0.62f), 0.4f), FVector(-0.9f, 1.0f, 0));
	Mk::Box(this, R, FVector(1.6f, 1.6f, 2.1f), Mk::Mat(Mk::S(0.1f, 0.42f, 0.62f), 0.35f, 0.3f), FVector(2.1f, 1.3f, 0));
	UMaterialInterface* Gl = Mk::Clear(Mk::S(0.2f, 0.3f, 0.35f, 0.6f));
	Mk::Box(this, R, FVector(0.05f, 0.6f, 1.9f), Gl ? Gl : Mk::Mat(Mk::S(0.15f, 0.2f, 0.25f), 0.1f), FVector(2.91f, 1.65f, 0));
	Mk::Label(this, R, TEXT("AquaSupply Co."), 0.35f, FVector(-0.9f, 1.8f, 1.12f), Mk::S(0.1f, 0.42f, 0.62f), 90.f);
	Mk::Label(this, R, TEXT("AquaSupply Co."), 0.35f, FVector(-0.9f, 1.8f, -1.12f), Mk::S(0.1f, 0.42f, 0.62f), -90.f);
	UMaterialInterface* Tire = Mk::Mat(Mk::S(0.05f, 0.05f, 0.05f), 0.9f);
	for (float WX : {2.1f, -0.4f, -2.2f})
		for (int32 S = -1; S <= 1; S += 2)
		{
			USceneComponent* W = Mk::Node(this, R, FVector(WX, 0.45f, S * 1.0f));
			UStaticMeshComponent* T = Mk::Cyl(this, W, 0.45f, 0.3f, Tire, FVector::ZeroVector);
			T->SetRelativeRotation(FRotator(0.f, 0.f, 90.f));
			Wheels.Add(W);
		}
	X = -60.f;
	SetActorLocation(Mk::G(X, 0, Z));
}

void AFSTruck::Tick(float Dt)
{
	Super::Tick(Dt);
	float Speed = 0.f;
	if (Stage == 0)
	{
		Speed = FMath::Clamp((DockX - X) * 0.8f, 1.5f, 12.f);
		X += Speed * Dt;
		if (X >= DockX - 0.02f) { X = DockX; Stage = 1; WaitT = 2.5f; Speed = 0.f; }
	}
	else if (Stage == 1)
	{
		WaitT -= Dt;
		if (WaitT <= 0.f)
		{
			if (OnUnloaded) OnUnloaded();
			OnUnloaded = nullptr;
			Stage = 2;
		}
	}
	else
	{
		Speed = FMath::Min(12.f, 1.5f + (X - DockX) * 0.8f);
		X += Speed * Dt;
		if (X > 70.f) { Destroy(); return; }
	}
	SetActorLocation(Mk::G(X, 0, Z));
	for (USceneComponent* W : Wheels) W->AddLocalRotation(FRotator(0.f, 0.f, -Speed * Dt / 0.45f * 57.3f));
}
