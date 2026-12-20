#include "FSStore.h"
#include "FSGame.h"
#include "FSCatalog.h"
#include "FSMk.h"
#include "FSHUD.h"
#include "FSPlayer.h"
#include "FSRegister.h"
#include "FSTruck.h"
#include "FSTank.h"
#include "FSShelf.h"
#include "FSBox.h"
#include "FSInteractable.h"
#include "Engine/World.h"
#include "Engine/DirectionalLight.h"
#include "Engine/SkyLight.h"
#include "Engine/ExponentialHeightFog.h"
#include "Components/DirectionalLightComponent.h"
#include "Components/SkyLightComponent.h"
#include "Components/SkyAtmosphereComponent.h"
#include "Components/ExponentialHeightFogComponent.h"
#include "Components/PointLightComponent.h"
#include "Components/TextRenderComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Components/BoxComponent.h"
#include "GameFramework/PlayerController.h"
#include "Kismet/GameplayStatics.h"

namespace
{
	const FFSCatalog& Cat() { return FFSCatalog::Get(); }
	template <typename T> T* SpawnAt(UWorld* W, const FVector& Pos, const FRotator& Rot = FRotator::ZeroRotator)
	{
		FActorSpawnParameters P;
		P.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AlwaysSpawn;
		return W->SpawnActor<T>(T::StaticClass(), Pos, Rot, P);
	}
}

AFSStore::AFSStore()
{
	PrimaryActorTick.bCanEverTick = true;
	RootComponent = CreateDefaultSubobject<USceneComponent>(TEXT("Root"));
	ExitPoint = Mk::G(-14, 0, 10);
	StoragePoint = Mk::G(-3.5f, 0, -9.6f);
	StorageRackPos = Mk::G(-3.5f, 0, -10.5f);
}

void AFSStore::BeginPlay()
{
	Super::BeginPlay();
	BuildEnvironment();
	if (APlayerController* PC = GetWorld()->GetFirstPlayerController())
	{
		Hud = Cast<AFSHUD>(PC->GetHUD());
		// menu view: across the street, looking at the shop front
		PC->SetActorLocation(Mk::G(-2.f, 2.2f, 16.f));
		PC->SetControlRotation(FRotator(4.f, -97.f, 0.f));
	}
	if (Hud)
	{
		Hud->Store = this;
		Hud->ShowMainMenu();
	}
}

// ================================================================== environment
void AFSStore::BuildEnvironment()
{
	UWorld* W = GetWorld();
	// sun, sky, atmosphere and fog, all movable so the day/night cycle works with Lumen
	FTransform T(FRotator(-40.f, 30.f, 0.f), FVector(0, 0, 1000));
	Sun = W->SpawnActorDeferred<ADirectionalLight>(ADirectionalLight::StaticClass(), T);
	if (Sun)
	{
		Sun->GetRootComponent()->SetMobility(EComponentMobility::Movable);
		Sun->FinishSpawning(T);
		if (UDirectionalLightComponent* L = Cast<UDirectionalLightComponent>(Sun->GetLightComponent()))
		{
			L->SetAtmosphereSunLight(true);
			L->SetIntensity(8.f);
		}
	}
	Sky = W->SpawnActorDeferred<ASkyLight>(ASkyLight::StaticClass(), FTransform::Identity);
	if (Sky)
	{
		Sky->GetRootComponent()->SetMobility(EComponentMobility::Movable);
		Sky->GetLightComponent()->bRealTimeCapture = true;
		Sky->FinishSpawning(FTransform::Identity);
	}
	SpawnAt<ASkyAtmosphere>(W, FVector::ZeroVector);
	Fog = SpawnAt<AExponentialHeightFog>(W, FVector(0, 0, -100));
	if (Fog)
	{
		Fog->GetComponent()->SetFogDensity(0.004f);
		Fog->GetComponent()->SetFogHeightFalloff(0.2f);
	}
}

float AFSStore::RightX() const { return 8.f + 8.f * UFSGame::Get(this)->Expansion; }

// ================================================================== start
void AFSStore::StartGame(bool bLoad)
{
	UFSGame* G = UFSGame::Get(this);
	if (!bLoad || !G->LoadGame()) G->NewGame();
	BuildWorld();
	G->Notify(FString::Printf(TEXT("Welcome to %s! Press H for help."), *G->StoreName), FLinearColor(0.6f, 0.9f, 1));
}

void AFSStore::BuildWorld()
{
	UFSGame* G = UFSGame::Get(this);
	UWorld* W = GetWorld();
	OutRoot = Mk::Node(this, GetRootComponent());
	ShellRoot = Mk::Node(this, GetRootComponent());
	BackRoot = Mk::Node(this, GetRootComponent());
	BuildOutdoors();
	BuildShell();
	BuildBackroom();
	Register = SpawnAt<AFSRegister>(W, Mk::G(-6.f, 0, 3.f));
	Register->Setup(this);
	for (const TSharedPtr<FFSFixtureData>& F : G->Fixtures) SpawnFixture(F);
	for (const FFSBoxSave& B : G->Boxes) SpawnBox(B, Mk::G(B.Pos));
	Player = SpawnAt<AFSPlayer>(W, Mk::G(0, 0.95f, 2.5f));
	Player->Store = this;
	if (APlayerController* PC = W->GetFirstPlayerController())
	{
		PC->Possess(Player);
		PC->SetControlRotation(FRotator(0.f, -90.f, 0.f));   // facing the back of the store (Godot -z)
	}
	LastExpansion = G->Expansion;
	LastDecorVersion = G->DecorVersion;
	LastStaffVersion = G->StaffVersion;
	RefreshStaff();
	RebuildMarkers();
	RebuildNav();
	bWorldReady = true;
	if (Hud) Hud->ShowGameUI();
}

void AFSStore::RebuildNav()
{
	Nav.Build(GetWorld(), FVector2D(-1700.f, -1300.f), FVector2D((RightX() + 17.f) * 100.f, 1300.f));
}

// ================================================================== outdoors
void AFSStore::BuildOutdoors()
{
	USceneComponent* R = OutRoot;
	UMaterialInterface* Grass = Mk::Mat(Mk::S(0.3f, 0.45f, 0.2f), 0.95f);
	UMaterialInterface* Asphalt = Mk::Mat(Mk::S(0.17f, 0.17f, 0.18f), 0.9f);
	UMaterialInterface* Walk = Mk::Mat(Mk::S(0.62f, 0.61f, 0.58f), 0.85f);
	Mk::Box(this, R, FVector(240, 0.1f, 80), Grass, FVector(0, -0.06f, 0));
	Mk::Collider(this, R, FVector(240, 0.2f, 80), FVector(0, -0.11f, 0), false);
	Mk::Box(this, R, FVector(240, 0.04f, 3.4f), Walk, FVector(0, 0.0f, 7.9f));            // sidewalk
	Mk::Box(this, R, FVector(240, 0.04f, 9.f), Asphalt, FVector(0, -0.01f, 14.f));        // street
	for (int32 I = -24; I <= 24; ++I)                                                       // lane marks
		Mk::Box(this, R, FVector(2.2f, 0.005f, 0.15f), Mk::S(0.95f, 0.9f, 0.6f), FVector(I * 5.f, 0.015f, 14.f));
	Mk::Box(this, R, FVector(240, 0.04f, 6.f), Asphalt, FVector(0, -0.01f, TRUCK_Z));      // back alley
	Mk::Box(this, R, FVector(36, 0.04f, 3.2f), Walk, FVector(0, 0.f, -12.2f));
	// neighbouring shops
	struct FShop { float X0, X1, H; FLinearColor Wall, Accent; const TCHAR* Name; };
	const FShop Shops[] = {
		{-30.f, -18.f, 6.f, Mk::S(0.7f, 0.55f, 0.45f), Mk::S(0.6f, 0.2f, 0.15f), TEXT("BAKERY")},
		{-17.f, -9.5f, 5.f, Mk::S(0.82f, 0.8f, 0.72f), Mk::S(0.2f, 0.4f, 0.3f), TEXT("BOOKS")},
		{RightX() + 1.5f, RightX() + 10.f, 5.5f, Mk::S(0.55f, 0.6f, 0.68f), Mk::S(0.7f, 0.5f, 0.1f), TEXT("CAFE")},
		{RightX() + 11.f, RightX() + 22.f, 7.f, Mk::S(0.75f, 0.62f, 0.5f), Mk::S(0.3f, 0.25f, 0.5f), TEXT("HARDWARE")},
	};
	for (const FShop& S : Shops)
	{
		const float CX = (S.X0 + S.X1) * 0.5f, WW = S.X1 - S.X0;
		Mk::Box(this, R, FVector(WW, S.H, 12.f), S.Wall, FVector(CX, S.H * 0.5f, 0));
		Mk::Collider(this, R, FVector(WW, S.H, 12.f), FVector(CX, S.H * 0.5f, 0));
		Mk::Box(this, R, FVector(WW * 0.7f, 1.6f, 0.05f), Mk::Mat(Mk::S(0.25f, 0.35f, 0.4f), 0.1f, 0.3f), FVector(CX, 1.5f, 6.03f));
		Mk::Box(this, R, FVector(WW, 0.5f, 0.3f), S.Accent, FVector(CX, 3.0f, 6.15f));
		Mk::Label(this, R, S.Name, 0.35f, FVector(CX, 3.0f, 6.31f), FLinearColor::White);
	}
	// trees and street lights along the sidewalk
	UMaterialInterface* Bark = Mk::Mat(Mk::S(0.3f, 0.22f, 0.15f), 0.9f);
	UMaterialInterface* Leaves = Mk::Mat(Mk::S(0.2f, 0.4f, 0.15f), 0.8f);
	for (float X = -40.f; X <= RightX() + 40.f; X += 9.f)
	{
		if (X > -10.f && X < RightX() + 2.f) continue;
		Mk::Cyl(this, R, 0.12f, 2.6f, Bark, FVector(X, 1.3f, 8.9f));
		Mk::Sphere(this, R, 1.3f, Leaves, FVector(X, 3.3f, 8.9f), FVector(1, 0.85f, 1));
		Mk::Collider(this, R, FVector(0.3f, 2.5f, 0.3f), FVector(X, 1.25f, 8.9f));
	}
	for (float X = -36.f; X <= RightX() + 36.f; X += 12.f)
	{
		Mk::Cyl(this, R, 0.06f, 4.5f, Mk::Mat(Mk::S(0.2f, 0.22f, 0.24f), 0.4f, 0.7f), FVector(X, 2.25f, 9.4f));
		Mk::Box(this, R, FVector(0.5f, 0.12f, 0.25f), Mk::Mat(Mk::S(1.f, 0.9f, 0.7f), 0.3f, 0.f, 2.f), FVector(X, 4.5f, 9.2f));
	}
	// parked cars
	const FLinearColor CarCols[] = {Mk::S(0.7f, 0.1f, 0.1f), Mk::S(0.15f, 0.25f, 0.5f), Mk::S(0.85f, 0.85f, 0.82f), Mk::S(0.1f, 0.1f, 0.1f), Mk::S(0.3f, 0.5f, 0.35f)};
	int32 CI = 0;
	for (float X = -34.f; X <= RightX() + 30.f; X += 7.5f)
	{
		if (FMath::Abs(X) < 4.f) continue;
		const FLinearColor C = CarCols[CI++ % 5];
		Mk::Box(this, R, FVector(4.2f, 0.75f, 1.8f), Mk::Mat(C, 0.25f, 0.5f), FVector(X, 0.6f, 11.2f));
		Mk::Box(this, R, FVector(2.2f, 0.6f, 1.6f), Mk::Mat(Mk::S(0.2f, 0.25f, 0.3f), 0.1f, 0.3f), FVector(X - 0.2f, 1.25f, 11.2f));
		for (int32 SX = -1; SX <= 1; SX += 2)
			for (int32 SZ = -1; SZ <= 1; SZ += 2)
			{
				UStaticMeshComponent* Wh = Mk::Cyl(this, R, 0.32f, 0.22f, Mk::Mat(Mk::S(0.05f, 0.05f, 0.05f), 0.9f), FVector(X + SX * 1.35f, 0.32f, 11.2f + SZ * 0.85f));
				Wh->SetRelativeRotation(FRotator(0.f, 0.f, 90.f));
			}
		Mk::Collider(this, R, FVector(4.2f, 1.5f, 1.8f), FVector(X, 0.75f, 11.2f), false);
	}
}

