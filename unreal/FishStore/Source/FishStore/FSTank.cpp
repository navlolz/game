#include "FSTank.h"
#include "FSCatalog.h"
#include "FSGame.h"
#include "FSMk.h"
#include "FSStore.h"
#include "FSPlayer.h"
#include "FSBox.h"
#include "FSHUD.h"
#include "Components/StaticMeshComponent.h"
#include "Components/TextRenderComponent.h"
#include "Components/PointLightComponent.h"
#include "Materials/MaterialInstanceDynamic.h"

namespace
{
	const FFSCatalog& Cat() { return FFSCatalog::Get(); }
	const FLinearColor Warn(1, 0.6f, 0.4f);
}

AFSTank::AFSTank()
{
	PrimaryActorTick.bCanEverTick = true;
}

UFSGame* AFSTank::Game() const { return UFSGame::Get(this); }

void AFSTank::Setup(AFSStore* InStore, TSharedPtr<FFSFixtureData> InData)
{
	Store = InStore;
	FData = InData;
	Spec = Cat().Fixtures.Find(FData->Type);
	if (Spec) { W = Spec->W; D = Spec->D; H = Spec->H; }
	WaterH = H - 0.05f;
	Build();
	RebuildContents();
	RefreshEquipment();
	RefreshVisuals();
}

bool AFSTank::IsSalt() const { return Spec && Spec->Water == TEXT("salt"); }

// ------------------------------------------------------------------ build
void AFSTank::Build()
{
	USceneComponent* R = GetRootComponent();
	const FLinearColor Wood = Mk::S(0.16f, 0.12f, 0.1f);
	// cabinet stand with doors and a toe kick
	Mk::Box(this, R, FVector(W + 0.06f, STAND_H, D + 0.06f), Mk::Mat(Wood, 0.55f), FVector(0, STAND_H * 0.5f, 0));
	Mk::Box(this, R, FVector(W - 0.02f, STAND_H - 0.14f, 0.01f), Mk::Mat(Mk::S(0.2f, 0.15f, 0.12f), 0.5f), FVector(0, STAND_H * 0.5f + 0.02f, D * 0.5f + 0.031f));
	Mk::Box(this, R, FVector(0.008f, STAND_H - 0.16f, 0.012f), Mk::S(0.08f, 0.06f, 0.05f), FVector(0, STAND_H * 0.5f + 0.02f, D * 0.5f + 0.036f));
	for (int32 S = -1; S <= 1; S += 2)
		Mk::Box(this, R, FVector(0.012f, 0.08f, 0.015f), Mk::Mat(Mk::S(0.7f, 0.7f, 0.72f), 0.3f, 0.8f), FVector(S * 0.04f, STAND_H * 0.55f, D * 0.5f + 0.04f));
	// black silicone frame on the glass edges
	const FLinearColor Frame = Mk::S(0.05f, 0.05f, 0.06f);
	const float T = 0.012f;
	for (int32 SY = 0; SY <= 1; ++SY)
	{
		const float Y = STAND_H + SY * H;
		Mk::Box(this, R, FVector(W + T, T * 1.5f, T), Frame, FVector(0, Y, D * 0.5f));
		Mk::Box(this, R, FVector(W + T, T * 1.5f, T), Frame, FVector(0, Y, -D * 0.5f));
		Mk::Box(this, R, FVector(T, T * 1.5f, D + T), Frame, FVector(W * 0.5f, Y, 0));
		Mk::Box(this, R, FVector(T, T * 1.5f, D + T), Frame, FVector(-W * 0.5f, Y, 0));
	}
	for (int32 SX = -1; SX <= 1; SX += 2)
		for (int32 SZ = -1; SZ <= 1; SZ += 2)
			Mk::Box(this, R, FVector(T, H, T), Frame, FVector(SX * W * 0.5f, STAND_H + H * 0.5f, SZ * D * 0.5f));
	// dark background on the back glass so the fish stand out
	Mk::Box(this, R, FVector(W - 0.01f, H - 0.01f, 0.004f), Mk::Mat(IsSalt() ? Mk::S(0.02f, 0.06f, 0.16f) : Mk::S(0.03f, 0.08f, 0.06f), 0.9f),
		FVector(0, STAND_H + H * 0.5f, -D * 0.5f + 0.003f));
	// glass (the front pane shows algae) and the water volume
	GlassMat = Mk::ClearUnique(this, FLinearColor(0.85f, 0.95f, 1.f, 0.06f));
	FrontGlass = Mk::Box(this, R, FVector(W, H, 0.006f), GlassMat, FVector(0, STAND_H + H * 0.5f, D * 0.5f));
	WaterMat = Mk::ClearUnique(this, FLinearColor(0.6f, 0.85f, 1.f, 0.12f));
	WaterMesh = Mk::Box(this, R, FVector(W - 0.012f, WaterH, D - 0.012f), WaterMat, FVector(0, STAND_H + WaterH * 0.5f, 0));
	// substrate
	SubstrateMesh = Mk::Box(this, R, FVector(W - 0.012f, 0.05f, D - 0.012f), FLinearColor::Gray, FVector(0, STAND_H + 0.025f, 0));
	// hood with the light strip underneath
	Mk::Box(this, R, FVector(W + 0.03f, 0.05f, D + 0.03f), Mk::Mat(Mk::S(0.08f, 0.08f, 0.09f), 0.4f), FVector(0, STAND_H + H + 0.03f, 0));
	LightStrip = Mk::Box(this, R, FVector(W * 0.85f, 0.008f, 0.05f), FLinearColor::White, FVector(0, STAND_H + H + 0.002f, 0));
	TankLight = NewObject<UPointLightComponent>(this);
	TankLight->SetupAttachment(R);
	TankLight->SetRelativeLocation(Mk::G(0, STAND_H + H - 0.03f, 0));
	TankLight->SetAttenuationRadius(FMath::Max(W, 0.8f) * 120.f);
	TankLight->SetCastShadows(false);
	TankLight->SetIntensityUnits(ELightUnits::Candelas);
	TankLight->SetSourceRadius(W * 30.f);
	TankLight->RegisterComponent();
	AddInstanceComponent(TankLight);

	WaterRoot = Mk::Node(this, R, FVector(0, STAND_H, 0));
	PlantRoot = Mk::Node(this, WaterRoot);
	DecorRoot = Mk::Node(this, WaterRoot);
	EquipRoot = Mk::Node(this, R);
	EggRoot = Mk::Node(this, WaterRoot);
	FishRoot = Mk::Node(this, WaterRoot);

	InfoLabel = Mk::Label(this, R, Spec ? Spec->Name : TEXT("Tank"), 0.05f, FVector(0, STAND_H + H + 0.16f, D * 0.5f), FLinearColor(0.7f, 0.9f, 1.f));
	WarnLabel = Mk::Label(this, R, TEXT(""), 0.045f, FVector(0, STAND_H + H + 0.1f, D * 0.5f), FLinearColor(1.f, 0.35f, 0.3f));
	Mk::Collider(this, R, FVector(W + 0.06f, STAND_H + H + 0.06f, D + 0.06f), FVector(0, (STAND_H + H + 0.06f) * 0.5f, 0));
}

void AFSTank::RefreshEquipment()
{
	Mk::ClearChildren(EquipRoot);
	const FFSTankData& T = TD();
	const float Top = STAND_H + H;
	if (T.Filter >= 1)
	{
		// hang-on-back filter (bigger with better tiers), canister for tier 3
		const float S = 0.08f + 0.03f * T.Filter;
		Mk::Box(this, EquipRoot, FVector(S * 1.4f, S * 1.3f, 0.07f), Mk::S(0.12f, 0.12f, 0.13f), FVector(W * 0.3f, Top - S * 0.4f, -D * 0.5f - 0.04f));
		Mk::Box(this, EquipRoot, FVector(S * 0.9f, 0.012f, 0.06f), Mk::S(0.2f, 0.2f, 0.22f), FVector(W * 0.3f, Top - 0.02f, -D * 0.5f + 0.02f));
		if (T.Filter >= 3)
			Mk::Cyl(this, EquipRoot, 0.09f, 0.35f, Mk::Mat(Mk::S(0.15f, 0.15f, 0.17f), 0.4f), FVector(W * 0.5f + 0.15f, 0.2f, -D * 0.25f));
	}
	if (T.bHeater)
		Mk::Cyl(this, EquipRoot, 0.012f, H * 0.6f, Mk::Mat(Mk::S(0.45f, 0.5f, 0.55f), 0.2f, 0.3f),
			FVector(-W * 0.5f + 0.04f, STAND_H + 0.06f + H * 0.3f, -D * 0.5f + 0.03f));
	if (T.bAir)
		Mk::Box(this, EquipRoot, FVector(0.06f, 0.012f, 0.03f), Mk::S(0.25f, 0.25f, 0.28f), FVector(-W * 0.2f, STAND_H + 0.06f, -D * 0.5f + 0.04f));
	if (T.bCO2)
		Mk::Cyl(this, EquipRoot, 0.035f, 0.32f, Mk::Mat(Mk::S(0.1f, 0.1f, 0.1f), 0.4f, 0.6f), FVector(-W * 0.5f - 0.08f, 0.16f, -D * 0.3f));
	if (T.bThermo)
		Mk::Box(this, EquipRoot, FVector(0.02f, 0.1f, 0.004f), Mk::S(0.9f, 0.9f, 0.85f), FVector(W * 0.5f - 0.05f, STAND_H + H * 0.6f, D * 0.5f - 0.004f));
	if (T.bSkimmer)
		Mk::Cyl(this, EquipRoot, 0.04f, 0.3f, Mk::Mat(Mk::S(0.85f, 0.88f, 0.9f), 0.3f), FVector(W * 0.5f - 0.06f, STAND_H + 0.25f, -D * 0.5f + 0.05f));
	if (T.bWave)
		Mk::Sphere(this, EquipRoot, 0.03f, Mk::Mat(Mk::S(0.1f, 0.1f, 0.12f)), FVector(-W * 0.5f + 0.03f, STAND_H + H * 0.6f, 0), FVector(0.6f, 1, 1));
}

