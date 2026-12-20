#pragma once
// Static game catalog, loaded from Content/Data/catalog.json (exported from the Godot version by
// tools/export_catalog.gd, so both versions sell the same fish and products at the same prices).

#include "CoreMinimal.h"

struct FFSProduct
{
	FString Id, Name, Cat, Size, Shape, Lic, Install, Plant, Decor;
	float Cost = 0, Price = 0;
	int32 Box = 1, Tier = 0;
	bool bSalt = false;
	FLinearColor Color = FLinearColor::White;
};

struct FFSFish
{
	FString Id, Name, Shape, Water, Zone, Lic;
	float Cost = 0, Price = 0, Size = 1, Len = 0.05f, Shy = 0.3f, Playful = 0.4f, Hardy = 0.5f, Algae = 0, MinW = 0;
	int32 Pattern = 0, Batch = 2;
	bool bSchool = false, bShark = false, bJelly = false;
	FLinearColor C1, C2, C3;
};

struct FFSPlant { FString Id, Name, Kind; FLinearColor Color; float Height = 0.15f; bool bSalt = false; };
struct FFSDecor { FString Id, Name, Kind; FLinearColor Color; float Size = 0.1f; bool bHide = false; };

struct FFSFixture
{
	FString Id, Name, Kind, Water, Lic;
	float Cost = 0, W = 1, D = 0.4f, H = 0.5f;
	int32 Cap = 10, Levels = 0, Cols = 0;
	bool bJelly = false, bShark = false;
	bool IsTank() const { return Kind == TEXT("tank"); }
};

struct FFSUpgrade { FString Id, Name, Desc; float Cost = 0; int32 Level = 1, Max = 1; };
struct FFSLicense { FString Id, Name, Desc; float Cost = 0; int32 Level = 1; };
struct FFSExpansion { FString Name; float Cost = 0; int32 Level = 1; };
struct FFSStaff { FString Id, Name, Desc; float Wage = 0, Unlock = 0; int32 Max = 1; };
struct FFSLightTier { FString Name; FLinearColor Color; float Energy = 0, Growth = 1; };
struct FFSAchievement { FString Id, Name, Desc, Stat; float Goal = 1, Reward = 0; };
struct FFSBreed { FString Kind, Needs, Spot; float Gest = 20, Rate = 0.01f, Grow = 48, Q = 50; int32 BroodMin = 3, BroodMax = 6; };
struct FFSPaint { FString Id, Name; FLinearColor Color; float Cost = 0; };
struct FFSFloor { FString Id, Name; FLinearColor A, B; int32 Mode = 0; float Tile = 1, Cost = 0; };
struct FFSPoster { FString Id, Name, Title, Sub, Shape; FLinearColor Bg1, Bg2, Fish, Accent; float Cost = 0; };

/** A place on the shop floor where a tank or shelf can stand. Pos is in Godot metres (x, y, z). */
struct FFSSlot { FString Id; FVector Pos; float Rot = 0; };

class FFSCatalog
{
public:
	static const FFSCatalog& Get();

	TMap<FString, FFSProduct> Products;  TArray<FString> ProductOrder;
	TMap<FString, FFSFish> Fish;         TArray<FString> FishOrder;
	TMap<FString, FFSPlant> Plants;
	TMap<FString, FFSDecor> Decor;
	TMap<FString, FFSFixture> Fixtures;  TArray<FString> FixtureOrder;
	TMap<FString, FFSUpgrade> Upgrades;  TArray<FString> UpgradeOrder;
	TMap<FString, FFSLicense> Licenses;  TArray<FString> LicenseOrder;
	TMap<FString, FFSStaff> Staff;       TArray<FString> StaffOrder;
	TMap<FString, FFSBreed> Breed;
	TMap<FString, FLinearColor> SubstrateColors;
	TArray<FString> Categories;
	TArray<FFSExpansion> Expansions;
	TArray<FString> StaffNames;
	TArray<FFSLightTier> LightTiers;
	TArray<int32> ReefLights;
	TArray<FFSAchievement> Achievements;
	TMap<FString, FFSPaint> WallPaints;  TArray<FString> WallOrder;
	TMap<FString, FFSPaint> Trims;       TArray<FString> TrimOrder;
	TMap<FString, FFSFloor> Floors;      TArray<FString> FloorOrder;
	TMap<FString, FFSPoster> Posters;    TArray<FString> PosterOrder;
	bool bLoaded = false;

	FString ItemName(const FString& Id) const;
	float MarketPrice(const FString& Id) const;
	int32 SlotCapacity(const FString& Pid) const;
	TArray<FFSSlot> GetSlots(int32 Expansion) const;
	bool SlotById(int32 Expansion, const FString& Id, FFSSlot& Out) const;
	const FFSLightTier& Light(int32 Tier) const;

private:
	void Load();
};

/** Godot-style "#rrggbb" to a linear colour. */
FLinearColor FSHexColor(const FString& Hex);