// ================================================================== shell
void AFSStore::BuildShell()
{
	UFSGame* G = UFSGame::Get(this);
	Mk::ClearChildren(ShellRoot);
	InteriorLights.Empty();
	DoorPanels.Empty();
	for (AFSInteractable* A : ShellActors) if (A) A->Destroy();
	ShellActors.Empty();
	USceneComponent* R = ShellRoot;
	const float RX = RightX(), LX = -8.f, Width = RX - LX, CX = (RX + LX) * 0.5f, H = 3.4f;
	const FFSPaint* WP = Cat().WallPaints.Find(G->DecorWall);
	const FFSPaint* TP = Cat().Trims.Find(G->DecorTrim);
	const FFSFloor* FP = Cat().Floors.Find(G->DecorFloor);
	const FLinearColor WallCol = WP ? WP->Color : Mk::S(0.86f, 0.9f, 0.92f);
	const FLinearColor Accent = TP ? TP->Color : Mk::S(0.1f, 0.42f, 0.62f);
	UMaterialInterface* WallM = Mk::Mat(WallCol, 0.8f);
	UMaterialInterface* AccentM = Mk::Mat(Accent, 0.5f);
	auto Wall = [&](const FVector& Size, const FVector& Pos, UMaterialInterface* M) {
		Mk::Box(this, R, Size, M, Pos);
		Mk::Collider(this, R, Size, Pos);
	};
	// floor: checker / plank / tile pattern from the chosen floor style
	{
		const FLinearColor A = FP ? FP->A : Mk::S(0.78f, 0.78f, 0.76f);
		const FLinearColor B = FP ? FP->B : Mk::S(0.55f, 0.62f, 0.66f);
		const int32 Mode = FP ? FP->Mode : 0;
		Mk::Box(this, R, FVector(Width, 0.04f, 12.f), Mk::Mat(Mode == 0 ? A : B, Mode == 1 ? 0.6f : 0.35f), FVector(CX, 0.f, 0));
		const float Tile = FMath::Max(FP ? FP->Tile : 1.f, 0.5f) * (Mode == 0 ? 2.f : 1.f);
		UMaterialInterface* TM = Mk::Mat(Mode == 0 ? B : A, Mode == 1 ? 0.6f : 0.35f);
		if (Mode == 0)   // checkerboard
		{
			for (float X = LX; X < RX - 0.01f; X += Tile)
				for (float Z = -6.f; Z < 5.99f; Z += Tile)
					if (((int32)FMath::RoundToInt((X - LX) / Tile) + (int32)FMath::RoundToInt((Z + 6.f) / Tile)) % 2 == 0)
						Mk::Box(this, R, FVector(Tile * 0.5f, 0.002f, Tile * 0.5f), TM, FVector(X + Tile * 0.25f, 0.021f, Z + Tile * 0.25f));
		}
		else             // plank / grout lines
			for (float Z = -6.f; Z < 6.f; Z += FMath::Max(FP ? FP->Tile : 0.5f, 0.2f))
				Mk::Box(this, R, FVector(Width, 0.002f, 0.01f), Mk::Mat(Mode == 1 ? B * 0.8f : B * 0.7f, 0.8f), FVector(CX, 0.021f, Z));
	}
	Mk::Collider(this, R, FVector(Width, 0.1f, 12.f), FVector(CX, -0.03f, 0), false);
	Mk::Box(this, R, FVector(16, 0.04f, 5), Mk::S(0.55f, 0.55f, 0.56f), FVector(0, 0.0f, -8.5f));   // back room floor
	Mk::Collider(this, R, FVector(16, 0.1f, 5), FVector(0, -0.03f, -8.5f), false);
	// ceiling and roof
	Mk::Box(this, R, FVector(Width, 0.1f, 12.2f), Mk::S(0.8f, 0.82f, 0.84f), FVector(CX, H, 0));
	Mk::Box(this, R, FVector(Width + 0.6f, 0.3f, 12.8f), Mk::S(0.3f, 0.3f, 0.33f), FVector(CX, H + 0.25f, 0));
	Mk::Box(this, R, FVector(16.4f, 0.3f, 5.6f), Mk::S(0.3f, 0.3f, 0.33f), FVector(0, H + 0.25f, -8.5f));
	Mk::Box(this, R, FVector(16, 0.1f, 5), Mk::S(0.8f, 0.8f, 0.8f), FVector(0, H, -8.5f));
	// side walls
	Wall(FVector(0.2f, H, 12), FVector(LX - 0.1f, H * 0.5f, 0), WallM);
	Mk::Box(this, R, FVector(0.05f, 0.3f, 12), AccentM, FVector(LX + 0.03f, 0.15f, 0));
	Wall(FVector(0.2f, H, 12), FVector(RX + 0.1f, H * 0.5f, 0), WallM);
	Mk::Box(this, R, FVector(0.05f, 0.3f, 12), AccentM, FVector(RX - 0.03f, 0.15f, 0));
	// back wall with the doorway to the back room at x in [-1, 1]
	Wall(FVector(7.0f, H, 0.2f), FVector(-4.5f, H * 0.5f, -6.1f), WallM);
	Wall(FVector(RX - 1.f, H, 0.2f), FVector((RX + 1.f) * 0.5f, H * 0.5f, -6.1f), WallM);
	Mk::Box(this, R, FVector(2.f, H - 2.4f, 0.2f), WallM, FVector(0, 2.4f + (H - 2.4f) * 0.5f, -6.1f));
	Mk::Box(this, R, FVector(Width, 0.5f, 0.03f), AccentM, FVector(CX, 3.0f, -5.99f));
	Mk::Label(this, R, TEXT("STAFF ONLY"), 0.12f, FVector(0, 2.6f, -5.98f), FLinearColor::White);
	// front wall: windows and the door gap at x in [-1.2, 1.2]
	UMaterialInterface* Glass = Mk::Clear(Mk::S(0.7f, 0.85f, 0.95f, 0.18f));
	for (int32 Seg = 0; Seg < 2; ++Seg)
	{
		const float A = Seg == 0 ? LX : 1.2f, B = Seg == 0 ? -1.2f : RX;
		const float SW = B - A, MX = (A + B) * 0.5f;
		Mk::Box(this, R, FVector(SW, 0.9f, 0.2f), WallM, FVector(MX, 0.45f, 6.1f));
		Mk::Box(this, R, FVector(SW, H - 2.6f, 0.2f), AccentM, FVector(MX, 2.6f + (H - 2.6f) * 0.5f, 6.1f));
		Mk::Box(this, R, FVector(SW, 1.7f, 0.04f), Glass, FVector(MX, 1.75f, 6.1f));
		Mk::Collider(this, R, FVector(SW, H, 0.2f), FVector(MX, H * 0.5f, 6.1f));
		const int32 Mull = (int32)(SW / 2.f);
		for (int32 M = 1; M <= Mull; ++M)
			Mk::Box(this, R, FVector(0.06f, 1.7f, 0.08f), Mk::S(0.25f, 0.25f, 0.28f), FVector(A + M * SW / (Mull + 1), 1.75f, 6.1f));
	}
	Mk::Box(this, R, FVector(2.4f, H - 2.6f, 0.2f), AccentM, FVector(0, 2.6f + (H - 2.6f) * 0.5f, 6.1f));
	// automatic sliding doors
	UMaterialInterface* Alu = Mk::Mat(Mk::S(0.72f, 0.74f, 0.76f), 0.35f, 0.85f);
	Mk::Box(this, R, FVector(2.5f, 0.22f, 0.26f), Alu, FVector(0, 2.68f, 6.1f));
	Mk::Box(this, R, FVector(0.06f, 2.6f, 0.24f), Alu, FVector(-1.23f, 1.3f, 6.1f));
	Mk::Box(this, R, FVector(0.06f, 2.6f, 0.24f), Alu, FVector(1.23f, 1.3f, 6.1f));
	Mk::Box(this, R, FVector(2.2f, 0.012f, 1.3f), Mk::Mat(Mk::S(0.12f, 0.13f, 0.14f), 0.95f), FVector(0, 0.026f, 5.25f));
	UMaterialInterface* DoorGlass = Mk::Clear(Mk::S(0.72f, 0.86f, 0.95f, 0.2f));
	for (int32 S = -1; S <= 1; S += 2)
	{
		USceneComponent* P = Mk::Node(this, R, FVector(S * 0.6f, 0.f, 6.02f));
		Mk::Box(this, P, FVector(1.12f, 2.44f, 0.018f), DoorGlass, FVector(0, 1.3f, 0));
		Mk::Box(this, P, FVector(1.2f, 0.08f, 0.05f), Alu, FVector(0, 0.08f, 0));
		Mk::Box(this, P, FVector(1.2f, 0.06f, 0.05f), Alu, FVector(0, 2.53f, 0));
		Mk::Box(this, P, FVector(0.045f, 2.5f, 0.05f), Alu, FVector(-0.58f, 1.3f, 0));
		Mk::Box(this, P, FVector(0.045f, 2.5f, 0.05f), Alu, FVector(0.58f, 1.3f, 0));
		DoorPanels.Add(P);
	}
	// facade: brick front above the windows, the store's name, striped awnings
	Mk::Box(this, R, FVector(Width + 0.4f, 1.4f, 0.3f), Mk::Mat(Mk::S(0.55f, 0.25f, 0.18f), 0.9f), FVector(CX, H + 0.5f, 6.3f));
	StoreSign = Mk::Label(this, R, G->StoreName, 0.55f, FVector(0, H + 0.55f, 6.47f), Mk::S(0.6f, 0.95f, 1.f));
	Mk::Box(this, R, FVector(6.f, 0.8f, 0.08f), Mk::Mat(Mk::S(0.05f, 0.08f, 0.12f), 0.5f), FVector(0, H + 0.55f, 6.44f));
	for (float X = LX + 1.5f; X < RX - 1.f; X += 3.f)
	{
		if (FMath::Abs(X) < 1.6f) continue;
		for (int32 K = 0; K < 6; ++K)
			Mk::Box(this, R, FVector(0.42f, 0.04f, 1.0f), K % 2 ? Mk::Mat(FLinearColor::White, 0.8f) : AccentM, FVector(X - 1.05f + K * 0.42f, 2.75f, 6.7f))
				->SetRelativeRotation(FRotator(0.f, 0.f, 18.f));
	}
	// open / closed sign by the door (an interactable actor)
	{
		AFSInteractable* Sign = SpawnAt<AFSInteractable>(GetWorld(), Mk::G(1.75f, 1.45f, 5.92f));
		Sign->Store = this;
		Mk::Box(Sign, Sign->GetRootComponent(), FVector(0.6f, 0.3f, 0.03f), Mk::S(0.1f, 0.1f, 0.1f), FVector::ZeroVector);
		SignLabel = Mk::Label(Sign, Sign->GetRootComponent(), TEXT("CLOSED"), 0.15f, FVector(0, 0, -0.02f), FLinearColor(1, 0.3f, 0.3f), -90.f);
		SignLabelOut = Mk::Label(Sign, Sign->GetRootComponent(), TEXT("CLOSED"), 0.15f, FVector(0, 0, 0.02f), FLinearColor(1, 0.3f, 0.3f), 90.f);
		Mk::Collider(Sign, Sign->GetRootComponent(), FVector(0.6f, 0.3f, 0.1f), FVector::ZeroVector, false);
		Sign->PromptFn = [this](AFSPlayer*, const FVector&) -> FString {
			UFSGame* G2 = UFSGame::Get(this);
			if (G2->bClosing) return TEXT("Closed for the night");
			if (G2->bStoreOpen) return G2->Minutes >= UFSGame::NIGHT_MIN ? TEXT("[E] Close for the night") : TEXT("[E] Turn sign to CLOSED");
			if (G2->Minutes >= UFSGame::NIGHT_MIN) return TEXT("[E] Turn sign to OPEN   [F] Close up for the night");
			return TEXT("[E] Turn sign to OPEN");
		};
		Sign->InteractFn = [this](AFSPlayer*, FName Action, const FVector&) {
			UFSGame* G2 = UFSGame::Get(this);
			if (Action == TEXT("interact")) G2->SetOpen(!G2->bStoreOpen);
			else if (Action == TEXT("secondary") && !G2->bStoreOpen && G2->Minutes >= UFSGame::NIGHT_MIN) G2->CloseForNight();
		};
		ShellActors.Add(Sign);
	}
	// ceiling lights
	const int32 NX = FMath::Max(1, (int32)(Width / 4.f));
	for (int32 I = 0; I < NX; ++I)
		for (float Z : {-3.f, 2.5f})
		{
			const FVector LP(LX + (I + 0.5f) * Width / NX, H - 0.08f, Z);
			Mk::Box(this, R, FVector(1.2f, 0.04f, 0.3f), Mk::Mat(Mk::S(1, 1, 0.97f), 0.5f, 0.f, 6.f), LP);
			UPointLightComponent* L = NewObject<UPointLightComponent>(this);
			L->SetupAttachment(R);
			L->SetRelativeLocation(Mk::G(LP - FVector(0, 0.3f, 0)));
			L->SetIntensityUnits(ELightUnits::Candelas);
			L->SetIntensity(70.f);
			L->SetAttenuationRadius(750.f);
			L->SetLightColor(Mk::S(1, 0.97f, 0.92f));
			L->SetCastShadows(I % 2 == 0);
			L->RegisterComponent();
			AddInstanceComponent(L);
			InteriorLights.Add(L);
		}
	// expansions: decorative arches where the old walls were
	for (int32 E = 0; E < G->Expansion; ++E)
		Mk::Box(this, R, FVector(0.3f, 0.4f, 12), AccentM, FVector(8.f + 8.f * E, H - 0.2f, 0));
	BuildPosters();
	if (Register && G->UpgradeLevel(TEXT("comfy_queue")) > 0) Register->AddLounge();
}