void AFSTank::BuildPlant(const FFSPlantData& P)
{
	const FFSPlant* Def = Cat().Plants.Find(P.Id);
	if (!Def) return;
	USceneComponent* N = Mk::Node(this, PlantRoot, FVector(P.X, 0.05f, P.Z), FMath::FRand() * PI);
	const float G = FMath::Clamp(P.Growth, 0.15f, 1.f);
	const float Hh = Def->Height * G;
	FLinearColor C = Def->Color;
	if (Def->Kind == TEXT("coral"))
	{
		C = FMath::Lerp(C, FLinearColor(0.95f, 0.95f, 0.92f), FMath::Clamp(P.Bleach / 100.f, 0.f, 1.f));
		UMaterialInterface* M = Mk::Mat(C, 0.5f, 0.f, P.Bleach < 50.f ? 0.4f : 0.f);
		const int32 Blobs = 3 + (int32)(G * 4);
		for (int32 I = 0; I < Blobs; ++I)
		{
			const float A = I * 2.4f, Rr = 0.015f + 0.02f * G * (I % 3) / 2.f;
			Mk::Sphere(this, N, 0.012f + 0.018f * G, M, FVector(FMath::Cos(A) * Rr, 0.01f + I * Hh / Blobs * 0.7f, FMath::Sin(A) * Rr), FVector(1, 1.3f, 1));
		}
		return;
	}
	UMaterialInterface* M = Mk::Mat(C, 0.6f);
	UMaterialInterface* M2 = Mk::Mat(C * 0.75f, 0.6f);
	if (Def->Kind == TEXT("ball") || Def->Kind == TEXT("moss"))
	{
		Mk::Sphere(this, N, 0.02f + 0.03f * G, M, FVector(0, 0.02f, 0), FVector(1.2f, 0.7f, 1.2f));
		return;
	}
	const int32 Leaves = Def->Kind == TEXT("grass") ? 9 : (Def->Kind == TEXT("stem") ? 4 : 6);
	for (int32 I = 0; I < Leaves; ++I)
	{
		const float A = I * (2.f * PI / Leaves) + FMath::FRandRange(-0.3f, 0.3f);
		const float LH = Hh * FMath::FRandRange(0.7f, 1.1f);
		USceneComponent* Leaf = Mk::Node(this, N, FVector(FMath::Cos(A) * 0.008f, 0, FMath::Sin(A) * 0.008f), A);
		Leaf->SetRelativeRotation(Leaf->GetRelativeRotation() + FRotator(0, 0, FMath::FRandRange(8.f, 22.f)));
		float LW = 0.012f;
		if (Def->Kind == TEXT("sword") || Def->Kind == TEXT("broad")) LW = 0.03f;
		else if (Def->Kind == TEXT("fern")) LW = 0.02f;
		else if (Def->Kind == TEXT("grass")) LW = 0.005f;
		Mk::Box(this, Leaf, FVector(0.002f, LH, LW), (I % 2) ? M : M2, FVector(0, LH * 0.5f, 0));
	}
	if (Def->Kind == TEXT("stem"))
		Mk::Cyl(this, N, 0.003f, Hh, M2, FVector(0, Hh * 0.5f, 0));
}

void AFSTank::BuildDecor(const FFSDecorData& Dd)
{
	const FFSDecor* Def = Cat().Decor.Find(Dd.Id);
	if (!Def) return;
	USceneComponent* N = Mk::Node(this, DecorRoot, FVector(Dd.X, 0.05f, Dd.Z), Dd.Rot);
	const float S = Def->Size;
	UMaterialInterface* M = Mk::Mat(Def->Color, 0.7f);
	UMaterialInterface* Dark = Mk::Mat(Mk::S(0.03f, 0.03f, 0.03f), 0.9f);
	const FString& K = Def->Kind;
	if (K == TEXT("skull"))
	{
		Mk::Sphere(this, N, S * 0.5f, M, FVector(0, S * 0.5f, 0), FVector(1.1f, 0.95f, 1));
		Mk::Box(this, N, FVector(S * 0.6f, S * 0.25f, S * 0.5f), M, FVector(0, S * 0.12f, S * 0.15f));
		for (int32 E = -1; E <= 1; E += 2) Mk::Sphere(this, N, S * 0.13f, Dark, FVector(E * S * 0.2f, S * 0.55f, S * 0.42f));
	}
	else if (K == TEXT("castle") || K == TEXT("ruins"))
	{
		Mk::Box(this, N, FVector(S, S * 0.8f, S * 0.7f), M, FVector(0, S * 0.4f, 0));
		for (int32 E = -1; E <= 1; E += 2) Mk::Cyl(this, N, S * 0.16f, S * 1.2f, M, FVector(E * S * 0.45f, S * 0.6f, 0));
		Mk::Box(this, N, FVector(S * 0.25f, S * 0.35f, 0.01f), Dark, FVector(0, S * 0.18f, S * 0.35f));
	}
	else if (K == TEXT("cave") || K == TEXT("rocks") || K == TEXT("volcano"))
	{
		for (int32 I = 0; I < 4; ++I)
			Mk::Sphere(this, N, S * (0.35f - I * 0.05f), M, FVector((I - 1.5f) * S * 0.28f, S * 0.2f + (I % 2) * S * 0.12f, (I % 2) * S * 0.1f), FVector(1, 0.75f, 0.9f));
		if (K == TEXT("volcano")) Mk::Cone(this, N, S * 0.45f, S * 0.8f, M, FVector(0, S * 0.4f, 0));
		if (K == TEXT("cave")) Mk::Sphere(this, N, S * 0.15f, Dark, FVector(0, S * 0.12f, S * 0.3f), FVector(1, 0.8f, 0.3f));
	}
	else if (K == TEXT("driftwood") || K == TEXT("log"))
	{
		USceneComponent* Trunk = Mk::Node(this, N, FVector(0, S * 0.2f, 0));
		Trunk->SetRelativeRotation(FRotator(15.f, 0, 90.f));
		Mk::Cyl(this, Trunk, S * 0.14f, S * 1.6f, M, FVector::ZeroVector);
		if (K == TEXT("log")) Mk::Sphere(this, N, S * 0.1f, Dark, FVector(S * 0.8f, S * 0.2f, 0), FVector(0.2f, 1, 1));
		else Mk::Cyl(this, N, S * 0.06f, S * 0.7f, M, FVector(S * 0.3f, S * 0.45f, 0));
	}
	else if (K == TEXT("ship"))
	{
		Mk::Box(this, N, FVector(S * 1.4f, S * 0.45f, S * 0.5f), M, FVector(0, S * 0.22f, 0));
		Mk::Cyl(this, N, 0.006f, S * 1.1f, Mk::Mat(Mk::S(0.3f, 0.2f, 0.12f)), FVector(0, S * 0.8f, 0));
	}
	else if (K == TEXT("hut"))
	{
		Mk::Cyl(this, N, S * 0.4f, S * 0.6f, M, FVector(0, S * 0.3f, 0));
		Mk::Cone(this, N, S * 0.5f, S * 0.45f, Mk::Mat(Mk::S(0.6f, 0.45f, 0.2f)), FVector(0, S * 0.8f, 0));
		Mk::Box(this, N, FVector(S * 0.25f, S * 0.3f, 0.01f), Dark, FVector(0, S * 0.15f, S * 0.4f));
	}
	else if (K == TEXT("chest"))
	{
		Mk::Box(this, N, FVector(S, S * 0.6f, S * 0.6f), M, FVector(0, S * 0.3f, 0));
		Mk::Box(this, N, FVector(S * 1.02f, S * 0.08f, S * 0.62f), Mk::Mat(Mk::S(0.85f, 0.7f, 0.2f), 0.3f, 0.8f), FVector(0, S * 0.45f, 0));
	}
	else if (K == TEXT("diver"))
	{
		Mk::Cyl(this, N, S * 0.15f, S * 0.6f, M, FVector(0, S * 0.3f, 0));
		Mk::Sphere(this, N, S * 0.2f, Mk::Mat(Mk::S(0.8f, 0.6f, 0.2f), 0.3f, 0.8f), FVector(0, S * 0.75f, 0));
	}
	else
	{
		Mk::Box(this, N, FVector(S, S * 0.7f, S * 0.7f), M, FVector(0, S * 0.35f, 0));
	}
}

void AFSTank::RebuildEggs()
{
	Mk::ClearChildren(EggRoot);
	UMaterialInterface* M = Mk::Mat(Mk::S(0.95f, 0.9f, 0.7f), 0.3f);
	for (const FFSEggData& E : TD().Eggs)
		for (int32 I = 0; I < FMath::Min(E.N, 12); ++I)
			Mk::Sphere(this, EggRoot, 0.003f, M, E.P + FVector((I % 4) * 0.006f, (I / 4) * 0.006f, 0));
}

