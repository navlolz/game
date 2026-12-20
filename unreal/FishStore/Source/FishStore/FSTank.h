#pragma once
// A display aquarium on a stand (port of scripts/world/tank.gd). Owns its fish, plants, decorations,
// equipment and the water simulation: dirt, algae, hunger, disease, plant and coral growth, breeding.

#include "CoreMinimal.h"
#include "FSInteractable.h"
#include "FSTypes.h"
#include "FSTank.generated.h"

struct FFSFixture;
class UStaticMeshComponent;
class UTextRenderComponent;
class UPointLightComponent;
class UMaterialInstanceDynamic;
class UFSGame;

UCLASS()
class FISHSTORE_API AFSTank : public AFSInteractable
{
	GENERATED_BODY()
public:
	AFSTank();
	void Setup(AFSStore* InStore, TSharedPtr<FFSFixtureData> InData);
	virtual void Tick(float Dt) override;

	static constexpr float STAND_H = 0.8f;
	TSharedPtr<FFSFixtureData> FData;
	FFSTankData& TD() const { return FData->Tank; }
	const FFSFixture* Spec = nullptr;
	float W = 1, D = 0.4f, H = 0.5f, WaterH = 0.45f;

	bool IsSalt() const;
	int32 MaxItems() const { return (int32)(W * 14.f) + 2; }
	int32 MaxDecor() const { return (int32)(W * 6.f) + 2; }
	float Bioload() const;
	float GrownBioload() const;
	int32 LivingCount() const;
	int32 DeadCount() const;
	int32 SickCount() const;
	int32 CoralCount() const;
	bool ReefLit() const;
	float AvgHunger() const;
	float Quality() const;
	TMap<FString, int32> SpeciesCounts(bool bHealthyOnly = false) const;
	TMap<FString, int32> FryCounts() const;
	FString CanAddFish(const FString& Sp) const;
	bool AddFish(const FString& Sp);
	int32 TakeFish(const FString& Sp, int32 N);
	int32 RemoveDead();
	bool AddPlant(const FString& Id);
	bool AddDecor(const FString& Id);
	FString RemoveLastItem();
	void Feed(const FString& Pid = FString());
	void Scrub();
	bool WaterChange();
	void Treat() { TD().Medicated = 24.f; RefreshVisuals(); }
	FString Install(const FString& Pid);
	void Sim(float Hours, bool bNight = false);
	TArray<FString> Needs() const;
	FString BreedBlock(const FString& Sp) const;
	FString BreedingText(const FString& Sp) const;
	float CourtHours(const FString& Sp, float Q = -1.f) const;

	void RefreshVisuals();
	void RefreshEquipment();
	void RebuildContents();
	FVector ApproachPoint() const;   // Unreal world space

	virtual FString GetPrompt(AFSPlayer* P, const FVector& Hit) override;
	virtual void Interact(AFSPlayer* P, FName Action, const FVector& Hit) override;

	UPROPERTY() TObjectPtr<AActor> ClaimedBy;   // staff member working on this tank

private:
	UFSGame* Game() const;
	int32 HideDecorCount() const;
	bool BreedingBusy(const FString& Sp) const;
	void SimBreeding(float Hours, float Q);
	int32 AddFry(const FString& Sp, int32 N, const FVector& At);
	void RemoveFishIndex(int32 I);
	FVector2D FreeSpot(float Radius, bool bPreferBack) const;
	FVector ClampPoint(const FVector& P, float M) const;
	FVector RandomPoint(const FString& Zone, float M) const;
	FVector EggSpot(const FString& Spot) const;
	void Build();
	void BuildPlant(const FFSPlantData& P);
	void BuildDecor(const FFSDecorData& Dd);
	void RebuildEggs();

	// ---- visuals
	struct FFishVis
	{
		int32 Uid = 0;
		USceneComponent* Node = nullptr;
		USceneComponent* Tail = nullptr;
		FVector Pos, Vel, Target;
		float Timer = 0, Phase = 0, Len = 0.05f, BaseScale = 1;
		bool bCrawler = false;
	};
	TArray<FFishVis> FishVis;
	struct FFood { UStaticMeshComponent* Mesh = nullptr; FVector Pos; float Life = 60, Float = 1, Sink = 0.02f; bool bLanded = false; };
	TArray<FFood> Food;
	void SyncFishVis();
	FFishVis MakeFishVis(const FFSFishData& F);
	void AnimateFish(float Dt);
	void AnimateFood(float Dt);
	FFSFishData* FishByUid(int32 Uid);
	void DropFlake(const FVector& At, bool bChunky);

	UPROPERTY() TObjectPtr<USceneComponent> WaterRoot;
	UPROPERTY() TObjectPtr<USceneComponent> PlantRoot;
	UPROPERTY() TObjectPtr<USceneComponent> DecorRoot;
	UPROPERTY() TObjectPtr<USceneComponent> EquipRoot;
	UPROPERTY() TObjectPtr<USceneComponent> EggRoot;
	UPROPERTY() TObjectPtr<USceneComponent> FishRoot;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> WaterMesh;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> FrontGlass;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> SubstrateMesh;
	UPROPERTY() TObjectPtr<UStaticMeshComponent> LightStrip;
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> WaterMat;
	UPROPERTY() TObjectPtr<UMaterialInstanceDynamic> GlassMat;
	UPROPERTY() TObjectPtr<UPointLightComponent> TankLight;
	UPROPERTY() TObjectPtr<UTextRenderComponent> InfoLabel;
	UPROPERTY() TObjectPtr<UTextRenderComponent> WarnLabel;
	float LabelT = 0;
};