void AFSStore::BuildPosters()
{
	UFSGame* G = UFSGame::Get(this);
	const float RX = RightX();
	TArray<TPair<FVector, float>> Slots;
	for (float X : {-6.6f, -3.4f, 3.2f, 6.2f}) Slots.Add({FVector(X, 2.2f, -5.98f), 0.f});
	for (float Z : {-3.6f, 0.f, 3.6f}) Slots.Add({FVector(-7.98f, 2.2f, Z), PI * 0.5f});
	for (float Z : {-3.6f, 0.f, 3.6f}) Slots.Add({FVector(RX - 0.02f, 2.2f, Z), -PI * 0.5f});
	for (const auto& P : G->DecorPosters)
	{
		const FFSPoster* PD = Cat().Posters.Find(P.Value);
		if (!PD || !Slots.IsValidIndex(P.Key)) continue;
		USceneComponent* N = Mk::Node(this, ShellRoot, Slots[P.Key].Key, Slots[P.Key].Value);
		Mk::Box(this, N, FVector(0.86f, 1.18f, 0.02f), Mk::S(0.12f, 0.1f, 0.08f), FVector(0, 0, 0.005f));
		Mk::Box(this, N, FVector(0.78f, 0.55f, 0.004f), Mk::Mat(PD->Bg1, 0.7f), FVector(0, 0.26f, 0.017f));
		Mk::Box(this, N, FVector(0.78f, 0.53f, 0.004f), Mk::Mat(PD->Bg2, 0.7f), FVector(0, -0.27f, 0.017f));
		// the poster's fish
		Mk::Sphere(this, N, 0.17f, Mk::Mat(PD->Fish, 0.4f), FVector(0, 0.12f, 0.025f), FVector(1.f, 0.5f, 0.1f));
		Mk::Box(this, N, FVector(0.12f, 0.16f, 0.006f), Mk::Mat(PD->Accent, 0.4f), FVector(-0.2f, 0.12f, 0.026f));
		Mk::Label(this, N, PD->Title, FMath::Min(0.1f, 0.7f / FMath::Max(1, PD->Title.Len()) * 1.6f), FVector(0, -0.3f, 0.03f), FLinearColor::White);
		Mk::Label(this, N, PD->Sub, 0.035f, FVector(0, -0.43f, 0.03f), Mk::S(0.9f, 0.9f, 0.85f));
	}
}