void AFSTank::RebuildContents()
{
	Mk::ClearChildren(PlantRoot);
	Mk::ClearChildren(DecorRoot);
	for (const FFSPlantData& P : TD().Plants) BuildPlant(P);
	for (const FFSDecorData& Dd : TD().Decor) BuildDecor(Dd);
	RebuildEggs();
	SyncFishVis();
}

void AFSTank::RefreshVisuals()
{
	const FFSTankData& T = TD();
	UFSGame* G = Game();
	const bool bPower = G && !G->bPowerOut;
	const float Dirt = FMath::Clamp(T.Dirt / 100.f, 0.f, 1.f);
	if (WaterMat)
	{
		const FLinearColor Clean = IsSalt() ? FLinearColor(0.45f, 0.75f, 1.f) : FLinearColor(0.6f, 0.85f, 1.f);
		const FLinearColor Murky(0.35f, 0.4f, 0.18f);
		WaterMat->SetVectorParameterValue(TEXT("Color"), FMath::Lerp(Clean, Murky, Dirt));
		WaterMat->SetScalarParameterValue(TEXT("Opacity"), 0.08f + Dirt * 0.4f);
	}
	if (GlassMat)
	{
		const float A = FMath::Clamp(T.Algae / 100.f, 0.f, 1.f);
		GlassMat->SetVectorParameterValue(TEXT("Color"), FMath::Lerp(FLinearColor(0.85f, 0.95f, 1.f), FLinearColor(0.15f, 0.45f, 0.1f), A));
		GlassMat->SetScalarParameterValue(TEXT("Opacity"), 0.05f + A * 0.55f);
	}
	if (SubstrateMesh)
	{
		const FLinearColor* SC = Cat().SubstrateColors.Find(T.Substrate);
		FLinearColor C = SC ? *SC : FLinearColor(0.4f, 0.3f, 0.2f);
		C = FMath::Lerp(C, FLinearColor(0.12f, 0.1f, 0.05f), Dirt * 0.5f);
		SubstrateMesh->SetMaterial(0, Mk::Mat(C, 0.9f));
	}
	const FFSLightTier& L = Cat().Light(T.Light);
	if (LightStrip) LightStrip->SetMaterial(0, Mk::Mat(L.Color, 0.4f, 0.f, bPower ? 4.f * FMath::Max(L.Energy, 0.05f) : 0.f));
	if (TankLight)
	{
		TankLight->SetLightColor(L.Color);
		TankLight->SetIntensity(bPower ? 25.f * L.Energy : 0.f);
	}
	LabelT = 0;   // refresh the labels on the next tick
}

// ------------------------------------------------------------------ queries
float AFSTank::Bioload() const
{
	float S = 0;
	for (const FFSFishData& F : TD().Fish)
		if (!F.bDead) if (const FFSFish* Def = Cat().Fish.Find(F.Sp)) S += Def->Size * (F.IsFry() ? 0.3f : 1.f);
	return S;
}

float AFSTank::GrownBioload() const
{
	float S = 0;
	for (const FFSFishData& F : TD().Fish)
		if (!F.bDead) if (const FFSFish* Def = Cat().Fish.Find(F.Sp)) S += Def->Size;
	return S;
}

int32 AFSTank::LivingCount() const { int32 N = 0; for (const FFSFishData& F : TD().Fish) if (!F.bDead) ++N; return N; }
int32 AFSTank::DeadCount() const { int32 N = 0; for (const FFSFishData& F : TD().Fish) if (F.bDead) ++N; return N; }
int32 AFSTank::SickCount() const { int32 N = 0; for (const FFSFishData& F : TD().Fish) if (F.bSick && !F.bDead) ++N; return N; }

int32 AFSTank::CoralCount() const
{
	int32 N = 0;
	for (const FFSPlantData& P : TD().Plants)
		if (const FFSPlant* Def = Cat().Plants.Find(P.Id)) if (Def->Kind == TEXT("coral")) ++N;
	return N;
}

bool AFSTank::ReefLit() const
{
	const UFSGame* G = Game();
	return Cat().ReefLights.Contains(TD().Light) && G && !G->bPowerOut;
}

float AFSTank::AvgHunger() const
{
	float S = 0;
	int32 N = 0;
	for (const FFSFishData& F : TD().Fish) if (!F.bDead) { S += F.Hunger; ++N; }
	return N ? S / N : 0.f;
}

float AFSTank::Quality() const
{
	const FFSTankData& T = TD();
	float Q = 100.f - T.Dirt * 0.9f - T.Algae * 0.25f;
	if (!T.bHeater) Q -= 8.f;
	if (T.bAir) Q += 4.f;
	return FMath::Clamp(Q, 0.f, 100.f);
}

TMap<FString, int32> AFSTank::SpeciesCounts(bool bHealthyOnly) const
{
	TMap<FString, int32> Out;
	for (const FFSFishData& F : TD().Fish)
	{
		if (F.bDead || (bHealthyOnly && F.bSick) || F.IsFry()) continue;
		Out.FindOrAdd(F.Sp)++;
	}
	return Out;
}

TMap<FString, int32> AFSTank::FryCounts() const
{
	TMap<FString, int32> Out;
	for (const FFSFishData& F : TD().Fish) if (!F.bDead && F.IsFry()) Out.FindOrAdd(F.Sp)++;
	return Out;
}

FString AFSTank::CanAddFish(const FString& Sp) const
{
	const FFSFish* F = Cat().Fish.Find(Sp);
	if (!F || !Spec) return TEXT("Unknown fish.");
	if (F->Water != Spec->Water)
		return FString::Printf(TEXT("%s needs a %s tank!"), *F->Name, F->Water == TEXT("salt") ? TEXT("saltwater") : TEXT("freshwater"));
	if (F->bShark && !Spec->bShark) return FString::Printf(TEXT("%s needs the big 300 Gallon Shark Tank!"), *F->Name);
	if (F->bJelly && !Spec->bJelly) return TEXT("Jellyfish need a Jellyfish Tank - normal filters would suck them in!");
	if (Spec->bJelly && !F->bJelly) return TEXT("Only jellyfish can live in the Jellyfish Tank.");
	if (W < F->MinW - 0.001f) return FString::Printf(TEXT("%s needs a bigger tank (90 gallons or more)."), *F->Name);
	if (Bioload() + F->Size > Spec->Cap * 1.5f) return TEXT("This tank is way too crowded!");
	return FString();
}

bool AFSTank::AddFish(const FString& Sp)
{
	const FString Err = CanAddFish(Sp);
	UFSGame* G = Game();
	if (!Err.IsEmpty())
	{
		G->Notify(Err, FLinearColor(1, 0.5f, 0.4f));
		return false;
	}
	FFSFishData F = G->NewFish(Sp);
	F.Hunger = 30.f;
	TD().Fish.Add(F);
	SyncFishVis();
	if (FishVis.Num() > 0) FishVis.Last().Pos = FVector(FMath::FRandRange(-0.05f, 0.05f), WaterH - 0.03f, D * 0.3f);
	if (Bioload() > Spec->Cap) G->Notify(TEXT("Tank is overstocked - fish will get stressed!"), FLinearColor(1, 0.7f, 0.3f));
	RefreshVisuals();
	return true;
}

int32 AFSTank::TakeFish(const FString& Sp, int32 N)
{
	int32 Taken = 0;
	for (int32 I = TD().Fish.Num() - 1; I >= 0 && Taken < N; --I)
	{
		const FFSFishData& F = TD().Fish[I];
		if (F.Sp == Sp && !F.bDead && !F.bSick && !F.IsFry())
		{
			RemoveFishIndex(I);
			++Taken;
		}
	}
	if (Taken > 0) RefreshVisuals();
	return Taken;
}

void AFSTank::RemoveFishIndex(int32 I)
{
	const int32 Uid = TD().Fish[I].Uid;
	TD().Fish.RemoveAt(I);
	for (int32 K = 0; K < FishVis.Num(); ++K)
		if (FishVis[K].Uid == Uid)
		{
			Mk::ClearChildren(FishVis[K].Node);
			FishVis[K].Node->DestroyComponent();
			FishVis.RemoveAt(K);
			break;
		}
}

int32 AFSTank::RemoveDead()
{
	int32 N = 0;
	for (int32 I = TD().Fish.Num() - 1; I >= 0; --I)
		if (TD().Fish[I].bDead) { RemoveFishIndex(I); ++N; }
	RefreshVisuals();
	return N;
}

FVector2D AFSTank::FreeSpot(float Radius, bool bPreferBack) const
{
	FVector2D Best(0, 0);
	float BestD = -1;
	for (int32 I = 0; I < 24; ++I)
	{
		const float X = FMath::FRandRange(-W * 0.5f + Radius + 0.02f, W * 0.5f - Radius - 0.02f);
		const float Z = FMath::FRandRange(-D * 0.5f + Radius * 0.6f + 0.02f, bPreferBack ? 0.f : D * 0.25f);
		float MD = 10;
		for (const FFSDecorData& Dd : TD().Decor)
			if (const FFSDecor* Def = Cat().Decor.Find(Dd.Id))
				MD = FMath::Min(MD, (float)FVector2D::Distance(FVector2D(X, Z), FVector2D(Dd.X, Dd.Z)) - Def->Size * 0.6f);
		for (const FFSPlantData& P : TD().Plants)
			MD = FMath::Min(MD, (float)FVector2D::Distance(FVector2D(X, Z), FVector2D(P.X, P.Z)) - 0.04f);
		if (MD > BestD) { BestD = MD; Best = FVector2D(X, Z); }
	}
	return Best;
}

