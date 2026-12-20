#pragma once
// Builds the store world and runs the moment-to-moment simulation (port of scripts/main.gd):
// shop shell, back room, street, fixtures, boxes, deliveries, customers, staff, day/night, saving.

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "FSNav.h"
#include "FSTypes.h"
#include "FSPeople.h"
#include "FSStore.generated.h"

class AFSHUD;
class AFSPlayer;
class AFSRegister;
class AFSTruck;
class AFSTank;
class AFSShelf;
class AFSBox;
class AFSInteractable;
class ADirectionalLight;
class ASkyLight;
class AExponentialHeightFog;
class UPointLightComponent;
class UTextRenderComponent;
class UStaticMeshComponent;

struct FFSPendingPost { FFSPost Post; float Delay = 20.f; };

UCLASS()
class FISHSTORE_API AFSStore : public AActor
{
	GENERATED_BODY()
public:
	AFSStore();
	virtual void BeginPlay() override;
	virtual void Tick(float Dt) override;

	static constexpr float TRUCK_Z = -14.5f;
	static constexpr float DOCK_X = 4.5f;

	UPROPERTY() TObjectPtr<AFSHUD> Hud;
	UPROPERTY() TObjectPtr<AFSPlayer> Player;
	UPROPERTY() TObjectPtr<AFSRegister> Register;
	UPROPERTY() TObjectPtr<AFSTruck> Truck;
	UPROPERTY() TArray<TObjectPtr<AFSTank>> Tanks;
	UPROPERTY() TArray<TObjectPtr<AFSShelf>> Shelves;
	UPROPERTY() TArray<TObjectPtr<AFSCustomer>> Customers;
	UPROPERTY() TArray<TObjectPtr<AFSEmployee>> Staff;
	UPROPERTY() TArray<TObjectPtr<AFSBox>> Boxes;
	FFSNavGrid Nav;
	bool bWorldReady = false;
	bool bReportShown = false;
	FVector ExitPoint, StoragePoint, StorageRackPos;   // Unreal space

	void StartGame(bool bLoad);
	float RightX() const;

	// fixtures
	bool SlotTaken(const FString& Id) const;
	void PlaceFixture(const FString& SlotId, AFSBox* Box);
	void PackFixture(AActor* Node);
	AActor* SpawnFixture(TSharedPtr<FFSFixtureData> F);

	// boxes & storage
	AFSBox* SpawnBox(const FFSBoxSave& C, const FVector& UEPos);
	void OnBoxGone(AFSBox* Box);
	void OnHeldChanged();
	void RefreshStorageVis();
	int32 BackstockTotal() const;

	// staff
	void RefreshStaff();
	AFSEmployee::FTask FindTankTask(AFSEmployee* Emp);
	AFSEmployee::FTask FindFishBoxTask(AFSEmployee* Emp);
	AFSEmployee::FTask FindStockTask(AFSEmployee* Emp);
	AFSTank* TankForFish(const FString& Sp, AFSEmployee* Emp);
	void DoTankTask(const AFSEmployee::FTask& Task);
	FVector AquaristRestPoint() const;
	TSet<FString> StockClaims;

	// customers
	AFSShelf* FindShelfWith(const FString& Pid, int32& OutSlot) const;
	AFSTank* FindTankWith(const FString& Sp) const;
	void CustomerLeft(AFSCustomer* C);
	float CustomerRate() const;

	// FinFeed
	void CustomerLeftStore(AFSCustomer* C);
	void ToggleLike(int32 PostIndex);
	float AverageRating() const;
	int32 ReviewCount() const;
	void PublishOwnPost(AFSTank* Tank, const FString& Caption);

	// day cycle
	void SleepAndStartNextDay();
	void SaveNow();
	void RebuildNav();
	void QuitToMenu();

private:
	void BuildEnvironment();
	void BuildWorld();
	void BuildOutdoors();
	void BuildShell();
	void BuildBackroom();
	void BuildPosters();
	void RebuildMarkers();
	void CheckDeliveries();
	void SendTruck(const FFSOrder& Order);
	void Unload(const FFSOrder& Order);
	void SpawnCustomer();
	TArray<FFSWant> MakeWants() const;
	FFSWant RandomDemand() const;
	TArray<FFSWant> AvailableItems() const;
	void UpdateDaylight();
	void AnimateDoors(float Dt);
	void TankAlerts();
	void SocialTick(float Dt);

	UPROPERTY() TObjectPtr<USceneComponent> ShellRoot;
	UPROPERTY() TObjectPtr<USceneComponent> BackRoot;
	UPROPERTY() TObjectPtr<USceneComponent> OutRoot;
	UPROPERTY() TObjectPtr<USceneComponent> StorageVis;
	UPROPERTY() TObjectPtr<ADirectionalLight> Sun;
	UPROPERTY() TObjectPtr<ASkyLight> Sky;
	UPROPERTY() TObjectPtr<AExponentialHeightFog> Fog;
	UPROPERTY() TArray<TObjectPtr<UPointLightComponent>> InteriorLights;
	UPROPERTY() TArray<TObjectPtr<USceneComponent>> DoorPanels;
	UPROPERTY() TArray<TObjectPtr<AFSInteractable>> ShellActors;   // sign, computer, rack: rebuilt with the shell
	UPROPERTY() TArray<TObjectPtr<AFSInteractable>> Markers;
	UPROPERTY() TObjectPtr<UTextRenderComponent> SignLabel;
	UPROPERTY() TObjectPtr<UTextRenderComponent> SignLabelOut;
	UPROPERTY() TObjectPtr<UTextRenderComponent> StoreSign;

	float SpawnT = 3.f;
	int32 LastFeedCheck = -1;
	int32 LastExpansion = -1;
	int32 LastDecorVersion = -1;
	int32 LastStaffVersion = -1;
	float DoorOpen = 0.f;
	TSet<FString> Alerted;
	float AlertT = 0.f;
	TArray<FFSPendingPost> PendingPosts;
	float LikeT = 6.f;
	bool bLightsOn = true;
};