// ================================================================== back room
void AFSStore::BuildBackroom()
{
	USceneComponent* R = BackRoot;
	UFSGame* G = UFSGame::Get(this);
	UMaterialInterface* WallM = Mk::Mat(Mk::S(0.75f, 0.75f, 0.72f), 0.85f);
	const float H = 3.4f;
	auto Wall = [&](const FVector& Size, const FVector& Pos) { Mk::Box(this, R, Size, WallM, Pos); Mk::Collider(this, R, Size, Pos); };
	Wall(FVector(0.2f, H, 5), FVector(-8.1f, H * 0.5f, -8.5f));
	Wall(FVector(0.2f, H, 5), FVector(8.1f, H * 0.5f, -8.5f));
	Wall(FVector(11.f, H, 0.2f), FVector(-2.5f, H * 0.5f, -11.1f));
	Wall(FVector(2.f, H, 0.2f), FVector(7.f, H * 0.5f, -11.1f));
	Mk::Box(this, R, FVector(3.f, H - 2.8f, 0.2f), WallM, FVector(4.5f, 2.8f + (H - 2.8f) * 0.5f, -11.1f));
	Mk::Box(this, R, FVector(3.f, 0.4f, 0.3f), Mk::S(0.6f, 0.45f, 0.1f), FVector(4.5f, 2.95f, -11.1f));
	Mk::Collider(this, R, FVector(3.f, H, 0.2f), FVector(4.5f, H * 0.5f, -11.1f), false);   // player can't walk out
	Mk::Label(this, R, TEXT("DELIVERIES"), 0.16f, FVector(4.5f, 3.15f, -10.98f), Mk::S(1, 0.85f, 0.3f));
	for (int32 I = 0; I < 6; ++I)
		Mk::Box(this, R, FVector(0.3f, 0.01f, 2.f), Mk::S(0.95f, 0.8f, 0.1f), FVector(2.8f + I * 0.7f, 0.025f, -9.6f))->SetRelativeRotation(FRotator(0.f, -34.f, 0.f));
	UPointLightComponent* BL = NewObject<UPointLightComponent>(this);
	BL->SetupAttachment(R);
	BL->SetRelativeLocation(Mk::G(0, 3.0f, -8.5f));
	BL->SetIntensityUnits(ELightUnits::Candelas);
	BL->SetIntensity(90.f);
	BL->SetAttenuationRadius(1000.f);
	BL->RegisterComponent();
	AddInstanceComponent(BL);
	InteriorLights.Add(BL);
	// order computer desk
	{
		AFSInteractable* Comp = SpawnAt<AFSInteractable>(GetWorld(), Mk::G(-6.5f, 0, -10.3f));
		Comp->Store = this;
		USceneComponent* CR = Comp->GetRootComponent();
		UMaterialInterface* Desk = Mk::Mat(Mk::S(0.45f, 0.32f, 0.2f), 0.6f);
		Mk::Box(Comp, CR, FVector(1.6f, 0.05f, 0.75f), Desk, FVector(0, 0.75f, 0));
		for (int32 SX = -1; SX <= 1; SX += 2) Mk::Box(Comp, CR, FVector(0.05f, 0.74f, 0.7f), Desk, FVector(SX * 0.76f, 0.37f, 0));
		Mk::Box(Comp, CR, FVector(0.6f, 0.38f, 0.04f), Mk::S(0.08f, 0.08f, 0.09f), FVector(0, 1.0f, -0.2f));
		Mk::Box(Comp, CR, FVector(0.56f, 0.33f, 0.005f), Mk::Mat(Mk::S(0.2f, 0.5f, 0.8f), 0.2f, 0.f, 2.f), FVector(0, 1.0f, -0.177f));
		Mk::Box(Comp, CR, FVector(0.45f, 0.02f, 0.15f), Mk::S(0.15f, 0.15f, 0.16f), FVector(0, 0.785f, 0.1f));
		Mk::Box(Comp, CR, FVector(0.5f, 0.06f, 0.5f), Mk::S(0.15f, 0.15f, 0.17f), FVector(-0.1f, 0.48f, 0.75f));   // chair
		Mk::Label(Comp, CR, TEXT("ORDER COMPUTER"), 0.09f, FVector(0, 1.5f, -0.2f), Mk::S(0.7f, 0.9f, 1));
		Mk::Collider(Comp, CR, FVector(1.6f, 1.4f, 0.8f), FVector(0, 0.7f, 0));
		Comp->PromptFn = [](AFSPlayer* P, const FVector&) -> FString { return P && P->Held ? TEXT("Computer (drop the box first)") : TEXT("[E] Use computer"); };
		Comp->InteractFn = [this](AFSPlayer* P, FName Action, const FVector&) {
			if (Action == TEXT("interact") && P && !P->Held && Hud) Hud->OpenComputer();
		};
	}
	// storage rack
	{
		AFSInteractable* Rack = SpawnAt<AFSInteractable>(GetWorld(), StorageRackPos);
		Rack->Store = this;
		USceneComponent* RR = Rack->GetRootComponent();
		UMaterialInterface* Steel = Mk::Mat(Mk::S(0.25f, 0.35f, 0.6f), 0.4f, 0.6f);
		UMaterialInterface* Board = Mk::Mat(Mk::S(0.55f, 0.45f, 0.3f), 0.8f);
		for (int32 SX = -1; SX <= 1; SX += 2)
			for (int32 SZ = -1; SZ <= 1; SZ += 2)
				Mk::Box(Rack, RR, FVector(0.05f, 2.4f, 0.05f), Steel, FVector(SX * 1.48f, 1.2f, SZ * 0.28f));
		for (int32 L = 0; L < 4; ++L) Mk::Box(Rack, RR, FVector(3.f, 0.03f, 0.6f), Board, FVector(0, 0.2f + L * 0.6f, 0));
		StorageVis = Mk::Node(Rack, RR);
		Mk::Label(Rack, RR, TEXT("STORAGE"), 0.13f, FVector(0, 2.85f, 0.31f), Mk::S(1, 0.8f, 0.4f));
		Mk::Collider(Rack, RR, FVector(3.f, 2.1f, 0.6f), FVector(0, 1.05f, 0));
		Rack->PromptFn = [this](AFSPlayer* P, const FVector&) -> FString {
			if (!P || !P->Held) return FString::Printf(TEXT("[E] Open storage (%d items stored)"), BackstockTotal());
			if (P->Held->Type == TEXT("product")) return TEXT("[E] Put ") + P->Held->Title() + TEXT(" into storage");
			return TEXT("Only products can go in storage");
		};
		Rack->InteractFn = [this](AFSPlayer* P, FName Action, const FVector&) {
			if (Action != TEXT("interact") || !P) return;
			UFSGame* G2 = UFSGame::Get(this);
			if (!P->Held) { if (Hud) Hud->OpenStorage(); }
			else if (P->Held->Type == TEXT("product"))
			{
				G2->Backstock.FindOrAdd(P->Held->Id) += P->Held->Count;
				G2->Notify(TEXT("Stored ") + P->Held->Title(), FLinearColor(0.7f, 0.9f, 1));
				P->ReleaseHeld();
				RefreshStorageVis();
			}
		};
	}
	RefreshStorageVis();
}

int32 AFSStore::BackstockTotal() const
{
	int32 N = 0;
	for (const auto& B : UFSGame::Get(this)->Backstock) N += B.Value;
	return N;
}

void AFSStore::RefreshStorageVis()
{
	if (!StorageVis) return;
	Mk::ClearChildren(StorageVis);
	AActor* Owner = StorageVis->GetOwner();
	int32 N = 0;
	for (const auto& B : UFSGame::Get(this)->Backstock)
	{
		const FFSProduct* P = Cat().Products.Find(B.Key);
		if (B.Value <= 0 || !P) continue;
		const int32 Count = FMath::Clamp(FMath::CeilToInt((float)B.Value / P->Box), 1, 3);
		for (int32 K = 0; K < Count && N < 28; ++K, ++N)
		{
			const int32 Lvl = N / 7;
			const float X = -1.25f + (N % 7) * 0.42f;
			Mk::Box(Owner, StorageVis, FVector(0.36f, 0.3f, 0.4f), Mk::Mat(Mk::S(0.72f, 0.55f, 0.35f), 0.85f), FVector(X, 0.37f + Lvl * 0.6f, 0));
			Mk::Box(Owner, StorageVis, FVector(0.365f, 0.07f, 0.405f), P->Color, FVector(X, 0.31f + Lvl * 0.6f, 0));
		}
	}
}

// ================================================================== fixtures
AActor* AFSStore::SpawnFixture(TSharedPtr<FFSFixtureData> F)
{
	UFSGame* G = UFSGame::Get(this);
	FFSSlot S;
	if (!Cat().SlotById(G->Expansion, F->Slot, S)) return nullptr;
	if (F->bTank)
	{
		AFSTank* T = SpawnAt<AFSTank>(GetWorld(), Mk::G(S.Pos), Mk::Yaw(S.Rot));
		T->Setup(this, F);
		Tanks.Add(T);
		G->TrackMax(TEXT("tanks_owned"), Tanks.Num());
		return T;
	}
	AFSShelf* Sh = SpawnAt<AFSShelf>(GetWorld(), Mk::G(S.Pos), Mk::Yaw(S.Rot));
	Sh->Setup(this, F);
	Shelves.Add(Sh);
	return Sh;
}

bool AFSStore::SlotTaken(const FString& Id) const
{
	for (const TSharedPtr<FFSFixtureData>& F : UFSGame::Get(this)->Fixtures) if (F->Slot == Id) return true;
	return false;
}