bool AFSTank::AddPlant(const FString& Id)
{
	UFSGame* G = Game();
	const FFSPlant* Def = Cat().Plants.Find(Id);
	if (!Def) return false;
	if (TD().Plants.Num() >= MaxItems()) { G->Notify(TEXT("No room left in this tank."), Warn); return false; }
	if (Def->bSalt != IsSalt())
	{
		G->Notify(FString::Printf(TEXT("%s can't live in %s water."), *Def->Name, IsSalt() ? TEXT("salt") : TEXT("fresh")), Warn);
		return false;
	}
	const FVector2D S = FreeSpot(0.04f, true);
	FFSPlantData P;
	P.Id = Id; P.X = S.X; P.Z = S.Y; P.Growth = 0.3f;
	TD().Plants.Add(P);
	BuildPlant(P);
	G->Track(TEXT("plants_planted"));
	if (Def->Kind == TEXT("coral") && !Cat().ReefLights.Contains(TD().Light))
		G->Notify(TEXT("Corals need a reef light (Reef LED, Actinic or Pro Reef) or they'll bleach!"), FLinearColor(1, 0.75f, 0.4f));
	RefreshVisuals();
	return true;
}

bool AFSTank::AddDecor(const FString& Id)
{
	UFSGame* G = Game();
	const FFSDecor* Def = Cat().Decor.Find(Id);
	if (!Def) return false;
	if (TD().Decor.Num() >= MaxDecor()) { G->Notify(TEXT("No room left in this tank."), Warn); return false; }
	if (Def->Size > W * 0.45f) { G->Notify(TEXT("That decoration is too big for this tank."), Warn); return false; }
	const FVector2D S = FreeSpot(Def->Size * 0.6f, false);
	FFSDecorData Dd;
	Dd.Id = Id; Dd.X = S.X; Dd.Z = S.Y; Dd.Rot = FMath::FRandRange(-0.5f, 0.5f);
	TD().Decor.Add(Dd);
	BuildDecor(Dd);
	G->Track(TEXT("decor_placed"));
	RefreshVisuals();
	return true;
}

FString AFSTank::RemoveLastItem()
{
	UFSGame* G = Game();
	FString Name;
	if (TD().Decor.Num() > 0)
	{
		const FFSDecorData Dd = TD().Decor.Pop();
		G->Backstock.FindOrAdd(TEXT("decor_") + Dd.Id)++;
		if (const FFSDecor* Def = Cat().Decor.Find(Dd.Id)) Name = Def->Name;
	}
	else if (TD().Plants.Num() > 0)
	{
		const FFSPlantData P = TD().Plants.Pop();
		G->Backstock.FindOrAdd(TEXT("plant_") + P.Id)++;
		if (const FFSPlant* Def = Cat().Plants.Find(P.Id)) Name = Def->Name;
	}
	if (!Name.IsEmpty()) RebuildContents();
	return Name;
}

// ------------------------------------------------------------------ care actions
void AFSTank::Feed(const FString& Pid)
{
	UFSGame* G = Game();
	// part of the meal counts straight away (so feeding also works when nobody watches),
	// the rest comes from the flakes each fish actually catches
	const bool bChunky = Pid == TEXT("shark_food");
	bool bSnub = false;
	for (FFSFishData& F : TD().Fish)
	{
		if (F.bDead) continue;
		const FFSFish* Def = Cat().Fish.Find(F.Sp);
		if (Def && Def->bShark && !Pid.IsEmpty() && !bChunky)
		{
			F.Hunger = FMath::Max(0.f, F.Hunger - 12.f);   // flakes barely count for a shark
			bSnub = true;
		}
		else F.Hunger = FMath::Max(0.f, F.Hunger - (bChunky ? 60.f : 40.f));
	}
	if (bSnub) G->Notify(TEXT("Sharks barely notice flakes - feed them Shark Food."), FLinearColor(1, 0.8f, 0.4f));
	TD().Fed += 1.f;
	const float CX = FMath::FRandRange(-W * 0.2f, W * 0.2f), CZ = FMath::FRandRange(-D * 0.15f, D * 0.15f);
	const int32 N = FMath::Clamp(LivingCount() * 4, 8, 40);
	for (int32 I = 0; I < N; ++I)
		DropFlake(FVector(FMath::Clamp(CX + FMath::FRandRange(-0.08f, 0.08f), -W * 0.45f, W * 0.45f), WaterH - 0.004f,
			FMath::Clamp(CZ + FMath::FRandRange(-0.06f, 0.06f), -D * 0.4f, D * 0.4f)), bChunky);
	RefreshVisuals();
}

void AFSTank::DropFlake(const FVector& At, bool bChunky)
{
	static const FLinearColor Cols[] = {Mk::S(0.85f, 0.3f, 0.15f), Mk::S(0.93f, 0.55f, 0.18f), Mk::S(0.85f, 0.7f, 0.35f),
		Mk::S(0.45f, 0.6f, 0.22f), Mk::S(0.72f, 0.45f, 0.28f), Mk::S(0.95f, 0.78f, 0.3f)};
	FFood F;
	F.Pos = At;
	F.Life = FMath::FRandRange(55.f, 70.f);
	F.Float = FMath::FRandRange(0.3f, 3.5f);
	F.Sink = bChunky ? FMath::FRandRange(0.04f, 0.06f) : FMath::FRandRange(0.012f, 0.024f);
	const FVector Size = bChunky ? FVector(0.014f, 0.008f, 0.012f) : FVector(0.009f, 0.0015f, 0.008f);
	F.Mesh = Mk::Box(this, WaterRoot, Size, bChunky ? Mk::S(0.85f, 0.6f, 0.6f) : Cols[FMath::RandRange(0, 5)], At);
	F.Mesh->SetRelativeRotation(FRotator(FMath::FRandRange(-20.f, 20.f), FMath::FRandRange(0.f, 360.f), FMath::FRandRange(-20.f, 20.f)));
	Food.Add(F);
}

void AFSTank::Scrub()
{
	TD().Algae *= 0.1f;
	Game()->Track(TEXT("cleanings"));
	RefreshVisuals();
}

bool AFSTank::WaterChange()
{
	UFSGame* G = Game();
	if (G->bWaterOff)
	{
		G->Notify(TEXT("Water is shut off! Pay the water bill."), FLinearColor(1, 0.4f, 0.4f));
		return false;
	}
	TD().Dirt *= 0.3f;
	TD().Algae *= 0.85f;
	G->Today.WaterChanges++;
	G->Track(TEXT("cleanings"));
	RefreshVisuals();
	return true;
}

FString AFSTank::Install(const FString& Pid)
{
	const FFSProduct* P = Cat().Products.Find(Pid);
	if (!P) return TEXT("Can't install that.");
	FFSTankData& T = TD();
	const FString& K = P->Install;
	if (K == TEXT("filter")) { if (T.Filter >= P->Tier) return TEXT("This tank already has an equal or better filter."); T.Filter = P->Tier; }
	else if (K == TEXT("light")) { if (T.Light == P->Tier) return TEXT("That light is already installed."); T.Light = P->Tier; }
	else if (K == TEXT("heater")) { if (T.bHeater) return TEXT("This tank already has a heater."); T.bHeater = true; }
	else if (K == TEXT("thermo")) { if (T.bThermo) return TEXT("This tank already has a thermometer."); T.bThermo = true; }
	else if (K == TEXT("air")) { if (T.bAir) return TEXT("This tank already has an air pump."); T.bAir = true; }
	else if (K == TEXT("co2")) { if (T.bCO2) return TEXT("This tank already has CO2."); T.bCO2 = true; }
	else if (K == TEXT("substrate"))
	{
		if (T.Substrate == Pid) return TEXT("That substrate is already in the tank.");
		if (P->bSalt != IsSalt()) return TEXT("That substrate isn't right for this water type.");
		T.Substrate = Pid;
	}
	else if (K == TEXT("medicine")) { if (SickCount() == 0) return TEXT("No sick fish in this tank."); T.Medicated = 24.f; }
	else if (K == TEXT("bacteria")) T.Dirt = FMath::Max(0.f, T.Dirt - 20.f);
	else if (K == TEXT("conditioner")) T.Dirt = FMath::Max(0.f, T.Dirt - 8.f);
	else if (K == TEXT("fertilizer")) T.Fert = 48.f;
	else if (K == TEXT("skimmer"))
	{
		if (!IsSalt()) return TEXT("Protein skimmers are for saltwater tanks.");
		if (T.bSkimmer) return TEXT("This tank already has a protein skimmer.");
		T.bSkimmer = true;
	}
	else if (K == TEXT("wave"))
	{
		if (!IsSalt()) return TEXT("Wavemakers are for saltwater tanks.");
		if (T.bWave) return TEXT("This tank already has a wavemaker.");
		T.bWave = true;
	}
	else if (K == TEXT("coral_food")) { if (CoralCount() == 0) return TEXT("There are no corals in this tank to feed."); T.CoralFed = 48.f; }
	else if (K == TEXT("supplement")) { if (!IsSalt()) return TEXT("Reef supplements are for saltwater tanks."); T.Supp = 72.f; }
	else return TEXT("Can't install that.");
	RefreshVisuals();
	RefreshEquipment();
	return FString();
}

