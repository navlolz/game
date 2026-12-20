#pragma once
// Save-game data. Field names in the JSON match the Godot version's save file, so a save from one
// version loads in the other.

#include "CoreMinimal.h"
#include "Dom/JsonObject.h"

using FJObj = TSharedPtr<FJsonObject>;

struct FFSFishData
{
	FString Sp, Sex = TEXT("f");
	float Health = 100, Hunger = 10, DeadTime = 0;
	bool bSick = false, bDead = false;
	int32 Uid = 0;
	float Age = -1;        // >= 0: fry (baby), counts up in game hours
	float Gravid = -1;     // >= 0: pregnant, hours left
	float GestTotal = 0;
	bool IsFry() const { return Age >= 0.f; }
};

struct FFSPlantData { FString Id; float X = 0, Z = 0, Growth = 0.3f, Bleach = 0; };
struct FFSDecorData { FString Id; float X = 0, Z = 0, Rot = 0; };
struct FFSEggData { FString Sp; int32 N = 0; float T = 0; FVector P = FVector::ZeroVector; };

struct FFSTankData
{
	TArray<FFSFishData> Fish;
	TArray<FFSPlantData> Plants;
	TArray<FFSDecorData> Decor;
	TArray<FFSEggData> Eggs;
	TMap<FString, float> Court;
	FString Substrate = TEXT("gravel_natural");
	float Dirt = 5, Algae = 0, Fert = 0, Medicated = 0, Fed = 0, CoralFed = 0, Supp = 0;
	int32 Filter = 1, Light = 1;
	bool bHeater = true, bAir = false, bCO2 = false, bThermo = false, bSkimmer = false, bWave = false;
};

struct FFSShelfSlot { FString Pid; int32 Count = 0; };

struct FFSFixtureData
{
	int32 Uid = 0;
	FString Type, Slot;
	bool bTank = false;
	FFSTankData Tank;
	TArray<FFSShelfSlot> Slots;
};

struct FFSOrderItem { FString Type, Id; int32 Count = 1; };
struct FFSOrder { TArray<FFSOrderItem> Items; int32 ArriveDay = 1; float ArriveMin = 0; };
struct FFSBill { FString Kind; float Amount = 0; int32 Issued = 0, Due = 0; bool bPaid = false, bLate = false; };
struct FFSEmployee { FString Type, Name; };
struct FFSMessage { FString From, Text, Kind; int32 Day = 1; float Min = 0; bool bRead = false; };
struct FFSPost
{
	int32 Id = 0, Stars = 5, Likes = 0, Day = 1;
	FString User, Text, Color, Photo;
	bool bLiked = false, bOwn = false;
	float Min = 0, Score = 0;
};
struct FFSBoxSave { FString Type, Id; int32 Count = 1; bool bDelivery = false; FVector Pos = FVector::ZeroVector; };

struct FFSToday
{
	float Revenue = 0, StockSpent = 0, Wages = 0, OtherSpent = 0, RepStart = 50, BillsPaid = 0;
	int32 Customers = 0, ItemsSold = 0, FishSold = 0, FishDied = 0, WaterChanges = 0;
	TMap<FString, int32> Complaints;
};

namespace FSJson
{
	FJObj FixtureToJson(const FFSFixtureData& F);
	TSharedPtr<FFSFixtureData> FixtureFromJson(const FJObj& O);
}