void AFSStore::RebuildMarkers()
{
	for (AFSInteractable* M : Markers) if (M) M->Destroy();
	Markers.Empty();
	if (!Player || !Player->Held || Player->Held->Type != TEXT("fixture")) return;
	UFSGame* G = UFSGame::Get(this);
	for (const FFSSlot& S : Cat().GetSlots(G->Expansion))
	{
		if (SlotTaken(S.Id)) continue;
		AFSInteractable* M = SpawnAt<AFSInteractable>(GetWorld(), Mk::G(S.Pos), Mk::Yaw(S.Rot));
		M->Store = this;
		Mk::Box(M, M->GetRootComponent(), FVector(1.6f, 0.04f, 0.55f), Mk::Mat(Mk::S(0.3f, 1.f, 0.5f), 0.5f, 0.f, 1.5f), FVector(0, 0.03f, 0));
		Mk::Box(M, M->GetRootComponent(), FVector(0.1f, 0.05f, 0.3f), Mk::Mat(Mk::S(0.3f, 1.f, 0.5f), 0.5f, 0.f, 2.f), FVector(0, 0.05f, 0.4f));
		UBoxComponent* B = Mk::Collider(M, M->GetRootComponent(), FVector(1.6f, 1.2f, 0.6f), FVector(0, 0.6f, 0), false, false);
		B->SetCollisionResponseToAllChannels(ECR_Ignore);
		B->SetCollisionResponseToChannel(ECC_Visibility, ECR_Block);
		const FString Sid = S.Id;
		M->PromptFn = [](AFSPlayer* P, const FVector&) -> FString { return P && P->Held ? TEXT("[E] Build ") + P->Held->Title() + TEXT(" here") : FString(); };
		M->InteractFn = [this, Sid](AFSPlayer* P, FName Action, const FVector&) {
			if (Action == TEXT("interact") && P) PlaceFixture(Sid, P->Held);
		};
		Markers.Add(M);
	}
}

void AFSStore::PlaceFixture(const FString& SlotId, AFSBox* Box)
{
	if (SlotTaken(SlotId) || !Box) return;
	UFSGame* G = UFSGame::Get(this);
	const FString Type = Box->Id;
	const FFSFixture* Spec = Cat().Fixtures.Find(Type);
	if (!Spec) return;
	TSharedPtr<FFSFixtureData> F = MakeShared<FFSFixtureData>();
	F->Uid = G->NextUid();
	F->Type = Type;
	F->Slot = SlotId;
	F->bTank = Spec->IsTank();
	if (F->bTank) F->Tank = G->NewTankData(Type);
	else F->Slots = G->NewShelfSlots(Type);
	G->Fixtures.Add(F);
	SpawnFixture(F);
	Player->ReleaseHeld();
	G->Notify(FString::Printf(TEXT("Built %s!"), *Spec->Name), FLinearColor(0.6f, 1, 0.7f));
	RebuildNav();
}

void AFSStore::PackFixture(AActor* Node)
{
	UFSGame* G = UFSGame::Get(this);
	TSharedPtr<FFSFixtureData> F;
	FVector Front = Node->GetActorLocation();
	if (AFSTank* T = Cast<AFSTank>(Node))
	{
		if (T->TD().Fish.Num() > 0)
		{
			G->Notify(TEXT("Move or sell all fish before packing up this tank."), FLinearColor(1, 0.7f, 0.4f));
			return;
		}
		while (!T->RemoveLastItem().IsEmpty()) {}
		F = T->FData;
		Front = T->ApproachPoint();
		Tanks.Remove(T);
	}
	else if (AFSShelf* S = Cast<AFSShelf>(Node))
	{
		// everything stocked goes back into product boxes, dropped in front of the shelf
		TMap<FString, int32> Totals;
		for (FFSShelfSlot& Sl : S->Slots())
		{
			if (!Sl.Pid.IsEmpty() && Sl.Count > 0) Totals.FindOrAdd(Sl.Pid) += Sl.Count;
			Sl.Count = 0;
		}
		Front = S->ApproachPoint();
		int32 K = 0;
		for (const auto& Tt : Totals)
		{
			int32 Left = Tt.Value;
			const int32 Per = FMath::Max(1, Cat().Products.Contains(Tt.Key) ? Cat().Products[Tt.Key].Box : 1);
			while (Left > 0)
			{
				const int32 N = FMath::Min(Left, Per);
				Left -= N;
				FFSBoxSave C; C.Type = TEXT("product"); C.Id = Tt.Key; C.Count = N;
				SpawnBox(C, Front + FVector(((K % 4) * 0.5f - 0.75f) * 100.f, 0.f, 40.f + (K / 4) * 50.f));
				++K;
			}
		}
		if (K > 0) G->Notify(FString::Printf(TEXT("Boxed up the shelf's stock into %d box%s."), K, K == 1 ? TEXT("") : TEXT("es")), FLinearColor(0.7f, 0.9f, 1));
		F = S->FData;
		Shelves.Remove(S);
	}
	if (!F.IsValid()) return;
	G->Fixtures.Remove(F);
	Node->Destroy();
	FFSBoxSave C; C.Type = TEXT("fixture"); C.Id = F->Type; C.Count = 1;
	SpawnBox(C, Front + FVector(0, 0, 60.f));
	G->Notify(FString::Printf(TEXT("Packed up %s."), *Cat().ItemName(F->Type)), FLinearColor(0.7f, 0.9f, 1));
	RebuildNav();
}

// ================================================================== boxes & deliveries
AFSBox* AFSStore::SpawnBox(const FFSBoxSave& C, const FVector& UEPos)
{
	AFSBox* B = SpawnAt<AFSBox>(GetWorld(), UEPos, FRotator(0.f, FMath::FRandRange(-12.f, 12.f), 0.f));
	B->Setup(this, C);
	Boxes.Add(B);
	return B;
}

void AFSStore::OnBoxGone(AFSBox* Box)
{
	Boxes.Remove(Box);
	if (Player && Player->Held == Box)
	{
		Player->Held = nullptr;
		OnHeldChanged();
	}
}

void AFSStore::OnHeldChanged() { RebuildMarkers(); }

void AFSStore::CheckDeliveries()
{
	if (Truck && IsValid(Truck)) return;
	UFSGame* G = UFSGame::Get(this);
	for (int32 I = 0; I < G->PendingOrders.Num(); ++I)
	{
		const FFSOrder& O = G->PendingOrders[I];
		if (G->Day > O.ArriveDay || (G->Day == O.ArriveDay && G->Minutes >= O.ArriveMin))
		{
			const FFSOrder Copy = O;
			G->PendingOrders.RemoveAt(I);
			SendTruck(Copy);
			return;
		}
	}
}

void AFSStore::SendTruck(const FFSOrder& Order)
{
	Truck = SpawnAt<AFSTruck>(GetWorld(), Mk::G(-60, 0, TRUCK_Z));
	Truck->Setup(TRUCK_Z, DOCK_X);
	Truck->OnUnloaded = [this, Order]() { Unload(Order); };
	UFSGame::Get(this)->Notify(TEXT("A delivery truck is arriving at the back door!"), FLinearColor(0.6f, 0.85f, 1));
}

void AFSStore::Unload(const FFSOrder& Order)
{
	int32 I = 0;
	for (const FFSOrderItem& It : Order.Items)
		for (int32 K = 0; K < It.Count; ++K)
		{
			const float X = 2.7f + (I % 6) * 0.65f;
			const float Z = -10.4f + (float)((I / 6) % 4) * 0.6f;
			const float Y = 0.4f + (float)(I / 24) * 0.5f;
			int32 Cnt = 1;
			if (It.Type == TEXT("product") && Cat().Products.Contains(It.Id)) Cnt = Cat().Products[It.Id].Box;
			else if (It.Type == TEXT("fish") && Cat().Fish.Contains(It.Id)) Cnt = Cat().Fish[It.Id].Batch;
			FFSBoxSave C; C.Type = It.Type; C.Id = It.Id; C.Count = Cnt; C.bDelivery = true;
			SpawnBox(C, Mk::G(X, Y, Z));
			++I;
		}
	UFSGame::Get(this)->Notify(FString::Printf(TEXT("Delivery unloaded in the back room (%d boxes)."), I), FLinearColor(0.6f, 1, 0.7f));
}

// ================================================================== staff
void AFSStore::RefreshStaff()
{
	for (AFSEmployee* E : Staff) if (E) E->Destroy();
	Staff.Empty();
	if (Register) Register->Cashier = nullptr;
	StockClaims.Empty();
	for (AFSTank* T : Tanks) if (T) T->ClaimedBy = nullptr;
	int32 I = 0;
	for (const FFSEmployee& E : UFSGame::Get(this)->Employees)
	{
		AFSEmployee* N = SpawnAt<AFSEmployee>(GetWorld(), Mk::G(-2.f + I * 0.8f, 0, -7.5f));
		N->Setup(this, E);
		Staff.Add(N);
		++I;
	}
}

AFSEmployee::FTask AFSStore::FindTankTask(AFSEmployee* Emp)
{
	UFSGame* G = UFSGame::Get(this);
	AFSEmployee::FTask Best;
	int32 BestP = 0;
	for (AFSTank* T : Tanks)
	{
		if (!T || (T->ClaimedBy && T->ClaimedBy != Emp && IsValid(T->ClaimedBy))) continue;
		int32 P = 0;
		FName Kind;
		FString Label;
		if (T->DeadCount() > 0) { P = 6; Kind = TEXT("dead"); Label = TEXT("Removing dead fish"); }
		else if (T->SickCount() > 0 && T->TD().Medicated <= 0.f && G->Backstock.FindRef(TEXT("medicine")) > 0) { P = 5; Kind = TEXT("medicine"); Label = TEXT("Treating sick fish"); }
		else if (T->AvgHunger() > 40.f) { P = 4; Kind = TEXT("feed"); Label = TEXT("Feeding fish"); }
		else if (T->Quality() < 75.f && !G->bWaterOff) { P = 3; Kind = TEXT("water"); Label = TEXT("Changing water"); }
		else if (T->TD().Algae > 20.f) { P = 2; Kind = TEXT("scrub"); Label = TEXT("Scrubbing algae"); }
		if (P > BestP)
		{
			BestP = P;
			Best = AFSEmployee::FTask();
			Best.Kind = Kind;
			Best.Label = Label;
			Best.Tank = T;
		}
	}
	if (Best.IsValid()) Best.Tank->ClaimedBy = Emp;
	return Best;
}

FVector AFSStore::AquaristRestPoint() const { return StoragePoint + FVector(130.f, 30.f, 0.f); }