// ------------------------------------------------------------------ simulation
void AFSTank::Sim(float Hours, bool bNight)
{
	if (Hours <= 0.f || !Spec) return;
	UFSGame* G = Game();
	FFSTankData& T = TD();
	const float Bio = Bioload() / (float)Spec->Cap;
	static const float FiltMults[] = {1.6f, 1.0f, 0.7f, 0.5f};
	float Filt = FiltMults[FMath::Clamp(T.Filter, 0, 3)];
	if (G->UpgradeLevel(TEXT("better_filtration")) > 0) Filt *= 0.75f;
	if (G->bPowerOut) Filt *= 2.f;
	float DirtRate = (0.4f + 2.6f * Bio + 3.f * DeadCount()) * Filt;
	if (T.bSkimmer && !G->bPowerOut) DirtRate *= 0.6f;
	if (bNight) DirtRate *= 0.4f;
	T.Dirt = FMath::Clamp(T.Dirt + DirtRate * Hours, 0.f, 100.f);
	float LightG = Cat().Light(T.Light).Growth;
	if (bNight || G->bPowerOut) LightG = 0.15f;
	float Eaters = 0;
	for (const FFSFishData& F : T.Fish) if (!F.bDead) if (const FFSFish* Def = Cat().Fish.Find(F.Sp)) Eaters += Def->Algae;
	float AlgaeRate = (1.f * LightG + T.Dirt * 0.02f) * FMath::Max(0.25f, 1.f - T.Plants.Num() * 0.07f) * FMath::Max(0.2f, 1.f - Eaters);
	if (G->UpgradeLevel(TEXT("uv_sterilizers")) > 0) AlgaeRate *= 0.7f;
	T.Algae = FMath::Clamp(T.Algae + AlgaeRate * Hours, 0.f, 100.f);
	const float Q = Quality();
	const int32 SickN = SickCount();
	TArray<FString> Died;
	for (FFSFishData& F : T.Fish)
	{
		if (F.bDead) continue;
		const FFSFish* Def = Cat().Fish.Find(F.Sp);
		if (!Def) continue;
		F.Hunger = FMath::Clamp(F.Hunger + (bNight ? 2.f : 5.f) * Hours, 0.f, 100.f);
		float Dmg = 0;
		if (Q < 55.f) Dmg += (55.f - Q) * 0.12f;
		if (F.Hunger > 75.f) Dmg += (F.Hunger - 75.f) * 0.15f;
		if (F.bSick) Dmg += 2.5f * (T.Medicated > 0.f ? 0.3f : 1.f);
		if (Bio > 1.2f) Dmg += (Bio - 1.2f) * 5.f;
		if (IsSalt() != (Def->Water == TEXT("salt"))) Dmg += 30.f;
		if (G->bPowerOut && Def->Water == TEXT("salt")) Dmg += 2.f;
		if (Dmg > 0.f) F.Health -= Dmg * Hours * (1.2f - Def->Hardy * 0.6f);
		else if (F.Health < 100.f) F.Health = FMath::Min(100.f, F.Health + 4.f * Hours);
		if (!F.bSick)
		{
			// dirty water (below 50% quality) causes disease; a sick tankmate can pass it on, medicine stops it spreading
			float P = FMath::Max(0.f, 50.f - Q) / 500.f;
			if (T.Medicated <= 0.f) P += SickN * 0.006f;
			P *= (1.3f - Def->Hardy);
			if (G->UpgradeLevel(TEXT("uv_sterilizers")) > 0) P *= 0.5f;
			if (FMath::FRand() < P * Hours) F.bSick = true;
		}
		else if (T.Medicated > 0.f)
		{
			F.Health = FMath::Min(100.f, F.Health + 2.f * Hours);
			if (FMath::FRand() < 0.25f * Hours) F.bSick = false;
		}
		if (F.Health <= 0.f)
		{
			F.Health = 0.f;
			F.bDead = true;
			F.bSick = false;
			Died.Add(F.Sp);
		}
	}
	SimBreeding(Hours, Q);
	if (T.Medicated > 0.f) T.Medicated = FMath::Max(0.f, T.Medicated - Hours);
	if (T.Fert > 0.f) T.Fert = FMath::Max(0.f, T.Fert - Hours);
	const float Grow = 0.02f * LightG * (T.Fert > 0.f ? 1.5f : 1.f) * (T.bCO2 ? 1.5f : 1.f) * (T.Substrate == TEXT("aqua_soil") ? 1.3f : 1.f);
	// corals: need a reef light, like steady flow, and grow faster with supplements and coral food
	const bool bLit = ReefLit() || bNight;   // corals rest at night; that's not a lack of light
	float CoralGrow = 0.006f * (T.Supp > 0.f ? 1.6f : 1.f) * (T.CoralFed > 0.f ? 1.5f : 1.f) * (T.bWave ? 1.25f : 1.f);
	if (Q < 60.f) CoralGrow *= 0.3f;
	bool bRegrow = false;
	for (int32 I = T.Plants.Num() - 1; I >= 0; --I)
	{
		FFSPlantData& P = T.Plants[I];
		const int32 Before = (int32)(P.Growth * 5.f);
		const FFSPlant* Def = Cat().Plants.Find(P.Id);
		if (Def && Def->Kind == TEXT("coral"))
		{
			const bool bBad = !bLit || Q < 40.f;
			const float Bl = FMath::Clamp(P.Bleach + (bBad ? 6.f : -3.f) * Hours, 0.f, 100.f);
			if ((int32)(Bl / 25.f) != (int32)(P.Bleach / 25.f)) bRegrow = true;
			P.Bleach = Bl;
			if (!bBad && !bNight) P.Growth = FMath::Min(1.f, P.Growth + CoralGrow * Hours);
			if (Bl >= 100.f)
			{
				G->Notify(FString::Printf(TEXT("A %s bleached completely and died. Corals need a reef light and clean water."), *Def->Name),
					FLinearColor(1, 0.4f, 0.4f));
				T.Plants.RemoveAt(I);
				bRegrow = true;
				continue;
			}
		}
		else P.Growth = FMath::Min(1.f, P.Growth + Grow * Hours);
		if ((int32)(P.Growth * 5.f) != Before) bRegrow = true;
	}
	if (T.Supp > 0.f) T.Supp = FMath::Max(0.f, T.Supp - Hours);
	if (T.CoralFed > 0.f) T.CoralFed = FMath::Max(0.f, T.CoralFed - Hours);
	for (const FString& Sp : Died)
	{
		G->Today.FishDied++;
		G->Notify(FString::Printf(TEXT("A %s died in a tank! Clean up and check the water."), *Cat().ItemName(Sp)), FLinearColor(1, 0.35f, 0.35f));
	}
	if (bRegrow)
	{
		Mk::ClearChildren(PlantRoot);
		for (const FFSPlantData& P : T.Plants) BuildPlant(P);
	}
	RefreshVisuals();
}

TArray<FString> AFSTank::Needs() const
{
	TArray<FString> Out;
	if (DeadCount() > 0) Out.Add(TEXT("DEAD FISH"));
	if (SickCount() > 0) Out.Add(TEXT("SICK"));
	if (Quality() < 50.f) Out.Add(TEXT("DIRTY"));
	if (TD().Algae > 45.f) Out.Add(TEXT("ALGAE"));
	if (AvgHunger() > 60.f) Out.Add(TEXT("HUNGRY"));
	for (const FFSPlantData& P : TD().Plants)
		if (P.Bleach > 50.f) { Out.Add(TEXT("BLEACHING")); break; }
	return Out;
}

// ------------------------------------------------------------------ breeding
int32 AFSTank::HideDecorCount() const
{
	int32 N = 0;
	for (const FFSDecorData& Dd : TD().Decor) if (const FFSDecor* Def = Cat().Decor.Find(Dd.Id)) if (Def->bHide) ++N;
	return N;
}

FString AFSTank::BreedBlock(const FString& Sp) const
{
	const FFSBreed* B = Cat().Breed.Find(Sp);
	if (!B) return TEXT("doesn't breed in aquariums");
	int32 Males = 0, Females = 0;
	for (const FFSFishData& F : TD().Fish)
		if (F.Sp == Sp && !F.bDead && !F.bSick && !F.IsFry()) (F.Sex == TEXT("f") ? Females : Males)++;
	if (Males == 0 || Females == 0) return TEXT("needs a male and a female");
	if (Quality() < B->Q) return FString::Printf(TEXT("water quality must be %d%%+"), (int32)B->Q);
	if (B->Needs == TEXT("plants") && TD().Plants.Num() < 2) return TEXT("needs live plants");
	if (B->Needs == TEXT("cave") && HideDecorCount() == 0) return TEXT("needs a cave or hiding decoration");
	if (Bioload() >= Spec->Cap) return TEXT("tank is too full");
	if (AvgHunger() > 60.f) return TEXT("too hungry");
	return FString();
}

float AFSTank::CourtHours(const FString& Sp, float Q) const
{
	const FFSBreed* B = Cat().Breed.Find(Sp);
	if (!B) return 0.f;
	if (Q < 0.f) Q = Quality();
	return FMath::Clamp(0.12f / B->Rate, 4.f, 14.f) * (Q > 85.f ? 0.7f : 1.f);
}

bool AFSTank::BreedingBusy(const FString& Sp) const
{
	for (const FFSFishData& F : TD().Fish) if (F.Sp == Sp && !F.bDead && F.Gravid >= 0.f) return true;
	for (const FFSEggData& E : TD().Eggs) if (E.Sp == Sp) return true;
	return false;
}

FVector AFSTank::EggSpot(const FString& Spot) const
{
	if (Spot == TEXT("glass") || Spot == TEXT("glass_top"))
		return FVector(FMath::FRandRange(-W * 0.4f, W * 0.4f), Spot == TEXT("glass_top") ? WaterH - 0.04f : FMath::FRandRange(0.1f, WaterH - 0.1f), -D * 0.5f + 0.01f);
	if ((Spot == TEXT("plant")) && TD().Plants.Num() > 0)
	{
		const FFSPlantData& P = TD().Plants[FMath::RandRange(0, TD().Plants.Num() - 1)];
		return FVector(P.X, 0.1f, P.Z + 0.01f);
	}
	if (Spot == TEXT("cave"))
		for (const FFSDecorData& Dd : TD().Decor)
			if (const FFSDecor* Def = Cat().Decor.Find(Dd.Id)) if (Def->bHide) return FVector(Dd.X, 0.06f, Dd.Z);
	return FVector(FMath::FRandRange(-W * 0.4f, W * 0.4f), 0.055f, FMath::FRandRange(-D * 0.3f, D * 0.3f));
}

int32 AFSTank::AddFry(const FString& Sp, int32 N, const FVector& At)
{
	const FFSFish* Def = Cat().Fish.Find(Sp);
	if (!Def) return 0;
	int32 Added = 0;
	for (int32 K = 0; K < N; ++K)
	{
		// only as many fry survive as the tank can hold once they're grown
		if (GrownBioload() + Def->Size > Spec->Cap * 1.1f) break;
		FFSFishData F = Game()->NewFish(Sp);
		F.Age = 0.f;
		F.Hunger = 20.f;
		TD().Fish.Add(F);
		++Added;
	}
	SyncFishVis();
	return Added;
}

void AFSTank::SimBreeding(float Hours, float Q)
{
	UFSGame* G = Game();
	FFSTankData& T = TD();
	const float Cover = FMath::Max(0.15f, 1.f - T.Plants.Num() * 0.12f - HideDecorCount() * 0.1f);
	int32 BigFish = 0;
	for (const FFSFishData& F : T.Fish)
		if (!F.bDead && !F.IsFry()) if (const FFSFish* Def = Cat().Fish.Find(F.Sp)) if (Def->Size >= 1.5f) ++BigFish;
	TMap<FString, int32> Births;
	int32 Eaten = 0, Grown = 0;
	// fry grow up, or get eaten if there's nowhere to hide
	for (int32 I = T.Fish.Num() - 1; I >= 0; --I)
	{
		FFSFishData& F = T.Fish[I];
		if (F.bDead || !F.IsFry()) continue;
		const FFSBreed* B = Cat().Breed.Find(F.Sp);
		F.Age += Hours;
		if (F.Age >= (B ? B->Grow : 48.f)) { F.Age = -1.f; ++Grown; continue; }
		if (FMath::FRand() < 0.012f * FMath::Min(BigFish, 6) * Cover * Hours) { RemoveFishIndex(I); ++Eaten; }
	}
	// pregnancies
	TArray<TPair<FString, int32>> Due;
	for (FFSFishData& F : T.Fish)
	{
		if (F.bDead || F.Gravid < 0.f) continue;
		F.Gravid -= Hours;
		if (F.Gravid <= 0.f)
		{
			F.Gravid = -1.f;
			if (const FFSBreed* B = Cat().Breed.Find(F.Sp)) Due.Add({F.Sp, FMath::RandRange(B->BroodMin, B->BroodMax)});
		}
	}
	for (const auto& D2 : Due) Births.FindOrAdd(D2.Key) += AddFry(D2.Key, D2.Value, RandomPoint(TEXT("bottom"), 0.03f));
	// a ready pair courts for a few hours, then spawns on its own
	for (const auto& SC : SpeciesCounts(true))
	{
		const FString& Sp = SC.Key;
		const FFSBreed* B = Cat().Breed.Find(Sp);
		if (!B) continue;
		if (!BreedBlock(Sp).IsEmpty() || G->bPowerOut || BreedingBusy(Sp)) { T.Court.Remove(Sp); continue; }
		float& C = T.Court.FindOrAdd(Sp);
		C += Hours;
		if (C < CourtHours(Sp, Q)) continue;
		T.Court.Remove(Sp);
		if (B->Kind == TEXT("live"))
		{
			for (FFSFishData& F : T.Fish)
				if (F.Sp == Sp && !F.bDead && !F.bSick && !F.IsFry() && F.Sex == TEXT("f") && F.Gravid < 0.f)
				{
					F.Gravid = B->Gest;
					F.GestTotal = B->Gest;
					G->Notify(FString::Printf(TEXT("A %s is pregnant! Fry are on the way."), *Cat().ItemName(Sp)), FLinearColor(1, 0.85f, 0.6f));
					break;
				}
		}
		else
		{
			FFSEggData E;
			E.Sp = Sp; E.N = FMath::RandRange(B->BroodMin, B->BroodMax); E.T = B->Gest; E.P = EggSpot(B->Spot);
			T.Eggs.Add(E);
			G->Notify(FString::Printf(TEXT("%s laid eggs in a tank! Keep the water clean."), *Cat().ItemName(Sp)), FLinearColor(1, 0.85f, 0.6f));
		}
	}
	// egg clutches: dirty water makes eggs go bad, otherwise they hatch
	for (int32 I = T.Eggs.Num() - 1; I >= 0; --I)
	{
		FFSEggData& E = T.Eggs[I];
		E.T -= Hours;
		if (Q < 50.f && FMath::FRand() < 0.1f * Hours) E.N--;
		if (E.N <= 0) T.Eggs.RemoveAt(I);
		else if (E.T <= 0.f)
		{
			const FFSEggData Copy = E;
			T.Eggs.RemoveAt(I);
			Births.FindOrAdd(Copy.Sp) += AddFry(Copy.Sp, Copy.N, Copy.P);
		}
	}
	for (const auto& B : Births)
	{
		G->Track(TEXT("fry_born"), B.Value);
		if (B.Value > 0)
			G->Notify(FString::Printf(TEXT("Your %s had %d babies! Fry can be sold once they grow up."), *Cat().ItemName(B.Key), B.Value),
				FLinearColor(0.6f, 1, 0.75f));
	}
	if (Eaten > 0) G->Notify(FString::Printf(TEXT("%d fry got eaten! Add plants and caves so babies can hide."), Eaten), FLinearColor(1, 0.7f, 0.4f));
	if (Grown > 0)
	{
		G->Track(TEXT("fry_grown"), Grown);
		G->Notify(FString::Printf(TEXT("%d fry grew up and are ready to sell."), Grown), FLinearColor(0.6f, 1, 0.75f));
	}
	RebuildEggs();
}

FString AFSTank::BreedingText(const FString& Sp) const
{
	if (!Cat().Breed.Contains(Sp)) return FString();
	int32 Preg = 0, Eggs = 0;
	for (const FFSFishData& F : TD().Fish) if (F.Sp == Sp && !F.bDead && F.Gravid >= 0.f) ++Preg;
	for (const FFSEggData& E : TD().Eggs) if (E.Sp == Sp) Eggs += E.N;
	const int32 Fry = FryCounts().FindRef(Sp);
	TArray<FString> Parts;
	if (Preg > 0) Parts.Add(FString::Printf(TEXT("%d pregnant"), Preg));
	if (Eggs > 0) Parts.Add(FString::Printf(TEXT("%d eggs"), Eggs));
	if (Fry > 0) Parts.Add(FString::Printf(TEXT("%d fry growing"), Fry));
	const FString Block = BreedBlock(Sp);
	if (Parts.Num() == 0)
	{
		if (Block.IsEmpty())
		{
			const float Pr = FMath::Clamp(TD().Court.FindRef(Sp) / FMath::Max(CourtHours(Sp), 0.1f), 0.f, 0.99f);
			Parts.Add(FString::Printf(TEXT("pairing up (%d%%) - they'll spawn on their own"), (int32)(Pr * 100.f)));
		}
		else Parts.Add(TEXT("won't breed: ") + Block);
	}
	return FString::Join(Parts, TEXT(", "));
}

// ------------------------------------------------------------------ swimming
FVector AFSTank::ClampPoint(const FVector& P, float M) const
{
	const float MX = FMath::Max(W * 0.5f - 0.02f - M, 0.01f);
	const float MZ = FMath::Max(D * 0.5f - 0.02f - M * 0.4f, 0.01f);
	return FVector(FMath::Clamp(P.X, -MX, MX), FMath::Clamp(P.Y, 0.06f + M * 0.3f, FMath::Max(WaterH - 0.015f - M * 0.2f, 0.07f)), FMath::Clamp(P.Z, -MZ, MZ));
}