AFSTank* AFSStore::TankForFish(const FString& Sp, AFSEmployee* Emp)
{
	const FFSFish* F = Cat().Fish.Find(Sp);
	if (!F) return nullptr;
	AFSTank* Best = nullptr;
	float BestS = -1e9f;
	for (AFSTank* T : Tanks)
	{
		if (!T || (T->ClaimedBy && T->ClaimedBy != Emp && IsValid(T->ClaimedBy))) continue;
		if (!T->CanAddFish(Sp).IsEmpty() || T->Bioload() + F->Size > T->Spec->Cap) continue;
		float S = T->Spec->Cap - T->Bioload();
		if (T->SpeciesCounts().Contains(Sp)) S += 1000.f;
		if (S > BestS) { BestS = S; Best = T; }
	}
	return Best;
}

AFSEmployee::FTask AFSStore::FindFishBoxTask(AFSEmployee* Emp)
{
	AFSEmployee::FTask Task;
	const double Now = FPlatformTime::Seconds();
	for (AFSBox* B : Boxes)
	{
		if (!B || !IsValid(B) || B->Type != TEXT("fish") || (Player && Player->Held == B) || B->Count <= 0) continue;
		if (B->ClaimedBy && B->ClaimedBy != Emp && IsValid(B->ClaimedBy)) continue;
		if (Now < B->NoRoomUntil) continue;
		AFSTank* T = TankForFish(B->Id, Emp);
		if (!T) continue;
		B->ClaimedBy = Emp;
		T->ClaimedBy = Emp;
		Task.Kind = TEXT("fishbox");
		Task.Box = B;
		Task.Tank = T;
		Task.Label = TEXT("Restocking");
		return Task;
	}
	return Task;
}

AFSEmployee::FTask AFSStore::FindStockTask(AFSEmployee* Emp)
{
	UFSGame* G = UFSGame::Get(this);
	AFSEmployee::FTask Task;
	// 1) top up labelled slots that are running low from the storage rack
	for (AFSShelf* S : Shelves)
	{
		if (!S) continue;
		for (int32 I = 0; I < S->Slots().Num(); ++I)
		{
			const FFSShelfSlot& Sl = S->Slots()[I];
			if (Sl.Pid.IsEmpty()) continue;
			const FString Key = FString::Printf(TEXT("%d_%d"), S->FData->Uid, I);
			if (StockClaims.Contains(Key)) continue;
			const int32 Cap = Cat().SlotCapacity(Sl.Pid);
			if (Sl.Count < Cap * 0.5f && G->Backstock.FindRef(Sl.Pid) > 0)
			{
				StockClaims.Add(Key);
				Task.Kind = TEXT("stock"); Task.Shelf = S; Task.Slot = I; Task.Pid = Sl.Pid; Task.Qty = Cap - Sl.Count;
				return Task;
			}
		}
	}
	// 2) delivery boxes left lying around: carry them to the storage rack
	for (AFSBox* B : Boxes)
	{
		if (!B || !IsValid(B) || B->ClaimedBy || B->Type != TEXT("product") || !B->bDelivery || B->Count <= 0) continue;
		if (!Cat().Products.Contains(B->Id)) continue;
		B->ClaimedBy = Emp;
		Task.Kind = TEXT("haul");
		Task.Box = B;
		return Task;
	}
	// 3) products in storage that aren't on any shelf yet: put them in an empty slot
	TSet<FString> OnShelf;
	for (AFSShelf* S : Shelves) if (S) for (const FFSShelfSlot& Sl : S->Slots()) if (!Sl.Pid.IsEmpty()) OnShelf.Add(Sl.Pid);
	for (const auto& BS : G->Backstock)
	{
		if (OnShelf.Contains(BS.Key) || BS.Value <= 0 || !Cat().Products.Contains(BS.Key)) continue;
		for (AFSShelf* S : Shelves)
		{
			if (!S) continue;
			for (int32 I = 0; I < S->Slots().Num(); ++I)
			{
				const FString Key = FString::Printf(TEXT("%d_%d"), S->FData->Uid, I);
				if (S->Slots()[I].Pid.IsEmpty() && !StockClaims.Contains(Key))
				{
					StockClaims.Add(Key);
					Task.Kind = TEXT("stock"); Task.Shelf = S; Task.Slot = I; Task.Pid = BS.Key; Task.Qty = Cat().SlotCapacity(BS.Key);
					return Task;
				}
			}
		}
	}
	return Task;
}

void AFSStore::DoTankTask(const AFSEmployee::FTask& Task)
{
	UFSGame* G = UFSGame::Get(this);
	AFSTank* T = Task.Tank.Get();
	if (!T) return;
	if (Task.Kind == TEXT("dead")) T->RemoveDead();
	else if (Task.Kind == TEXT("medicine"))
	{
		int32& M = G->Backstock.FindOrAdd(TEXT("medicine"));
		if (M > 0)
		{
			M--;
			T->Treat();
		}
		if (M <= 0) G->Backstock.Remove(TEXT("medicine"));
		RefreshStorageVis();
	}
	else if (Task.Kind == TEXT("feed")) T->Feed();
	else if (Task.Kind == TEXT("water")) T->WaterChange();
	else if (Task.Kind == TEXT("scrub")) T->Scrub();
}

// ================================================================== customers
AFSShelf* AFSStore::FindShelfWith(const FString& Pid, int32& OutSlot) const
{
	TArray<TPair<AFSShelf*, int32>> Opts;
	for (AFSShelf* S : Shelves)
	{
		if (!S) continue;
		const int32 I = S->SlotWith(Pid);
		if (I >= 0) Opts.Add({S, I});
	}
	if (Opts.Num() == 0) { OutSlot = -1; return nullptr; }
	const auto& P = Opts[FMath::RandRange(0, Opts.Num() - 1)];
	OutSlot = P.Value;
	return P.Key;
}

AFSTank* AFSStore::FindTankWith(const FString& Sp) const
{
	TArray<AFSTank*> Opts;
	for (AFSTank* T : Tanks) if (T && T->SpeciesCounts(true).FindRef(Sp) > 0) Opts.Add(T);
	return Opts.Num() ? Opts[FMath::RandRange(0, Opts.Num() - 1)] : nullptr;
}

TArray<FFSWant> AFSStore::AvailableItems() const
{
	TArray<FFSWant> Out;
	TSet<FString> Seen;
	for (AFSShelf* S : Shelves)
		if (S) for (const FFSShelfSlot& Sl : S->Slots())
			if (!Sl.Pid.IsEmpty() && Sl.Count > 0 && !Seen.Contains(Sl.Pid)) { Seen.Add(Sl.Pid); Out.Add({TEXT("product"), Sl.Pid, 1}); }
	for (AFSTank* T : Tanks)
		if (T) for (const auto& SC : T->SpeciesCounts(true))
			if (!Seen.Contains(SC.Key)) { Seen.Add(SC.Key); Out.Add({TEXT("fish"), SC.Key, 1}); }
	return Out;
}

FFSWant AFSStore::RandomDemand() const
{
	UFSGame* G = UFSGame::Get(this);
	TArray<FString> L;
	if (FMath::FRand() < 0.5f)
	{
		for (const FString& K : Cat().FishOrder)
			if (G->IsUnlocked(Cat().Fish[K].Lic) && !Cat().Fish[K].bShark) L.Add(K);
		return {TEXT("fish"), L.Num() ? L[FMath::RandRange(0, L.Num() - 1)] : FString(TEXT("guppy")), 1};
	}
	for (const FString& K : Cat().ProductOrder) if (G->IsUnlocked(Cat().Products[K].Lic)) L.Add(K);
	return {TEXT("product"), L.Num() ? L[FMath::RandRange(0, L.Num() - 1)] : FString(TEXT("flakes")), 1};
}

TArray<FFSWant> AFSStore::MakeWants() const
{
	const TArray<FFSWant> Avail = AvailableItems();
	int32 N = 1;
	const float R = FMath::FRand();
	if (R > 0.55f) N = 2;
	if (R > 0.85f) N = 3;
	TArray<FFSWant> Wants;
	for (int32 I = 0; I < N; ++I)
	{
		FFSWant W = (Avail.Num() > 0 && FMath::FRand() < 0.85f) ? Avail[FMath::RandRange(0, Avail.Num() - 1)] : RandomDemand();
		bool bDup = false;
		for (const FFSWant& O : Wants) if (O.Id == W.Id) bDup = true;
		if (bDup) continue;
		if (W.Kind == TEXT("fish"))
		{
			const FFSFish* FP = Cat().Fish.Find(W.Id);
			if (!FP) continue;
			const FFSFish& F = *FP;
			W.Qty = F.bSchool ? FMath::RandRange(2, 6) : FMath::RandRange(1, 2);
			if (F.bShark || F.Size >= 4.f) W.Qty = 1;
		}
		else if (Cat().Products.Contains(W.Id)) W.Qty = FMath::FRand() < 0.2f ? 2 : 1;
		else continue;
		Wants.Add(W);
	}
	return Wants;
}

void AFSStore::SpawnCustomer()
{
	const float Side = FMath::FRand() < 0.5f ? -1.f : 1.f;
	const FVector Pos = Mk::G(Side * FMath::FRandRange(8.f, 14.f) + (RightX() - 8.f) * (Side > 0 ? 0.5f : 0.f), 0, FMath::FRandRange(8.5f, 10.f));
	AFSCustomer* C = SpawnAt<AFSCustomer>(GetWorld(), Pos);
	C->Setup(this, MakeWants());
	Customers.Add(C);
}

void AFSStore::CustomerLeft(AFSCustomer* C) { Customers.Remove(C); }