FVector AFSTank::RandomPoint(const FString& Zone, float M) const
{
	float Y = FMath::FRandRange(0.08f, WaterH - 0.03f);
	if (Zone == TEXT("top")) Y = FMath::FRandRange(WaterH * 0.55f, WaterH - 0.03f);
	else if (Zone == TEXT("bottom")) Y = FMath::FRandRange(0.06f, 0.11f);
	return ClampPoint(FVector(FMath::FRandRange(-W * 0.5f, W * 0.5f), Y, FMath::FRandRange(-D * 0.5f, D * 0.5f)), M);
}

FFSFishData* AFSTank::FishByUid(int32 Uid)
{
	for (FFSFishData& F : TD().Fish) if (F.Uid == Uid) return &F;
	return nullptr;
}

AFSTank::FFishVis AFSTank::MakeFishVis(const FFSFishData& F)
{
	FFishVis V;
	V.Uid = F.Uid;
	const FFSFish* Def = Cat().Fish.Find(F.Sp);
	const float L = Def ? FMath::Max(Def->Len, 0.02f) : 0.05f;
	V.Len = L;
	V.Pos = RandomPoint(Def ? Def->Zone : TEXT("mid"), L);
	V.Target = V.Pos;
	V.Phase = FMath::FRand() * 6.f;
	V.Node = Mk::Node(this, FishRoot, V.Pos);
	if (!Def) return V;
	const FString& Sh = Def->Shape;
	V.bCrawler = Sh == TEXT("snail") || Sh == TEXT("shrimp") || Def->Zone == TEXT("bottom");
	UMaterialInterface* C1 = Mk::Mat(Def->C1, 0.35f);
	UMaterialInterface* C2 = Mk::Mat(Def->C2, 0.35f, 0.f, Def->Pattern == 2 ? 0.6f : 0.f);   // neon stripes glow a little
	UMaterialInterface* C3 = Mk::Mat(Def->C3, 0.4f);
	USceneComponent* N = V.Node;
	if (Sh == TEXT("jelly"))
	{
		UMaterialInterface* JM = Mk::Clear(FLinearColor(Def->C1.R, Def->C1.G, Def->C1.B, 0.45f), 0.3f);
		if (!JM) JM = C1;
		Mk::Sphere(this, N, L * 0.5f, JM, FVector(0, 0, 0), FVector(1, 0.6f, 1));
		for (int32 I = 0; I < 6; ++I)
		{
			const float A = I * PI / 3.f;
			Mk::Cyl(this, N, 0.0015f, L * 1.2f, JM, FVector(FMath::Cos(A) * L * 0.3f, -L * 0.6f, FMath::Sin(A) * L * 0.3f));
		}
		return V;
	}
	if (Sh == TEXT("snail"))
	{
		Mk::Sphere(this, N, L * 0.45f, C1, FVector(0, L * 0.35f, 0), FVector(1, 1, 0.8f));
		Mk::Sphere(this, N, L * 0.3f, C2, FVector(L * 0.35f, L * 0.1f, 0), FVector(1.4f, 0.5f, 0.7f));
		return V;
	}
	FVector BodyScale(1.f, 0.42f, 0.3f);
	if (Sh == TEXT("slim") || Sh == TEXT("guppy") || Sh == TEXT("sword")) BodyScale = FVector(1, 0.32f, 0.22f);
	else if (Sh == TEXT("round") || Sh == TEXT("fancy") || Sh == TEXT("oscar") || Sh == TEXT("gourami")) BodyScale = FVector(1, 0.6f, 0.38f);
	else if (Sh == TEXT("angel") || Sh == TEXT("disc") || Sh == TEXT("tang")) BodyScale = FVector(1, 0.9f, 0.22f);
	else if (Sh == TEXT("eel") || Sh == TEXT("loach")) BodyScale = FVector(1, 0.16f, 0.16f);
	else if (Sh == TEXT("ray")) BodyScale = FVector(1, 0.1f, 0.9f);
	else if (Sh == TEXT("shark")) BodyScale = FVector(1, 0.25f, 0.28f);
	else if (Sh == TEXT("shrimp")) BodyScale = FVector(1, 0.35f, 0.3f);
	else if (Sh == TEXT("cory") || Sh == TEXT("pleco")) BodyScale = FVector(1, 0.38f, 0.38f);
	Mk::Sphere(this, N, L * 0.5f, C1, FVector::ZeroVector, BodyScale);
	const float BH = L * BodyScale.Y, BW = L * BodyScale.Z;
	switch (Def->Pattern)
	{
	case 1: case 7:   // vertical bands (clownfish bands are white)
		for (int32 I = -1; I <= 1; ++I)
			Mk::Sphere(this, N, L * 0.5f, Def->Pattern == 7 ? Mk::Mat(FLinearColor(0.95f, 0.95f, 0.95f), 0.3f) : C2,
				FVector(I * L * 0.25f, 0, 0), FVector(0.08f, BodyScale.Y * 0.95f * (1.f - FMath::Abs(I) * 0.2f), BodyScale.Z * 1.04f));
		break;
	case 2:   // neon stripe
		Mk::Sphere(this, N, L * 0.5f, C2, FVector(0, BH * 0.08f, 0), FVector(0.8f, 0.09f, BodyScale.Z * 1.06f));
		Mk::Sphere(this, N, L * 0.5f, C3, FVector(-L * 0.15f, -BH * 0.18f, 0), FVector(0.45f, 0.12f, BodyScale.Z * 1.04f));
		break;
	case 3:   // spots
		for (int32 I = 0; I < 6; ++I)
			for (int32 S = -1; S <= 1; S += 2)
				Mk::Sphere(this, N, L * 0.04f, C3, FVector((I - 2.5f) * L * 0.12f, ((I * 37) % 5 - 2) * BH * 0.12f, S * BW * 0.47f));
		break;
	case 4:   // two-tone belly
		Mk::Sphere(this, N, L * 0.5f, C2, FVector(0, -BH * 0.15f, 0), FVector(0.92f, BodyScale.Y * 0.7f, BodyScale.Z * 1.03f));
		break;
	case 5:   // rear half
		Mk::Sphere(this, N, L * 0.32f, C2, FVector(-L * 0.2f, 0, 0), FVector(1.f, BodyScale.Y * 1.5f, BodyScale.Z * 1.6f));
		break;
	case 6:   // horizontal stripes
		for (int32 I = -1; I <= 1; I += 2)
			Mk::Sphere(this, N, L * 0.5f, C2, FVector(0, I * BH * 0.18f, 0), FVector(0.85f, 0.07f, BodyScale.Z * 1.05f));
		break;
	case 8:   // marbled
		for (int32 I = 0; I < 4; ++I)
			Mk::Sphere(this, N, L * 0.13f, C2, FVector((I - 1.5f) * L * 0.2f, (I % 2 ? 1 : -1) * BH * 0.15f, 0), FVector(1.3f, 0.8f, BodyScale.Z * 4.f));
		break;
	default: break;
	}
	// eyes
	UMaterialInterface* Eye = Mk::Mat(FLinearColor(0.01f, 0.01f, 0.01f), 0.1f);
	for (int32 S = -1; S <= 1; S += 2)
		Mk::Sphere(this, N, FMath::Max(L * 0.06f, 0.0015f), Eye, FVector(L * 0.33f, BH * 0.12f, S * BW * 0.42f));
	if (Sh == TEXT("ray")) return V;
	// tail on a hinge so it can wag; dorsal fin
	V.Tail = Mk::Node(this, N, FVector(-L * 0.45f, 0, 0));
	const float TailH = (Sh == TEXT("betta") || Sh == TEXT("fancy") || Sh == TEXT("guppy")) ? BH * 1.6f : BH * 0.9f;
	Mk::Box(this, V.Tail, FVector(L * 0.3f, TailH, 0.002f), (Sh == TEXT("guppy") || Sh == TEXT("betta")) ? C3 : C1, FVector(-L * 0.15f, 0, 0));
	Mk::Box(this, N, FVector(L * 0.3f, BH * 0.35f, 0.0015f), Sh == TEXT("shark") ? C1 : C3, FVector(-L * 0.02f, BH * 0.55f, 0));
	return V;
}

void AFSTank::SyncFishVis()
{
	TSet<int32> Have;
	for (const FFSFishData& F : TD().Fish) Have.Add(F.Uid);
	for (int32 K = FishVis.Num() - 1; K >= 0; --K)
		if (!Have.Contains(FishVis[K].Uid))
		{
			Mk::ClearChildren(FishVis[K].Node);
			FishVis[K].Node->DestroyComponent();
			FishVis.RemoveAt(K);
		}
	TSet<int32> Shown;
	for (const FFishVis& V : FishVis) Shown.Add(V.Uid);
	for (const FFSFishData& F : TD().Fish)
		if (!Shown.Contains(F.Uid)) FishVis.Add(MakeFishVis(F));
}

void AFSTank::AnimateFood(float Dt)
{
	for (int32 I = Food.Num() - 1; I >= 0; --I)
	{
		FFood& F = Food[I];
		F.Life -= Dt;
		if (F.Float > 0.f) F.Float -= Dt;
		else if (!F.bLanded)
		{
			F.Pos.Y -= F.Sink * Dt;
			F.Pos.X += FMath::Sin(F.Life * 3.f) * 0.004f * Dt;
			if (F.Pos.Y <= 0.055f) { F.Pos.Y = 0.055f; F.bLanded = true; }
		}
		if (F.Mesh) F.Mesh->SetRelativeLocation(Mk::G(F.Pos));
		if (F.Life <= 0.f)
		{
			// food nobody ate rots and dirties the water
			TD().Dirt = FMath::Min(100.f, TD().Dirt + 0.15f);
			if (F.Mesh) F.Mesh->DestroyComponent();
			Food.RemoveAt(I);
		}
	}
}