float AFSStore::CustomerRate() const
{
	UFSGame* G = UFSGame::Get(this);
	const int32 Kinds = AvailableItems().Num();
	float R = 2.f + G->Reputation / 25.f + 1.6f * G->UpgradeLevel(TEXT("advertising")) + 1.2f * G->Expansion;
	R += FMath::Min(G->Followers / 250.f, 2.5f);   // FinFeed followers come to visit
	R *= FMath::Clamp(0.4f + Kinds * 0.12f, 0.4f, 1.4f);
	R *= G->WeatherMult();
	const float M = G->Minutes;
	if ((M > 11.5f * 60 && M < 13.5f * 60) || (M > 16.5f * 60 && M < 18.5f * 60)) R *= 1.4f;   // rush hours
	return R;
}

// ================================================================== FinFeed
void AFSStore::CustomerLeftStore(AFSCustomer* C)
{
	UFSGame* G = UFSGame::Get(this);
	if (C->Cart.Num() == 0 && C->Complaints.Num() == 0) return;
	int32 Stars = 5;
	for (const FString& R : C->Complaints)
		Stars -= (R == TEXT("Wrong change") || R == TEXT("Dirty tanks") || R == TEXT("Dead fish on display") || R == TEXT("Sick fish")) ? 2 : 1;
	if (C->bPerfectChange && Stars < 5) ++Stars;
	AFSTank* Fav = nullptr;
	for (const FFSCartItem& It : C->Cart) if (It.Kind == TEXT("fish")) { Fav = FindTankWith(It.Id); break; }
	if (!Fav && Tanks.Num() > 0) Fav = Tanks[FMath::RandRange(0, Tanks.Num() - 1)];
	if (Fav && Fav->TD().Plants.Num() + Fav->TD().Decor.Num() >= 5 && Fav->Quality() > 70.f) ++Stars;
	if (G->Reputation < 30.f) --Stars;
	const bool bStylish = G->DecorScore() >= 6;
	if (bStylish && Stars < 5 && FMath::FRand() < 0.4f) ++Stars;
	Stars = FMath::Clamp(Stars, 1, 5);
	// unhappy people almost always post; happy ones sometimes
	const float Chance = Stars <= 2 ? 0.85f : 0.3f + G->Followers / 4000.f;
	if (FMath::FRand() > FMath::Min(Chance, Stars > 2 ? 0.75f : 0.9f)) return;

	static const TCHAR* First[] = {TEXT("fish"), TEXT("reef"), TEXT("tank"), TEXT("guppy"), TEXT("betta"), TEXT("aqua"), TEXT("coral"), TEXT("neon"), TEXT("shrimp"), TEXT("pleco")};
	static const TCHAR* Second[] = {TEXT("lover"), TEXT("mom"), TEXT("dad"), TEXT("keeper"), TEXT("nerd"), TEXT("queen"), TEXT("king"), TEXT("fan"), TEXT("life"), TEXT("addict")};
	FFSPost P;
	P.Id = G->NextUid();
	P.User = FString(First[FMath::RandRange(0, 9)]) + (FMath::FRand() < 0.5f ? TEXT("_") : TEXT("")) + Second[FMath::RandRange(0, 9)];
	if (FMath::FRand() < 0.6f) P.User += FString::FromInt(FMath::RandRange(1, 99));
	P.Stars = Stars;
	P.Day = G->Day;
	P.Min = G->Minutes;
	static const TCHAR* Cols[] = {TEXT("e57373"), TEXT("64b5f6"), TEXT("81c784"), TEXT("ffb74d"), TEXT("ba68c8"), TEXT("4db6ac")};
	P.Color = Cols[FMath::RandRange(0, 5)];
	// review text
	TArray<FString> Lines;
	FString FishName, ItemName;
	for (const FFSCartItem& It : C->Cart)
	{
		if (It.Kind == TEXT("fish") && FishName.IsEmpty()) FishName = FString::Printf(TEXT("%d %s"), It.Qty, *Cat().ItemName(It.Id));
		if (It.Kind == TEXT("product") && ItemName.IsEmpty()) ItemName = Cat().ItemName(It.Id);
	}
	if (Stars >= 4)
	{
		if (!FishName.IsEmpty()) Lines.Add(FString::Printf(TEXT("Just brought home %s from %s!"), *FishName, *G->StoreName));
		else if (!ItemName.IsEmpty()) Lines.Add(FString::Printf(TEXT("Grabbed %s at %s. Friendly place."), *ItemName, *G->StoreName));
	}
	else Lines.Add(FString::Printf(TEXT("Went to %s today..."), *G->StoreName));
	auto Why = [](const FString& R) -> FString {
		if (R == TEXT("Prices too high")) return TEXT("Prices are way too high.");
		if (R == TEXT("Out of stock")) return TEXT("Half the shelves were empty.");
		if (R == TEXT("Fish out of stock")) return TEXT("They didn't have the fish I wanted.");
		if (R == TEXT("Dirty tanks")) return TEXT("Some tanks were green and filthy. Clean your tanks!");
		if (R == TEXT("Dead fish on display")) return TEXT("There were DEAD fish floating in a display tank. Gross.");
		if (R == TEXT("Sick fish")) return TEXT("The fish looked sick. Wouldn't buy here.");
		if (R == TEXT("Long checkout lines")) return TEXT("Waited forever at the register.");
		if (R == TEXT("Wrong change")) return TEXT("Cashier gave me the wrong change!!");
		return TEXT("Something felt off.");
	};
	for (const FString& R : C->Complaints) Lines.Add(Why(R));
	if (Fav && Stars >= 4)
	{
		const TMap<FString, int32> Fry = Fav->FryCounts();
		if (Fry.Num() > 0) for (const auto& F : Fry) { Lines.Add(FString::Printf(TEXT("They have baby %s swimming around, so cute!"), *Cat().ItemName(F.Key))); break; }
		else if (Fav->TD().Plants.Num() >= 3) Lines.Add(TEXT("The planted tanks are gorgeous."));
	}
	if (bStylish && Stars >= 4 && FMath::FRand() < 0.35f) Lines.Add(TEXT("Love how the store looks, too!"));
	static const TCHAR* Tags[] = {TEXT("#fishkeeping"), TEXT("#aquarium"), TEXT("#fishtank"), TEXT("#plantedtank"), TEXT("#localfishstore"), TEXT("#tankgoals")};
	Lines.Add(Stars <= 2 ? TEXT("#disappointed") : Tags[FMath::RandRange(0, 5)]);
	P.Text = FString::Join(Lines, TEXT(" "));
	PendingPosts.Add({P, FMath::FRandRange(15.f, 45.f)});
}

void AFSStore::SocialTick(float Dt)
{
	UFSGame* G = UFSGame::Get(this);
	auto AddFollowers = [G](int32 N) { G->Followers = FMath::Max(0, G->Followers + N); G->TrackMax(TEXT("followers"), G->Followers); };
	for (int32 I = PendingPosts.Num() - 1; I >= 0; --I)
	{
		PendingPosts[I].Delay -= Dt;
		if (PendingPosts[I].Delay > 0.f) continue;
		FFSPost P = PendingPosts[I].Post;
		PendingPosts.RemoveAt(I);
		P.Likes = FMath::RandRange(0, 2 + (int32)(G->Followers * 0.02f * P.Stars / 5.f));
		G->Posts.Insert(P, 0);
		if (G->Posts.Num() > 60) G->Posts.SetNum(60);
		AddFollowers((P.Stars - 3) * FMath::RandRange(1, 4));
		G->ChangeRep(P.Stars >= 4 ? 0.4f : (P.Stars <= 2 ? -0.8f : 0.f));
		if (P.Stars == 5) G->Track(TEXT("five_star"));
		G->Notify(FString::Printf(TEXT("New FinFeed review: %d stars from @%s"), P.Stars, *P.User), P.Stars >= 4 ? FLinearColor(0.6f, 1, 0.7f) : FLinearColor(1, 0.6f, 0.5f));
	}
	// other people like posts over time, more with more followers and better reviews
	LikeT -= Dt;
	if (LikeT <= 0.f)
	{
		LikeT = 6.f;
		for (int32 I = 0; I < FMath::Min(G->Posts.Num(), 10); ++I)
		{
			FFSPost& P = G->Posts[I];
			if (G->Day - P.Day > 2) continue;
			const float Weight = P.bOwn ? P.Score / 2.f : (float)P.Stars;
			const int32 Gain = FMath::RandRange(0, (int32)(1 + G->Followers * 0.004f * Weight));
			P.Likes += Gain;
			if (Gain > 0 && Weight >= 4.f && FMath::FRand() < 0.3f) AddFollowers(1);
		}
	}
}

void AFSStore::ToggleLike(int32 Index)
{
	UFSGame* G = UFSGame::Get(this);
	if (!G->Posts.IsValidIndex(Index)) return;
	FFSPost& P = G->Posts[Index];
	P.bLiked = !P.bLiked;
	P.Likes += P.bLiked ? 1 : -1;
	if (P.bLiked) G->Track(TEXT("likes_given"));
}

float AFSStore::AverageRating() const
{
	float S = 0;
	int32 N = 0;
	for (const FFSPost& P : UFSGame::Get(this)->Posts) if (!P.bOwn) { S += P.Stars; ++N; }
	return N ? S / N : 0.f;
}

int32 AFSStore::ReviewCount() const
{
	int32 N = 0;
	for (const FFSPost& P : UFSGame::Get(this)->Posts) if (!P.bOwn) ++N;
	return N;
}