void AFSTank::AnimateFish(float Dt)
{
	const float T = GetWorld()->GetTimeSeconds();
	for (FFishVis& V : FishVis)
	{
		FFSFishData* F = FishByUid(V.Uid);
		if (!F || !V.Node) continue;
		const FFSFish* Def = Cat().Fish.Find(F->Sp);
		const float Scale = F->IsFry() ? 0.4f : 1.f;
		const float L = V.Len * Scale;
		if (F->bDead)
		{
			// float belly-up at the surface
			V.Pos = FMath::VInterpTo(V.Pos, ClampPoint(FVector(V.Pos.X, WaterH, V.Pos.Z), L), Dt, 0.4f);
			V.Node->SetRelativeLocationAndRotation(Mk::G(V.Pos), FRotator(0.f, V.Node->GetRelativeRotation().Yaw, 180.f));
			V.Node->SetRelativeScale3D(FVector(Scale));
			continue;
		}
		const bool bJelly = Def && Def->bJelly;
		float Speed = (0.04f + L * 1.6f) * (F->bSick ? 0.5f : 1.f);
		V.Timer -= Dt;
		// food: hungry fish go for the nearest flake; bottom feeders take the ones that landed
		int32 FoodI = INDEX_NONE;
		if (F->Hunger > 15.f && !bJelly)
		{
			float Best = 1e9f;
			for (int32 I = 0; I < Food.Num(); ++I)
			{
				if (Food[I].Float > 0.f && !V.bCrawler) continue;
				if (V.bCrawler && !Food[I].bLanded) continue;
				const float Dd = FVector::DistSquared(Food[I].Pos, V.Pos);
				if (Dd < Best) { Best = Dd; FoodI = I; }
			}
		}
		if (FoodI != INDEX_NONE)
		{
			V.Target = Food[FoodI].Pos;
			Speed *= 1.8f;
			if (FVector::Dist(V.Target, V.Pos) < FMath::Max(L * 0.6f, 0.012f))
			{
				if (Food[FoodI].Mesh) Food[FoodI].Mesh->DestroyComponent();
				Food.RemoveAt(FoodI);
				F->Hunger = FMath::Max(0.f, F->Hunger - 6.f);
				V.Timer = 0.f;
			}
		}
		else if (V.Timer <= 0.f || FVector::Dist(V.Pos, V.Target) < L * 0.5f)
		{
			V.Timer = FMath::FRandRange(2.f, 6.f);
			FString Zone = Def ? Def->Zone : TEXT("mid");
			if (F->bSick) Zone = TEXT("bottom");
			V.Target = RandomPoint(Zone, L);
			// schooling fish stay near the first healthy fish of their kind
			if (Def && Def->bSchool)
				for (const FFishVis& O : FishVis)
				{
					if (&O == &V) break;
					const FFSFishData* OF = FishByUid(O.Uid);
					if (OF && OF->Sp == F->Sp && !OF->bDead)
					{
						V.Target = ClampPoint(O.Target + FVector(FMath::FRandRange(-0.06f, 0.06f), FMath::FRandRange(-0.03f, 0.03f), FMath::FRandRange(-0.05f, 0.05f)), L);
						break;
					}
				}
			if (V.bCrawler) V.Target.Y = 0.06f + L * 0.2f;
		}
		FVector Dir = V.Target - V.Pos;
		const float Dist = Dir.Size();
		if (Dist > 0.001f) Dir /= Dist;
		const FVector Want = Dir * Speed * FMath::Clamp(Dist / 0.05f, 0.2f, 1.f);
		V.Vel = FMath::VInterpTo(V.Vel, Want, Dt, bJelly ? 0.5f : 2.5f);
		if (bJelly) V.Vel.Y += FMath::Sin(T * 2.f + V.Phase) * 0.02f * Dt;
		V.Pos = ClampPoint(V.Pos + V.Vel * Dt, L);
		FRotator Rot = V.Node->GetRelativeRotation();
		const FVector UVel = Mk::G(V.Vel);
		if (!bJelly && FVector2D(UVel.X, UVel.Y).Size() > 0.05f)
		{
			const FRotator Face = FRotationMatrix::MakeFromX(FVector(UVel.X, UVel.Y, V.bCrawler ? 0.f : UVel.Z * 0.6f)).Rotator();
			Rot = FMath::RInterpTo(Rot, Face, Dt, 5.f);
		}
		Rot.Roll = F->bSick ? 25.f : 0.f;   // sick fish swim tilted
		V.Node->SetRelativeLocationAndRotation(Mk::G(V.Pos), Rot);
		float S = Scale;
		if (F->Gravid >= 0.f) S *= 1.08f;
		if (bJelly) S *= 1.f + 0.08f * FMath::Sin(T * 3.f + V.Phase);
		V.Node->SetRelativeScale3D(FVector(S));
		if (V.Tail)
		{
			V.Phase += Dt * (6.f + V.Vel.Size() * 80.f);
			V.Tail->SetRelativeRotation(FRotator(0.f, FMath::Sin(V.Phase) * 22.f, 0.f));
		}
	}
}

void AFSTank::Tick(float Dt)
{
	Super::Tick(Dt);
	if (!FData.IsValid()) return;
	if (FishVis.Num() != TD().Fish.Num()) SyncFishVis();
	AnimateFood(Dt);
	AnimateFish(Dt);
	LabelT -= Dt;
	if (LabelT <= 0.f)
	{
		LabelT = 0.5f;
		if (InfoLabel)
			InfoLabel->SetText(FText::FromString(FString::Printf(TEXT("%s  -  %d fish  -  water %d%%"), Spec ? *Spec->Name : TEXT("Tank"),
				LivingCount(), (int32)Quality())));
		if (WarnLabel) WarnLabel->SetText(FText::FromString(FString::Join(Needs(), TEXT("  "))));
	}
}

FVector AFSTank::ApproachPoint() const
{
	return GetActorTransform().TransformPosition(Mk::G(0, 0, D * 0.5f + 0.75f));
}

// ------------------------------------------------------------------ player
FString AFSTank::GetPrompt(AFSPlayer* P, const FVector& Hit)
{
	const FString Title = Spec ? Spec->Name : TEXT("Tank");
	AFSBox* Box = P ? P->Held : nullptr;
	if (!Box) return FString::Printf(TEXT("[E] Open %s   [R] Pack up (if empty)"), *Title);
	if (Box->Type == TEXT("fish"))
		return FString::Printf(TEXT("[E] Release 1 %s   [F] Release all (%d)"), *Cat().ItemName(Box->Id), Box->Count);
	if (Box->Type == TEXT("product"))
		if (const FFSProduct* Pr = Cat().Products.Find(Box->Id))
		{
			if (!Pr->Plant.IsEmpty()) return FString::Printf(TEXT("[E] Plant %s in tank"), *Pr->Name);
			if (!Pr->Decor.IsEmpty()) return FString::Printf(TEXT("[E] Place %s in tank"), *Pr->Name);
			if (!Pr->Install.IsEmpty()) return FString::Printf(TEXT("[E] Use / install %s on tank"), *Pr->Name);
			if (Pr->Cat == TEXT("Food")) return TEXT("[E] Feed the fish");
		}
	return Title;
}

void AFSTank::Interact(AFSPlayer* P, FName Action, const FVector& Hit)
{
	AFSBox* Box = P ? P->Held : nullptr;
	if (Action == TEXT("pack"))
	{
		if (!Box && Store) Store->PackFixture(this);
		return;
	}
	if (!Box)
	{
		if (Action == TEXT("interact") && Store && Store->Hud) Store->Hud->OpenTank(this);
		return;
	}
	UFSGame* G = Game();
	if (Box->Type == TEXT("fish"))
	{
		const int32 N = Action == TEXT("interact") ? 1 : Box->Count;
		int32 Added = 0;
		for (int32 I = 0; I < N; ++I)
		{
			if (AddFish(Box->Id)) ++Added;
			else break;
		}
		if (Added > 0) Box->Consume(Added);
		return;
	}
	if (Box->Type != TEXT("product") || Action != TEXT("interact")) return;
	const FFSProduct* Pr = Cat().Products.Find(Box->Id);
	if (!Pr) return;
	if (!Pr->Plant.IsEmpty()) { if (AddPlant(Pr->Plant)) Box->Consume(1); }
	else if (!Pr->Decor.IsEmpty()) { if (AddDecor(Pr->Decor)) Box->Consume(1); }
	else if (!Pr->Install.IsEmpty())
	{
		const FString Err = Install(Box->Id);
		if (!Err.IsEmpty()) G->Notify(Err, FLinearColor(1, 0.7f, 0.4f));
		else
		{
			G->Notify(FString::Printf(TEXT("Used %s on the tank."), *Pr->Name), FLinearColor(0.6f, 1, 0.7f));
			Box->Consume(1);
		}
	}
	else if (Pr->Cat == TEXT("Food"))
	{
		Feed(Box->Id);
		G->Notify(TEXT("Fed the fish."), FLinearColor(0.6f, 1, 0.7f));
	}
}