void AFSStore::PublishOwnPost(AFSTank* T, const FString& Caption)
{
	UFSGame* G = UFSGame::Get(this);
	if (!T) return;
	// clean, decorated tanks full of fish earn the most likes and followers; posting too often wears people out
	float Score = FMath::Clamp(T->LivingCount() / 6.f, 0.f, 3.f) + FMath::Min(T->TD().Plants.Num() + T->TD().Decor.Num(), 8) * 0.4f
		+ T->Quality() / 50.f - (T->DeadCount() > 0 ? 3.f : 0.f) - T->TD().Algae / 40.f;
	int32 Today = 0;
	for (const FFSPost& P : G->Posts) if (P.bOwn && P.Day == G->Day) ++Today;
	Score = FMath::Clamp(Score - Today * 1.5f, 0.f, 10.f);
	FFSPost P;
	P.Id = G->NextUid();
	P.User = G->StoreName.Replace(TEXT(" "), TEXT("")).ToLower();
	P.bOwn = true;
	P.Score = Score;
	P.Stars = 5;
	P.Day = G->Day;
	P.Min = G->Minutes;
	P.Text = Caption;
	P.Likes = FMath::RandRange(0, 2) + (int32)(G->Followers * 0.03f * Score / 5.f);
	G->Posts.Insert(P, 0);
	const int32 Gain = FMath::RoundToInt(Score * FMath::FRandRange(0.6f, 1.6f)) - Today;
	G->Followers = FMath::Max(0, G->Followers + Gain);
	G->TrackMax(TEXT("followers"), G->Followers);
	G->Track(TEXT("own_posts"));
	G->Notify(FString::Printf(TEXT("Posted on FinFeed! %+d followers"), Gain), FLinearColor(0.6f, 0.9f, 1));
}

// ================================================================== main loop
void AFSStore::Tick(float Dt)
{
	Super::Tick(Dt);
	if (!bWorldReady) return;
	UFSGame* G = UFSGame::Get(this);
	const float Before = G->Minutes;
	if (!(Hud && Hud->IsReportOpen())) G->Advance(Dt);
	const float Hours = (G->Minutes - Before) / 60.f;
	if (Hours > 0.f) for (AFSTank* T : Tanks) if (T) T->Sim(Hours);
	// auto feeders
	const int32 Mi = (int32)G->Minutes;
	if (G->UpgradeLevel(TEXT("auto_feeders")) > 0 && Mi != LastFeedCheck)
	{
		if (Mi == 9 * 60 || Mi == 17 * 60) for (AFSTank* T : Tanks) if (T) T->Feed();
		LastFeedCheck = Mi;
	}
	CheckDeliveries();
	// customers
	if (G->bStoreOpen && !G->bLockedOut)
	{
		SpawnT -= Dt;
		if (SpawnT <= 0.f)
		{
			SpawnT = 60.f * G->SecPerGameMin / CustomerRate() * FMath::FRandRange(0.6f, 1.4f);
			if (Customers.Num() < 5 + 3 * G->Expansion) SpawnCustomer();
		}
	}
	for (int32 I = Customers.Num() - 1; I >= 0; --I) if (!Customers[I] || !IsValid(Customers[I])) Customers.RemoveAt(I);
	// closing: once the last shopper is gone, the end-of-day report
	if (G->bClosing && Customers.Num() == 0 && !bReportShown)
	{
		bReportShown = true;
		bLightsOn = false;
		if (Hud) Hud->OpenReport();
	}
	// the world follows the game state
	if (G->Expansion != LastExpansion)
	{
		LastExpansion = G->Expansion;
		BuildShell();
		RebuildMarkers();
		RebuildNav();
	}
	if (G->DecorVersion != LastDecorVersion)
	{
		LastDecorVersion = G->DecorVersion;
		BuildShell();
		RebuildNav();
	}
	if (G->StaffVersion != LastStaffVersion)
	{
		LastStaffVersion = G->StaffVersion;
		RefreshStaff();
	}
	if (SignLabel)
	{
		const FString T = G->bStoreOpen ? TEXT("OPEN") : TEXT("CLOSED");
		const FColor C = (G->bStoreOpen ? FLinearColor(0.3f, 1, 0.4f) : FLinearColor(1, 0.3f, 0.3f)).ToFColor(true);
		SignLabel->SetText(FText::FromString(T)); SignLabel->SetTextRenderColor(C);
		SignLabelOut->SetText(FText::FromString(T)); SignLabelOut->SetTextRenderColor(C);
	}
	AnimateDoors(Dt);
	UpdateDaylight();
	TankAlerts();
	SocialTick(Dt);
}

void AFSStore::AnimateDoors(float Dt)
{
	// the automatic doors slide open when anyone is near
	const FVector Door = Mk::G(0, 0, 6.1f);
	bool bNear = Player && FVector::Dist2D(Player->GetActorLocation(), Door) < 250.f;
	for (AFSCustomer* C : Customers) if (C && FVector::Dist2D(C->GetActorLocation(), Door) < 250.f) bNear = true;
	DoorOpen = FMath::FInterpConstantTo(DoorOpen, bNear ? 1.f : 0.f, Dt, 1.6f);
	for (int32 I = 0; I < DoorPanels.Num(); ++I)
		if (DoorPanels[I]) DoorPanels[I]->SetRelativeLocation(Mk::G((I == 0 ? -1.f : 1.f) * (0.6f + DoorOpen * 1.1f), 0.f, 6.02f));
}

void AFSStore::UpdateDaylight()
{
	UFSGame* G = UFSGame::Get(this);
	const bool bNight = Hud && Hud->IsReportOpen();
	const float M = G->Minutes;
	const float DayT = FMath::Clamp((M - 6.f * 60.f) / (14.5f * 60.f), 0.f, 1.f);   // 0 at 6am, 1 at 8:30pm
	float Elev = FMath::Sin(DayT * PI);
	if (bNight) Elev = -0.3f;
	if (Sun)
	{
		const float Pitch = -FMath::RadiansToDegrees(FMath::Max(Elev, -0.2f) * 1.2f);
		Sun->SetActorRotation(FRotator(Pitch, 120.f - DayT * 90.f, 0.f));
		if (ULightComponent* L = Sun->GetLightComponent())
		{
			const float Storm = G->Wx().Storm;
			L->SetIntensity(FMath::Clamp(Elev * 1.4f, 0.f, 1.2f) * 8.f * FMath::Lerp(1.f, 0.15f, Storm) * (1.f - 0.5f * G->FogNow()));
			const float Dusk = FMath::Clamp(1.f - Elev * 2.5f, 0.f, 1.f);
			L->SetLightColor(FMath::Lerp(Mk::S(1, 0.97f, 0.92f), Mk::S(1.f, 0.55f, 0.3f), Dusk));
		}
	}
	if (Fog) Fog->GetComponent()->SetFogDensity(0.002f + 0.06f * G->FogNow());
	const bool bOn = bLightsOn && !G->bPowerOut;
	for (UPointLightComponent* L : InteriorLights) if (L) L->SetVisibility(bOn);
}

void AFSStore::TankAlerts()
{
	UFSGame* G = UFSGame::Get(this);
	AlertT -= GetWorld()->GetDeltaSeconds();
	if (AlertT > 0.f || !G->bStoreOpen) return;
	AlertT = 20.f;
	FString From = TEXT("Tank Monitor");
	for (const FFSEmployee& E : G->Employees) if (E.Type == TEXT("aquarist")) { From = E.Name + TEXT(" (Aquarist)"); break; }
	for (int32 I = 0; I < Tanks.Num(); ++I)
	{
		AFSTank* T = Tanks[I];
		if (!T) continue;
		for (const FString& Need : T->Needs())
		{
			const FString Key = FString::Printf(TEXT("%d:%s:%d"), T->FData->Uid, *Need, G->Day);
			if (Alerted.Contains(Key)) continue;
			Alerted.Add(Key);
			const FString Name = FString::Printf(TEXT("Tank %d (%s)"), I + 1, *Cat().ItemName(T->FData->Type).Replace(TEXT(" Display Tank"), TEXT("")));
			FString Text;
			if (Need == TEXT("DEAD FISH")) Text = FString::Printf(TEXT("There's a dead fish in %s. Please net it out before customers see!"), *Name);
			else if (Need == TEXT("SICK")) Text = FString::Printf(TEXT("Some fish in %s look sick. They need medicine."), *Name);
			else if (Need == TEXT("DIRTY")) Text = FString::Printf(TEXT("%s is getting dirty. Time for a water change."), *Name);
			else if (Need == TEXT("ALGAE")) Text = FString::Printf(TEXT("Algae is building up on the glass of %s."), *Name);
			else if (Need == TEXT("HUNGRY")) Text = FString::Printf(TEXT("The fish in %s are hungry!"), *Name);
			else if (Need == TEXT("BLEACHING")) Text = FString::Printf(TEXT("Corals in %s are bleaching. Check the reef light!"), *Name);
			if (!Text.IsEmpty()) G->TextMsg(From, Text, TEXT("alert"));
		}
	}
}

// ================================================================== day cycle & saving
void AFSStore::SleepAndStartNextDay()
{
	UFSGame* G = UFSGame::Get(this);
	for (AFSTank* T : Tanks) if (T) T->Sim(11.f, true);
	G->StartNextDay();
	bReportShown = false;
	bLightsOn = true;
	SpawnT = 3.f;
	for (AFSTank* T : Tanks) if (T) { T->RefreshVisuals(); T->RefreshEquipment(); }
	RefreshStaff();
	SaveNow();
}

void AFSStore::SaveNow()
{
	UFSGame* G = UFSGame::Get(this);
	TArray<FFSBoxSave> Bs;
	for (AFSBox* B : Boxes)
	{
		if (!B || !IsValid(B) || B->Count <= 0) continue;
		FFSBoxSave S = B->ToSave();
		if (Player && Player->Held == B)
		{
			const FVector P = Mk::ToG(Player->GetActorLocation());
			S.Pos = FVector(P.X, 0.5f, P.Z);
		}
		Bs.Add(S);
	}
	G->SaveGame(Bs);
	G->Notify(TEXT("Game saved."), FLinearColor(0.7f, 0.9f, 1));
}

void AFSStore::QuitToMenu()
{
	if (bWorldReady) SaveNow();
	UGameplayStatics::OpenLevel(this, FName(*UGameplayStatics::GetCurrentLevelName(this)));
}
