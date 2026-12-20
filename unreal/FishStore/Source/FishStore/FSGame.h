#pragma once
// Global game state, economy, time of day, bills, phone, keybinds and saving (port of game.gd).

#include "CoreMinimal.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "InputCoreTypes.h"
#include "FSTypes.h"
#include "FSGame.generated.h"

struct FFSNotice { FString Text; FLinearColor Color; double Time = 0; };

struct FFSWeather { FString Name, Note; float Temp = 20, Mult = 1, Cover = 0, Rain = 0, Fog = 0, Storm = 0; bool bBolt = false; };

UCLASS()
class FISHSTORE_API UFSGame : public UGameInstanceSubsystem
{
	GENERATED_BODY()
public:
	static UFSGame* Get(const UObject* WorldContext);

	virtual void Initialize(FSubsystemCollectionBase& Collection) override;

	static constexpr int32 START_MIN = 7 * 60;
	static constexpr int32 OPEN_MIN = 8 * 60;
	static constexpr int32 CLOSE_MIN = 20 * 60;   // a reminder: you close up yourself at the sign
	static constexpr int32 NIGHT_MIN = 17 * 60;   // from 5 PM, turning the sign to CLOSED ends the day
	static constexpr int32 LATE_MIN = 23 * 60 + 59;
	static constexpr int32 BILL_PERIOD = 3;
	static constexpr float MOBILE_FEE = 0.10f;

	float SecPerGameMin = 0.6f;     // 13 game hours ~ 7.8 real minutes

	FString StoreName = TEXT("Coral Cove Aquatics");
	FString DecorWall = TEXT("white"), DecorTrim = TEXT("marine"), DecorFloor = TEXT("gray");
	TMap<int32, FString> DecorPosters;   // poster slot -> poster id
	TArray<FString> DecorOwned;          // "wall:ocean", "poster:koi" ...
	int32 DecorVersion = 0;              // bumped when paint / floor / posters change: the world rebuilds

	float Money = 1000;
	int32 Day = 1;
	float Minutes = START_MIN;
	bool bStoreOpen = false;
	bool bClosing = false;
	float Reputation = 50;
	float Xp = 0;
	int32 Expansion = 0;
	TMap<FString, int32> Upgrades;
	TMap<FString, bool> Licenses;
	TMap<FString, float> Prices;
	TMap<FString, int32> Backstock;
	TArray<TSharedPtr<FFSFixtureData>> Fixtures;
	TArray<FFSBoxSave> Boxes;   // only used for save/load
	TArray<FFSEmployee> Employees;
	TArray<FFSBill> Bills;
	TMap<FString, float> Accrued;
	TArray<FFSOrder> PendingOrders;
	FFSToday Today;
	int32 UidCounter = 1;
	bool bRunning = false;
	bool bPowerOut = false, bWaterOff = false, bLockedOut = false;
	TMap<FString, float> Stats;
	TMap<FString, int32> AchievementsDone;   // id -> day unlocked
	int32 Followers = 12;
	TArray<FFSPost> Posts;                   // newest first
	TArray<FFSMessage> Messages;             // newest first
	FString Weather = TEXT("sunny");
	TArray<FString> Forecast;
	FString DealCat; float DealPct = 0; int32 DealDay = -1;
	int32 StaffVersion = 0;                  // bumped when staff are hired or fired

	TArray<FFSNotice> Notices;
	void Notify(const FString& Text, FLinearColor Color = FLinearColor(0.7f, 0.9f, 1.f));

	// weather
	static const TMap<FString, FFSWeather>& WeatherTable();
	const FFSWeather& Wx() const;
	float WeatherMult() const { return Wx().Mult; }
	float RainNow() const;
	float FogNow() const;
	FString RollWeather() const;

	// phone
	void TextMsg(const FString& From, const FString& Text, const FString& Kind = FString());
	int32 UnreadCount() const;
	float DealFor(const FString& Type, const FString& Id) const;

	// keybinds (rebindable in the Controls screen)
	struct FBind { FName Action; FString Label; FKey Key; FKey Default; };
	TArray<FBind> Binds;
	FKey KeyFor(FName Action) const;
	FString KeyName(FName Action) const;
	void Rebind(FName Action, FKey Key);
	void ResetKeybinds();
	FString LocalizeKeys(const FString& Text) const;
	float MouseSens = 1.f;

	// game
	void NewGame();
	int32 NextUid() { return ++UidCounter; }
	FFSTankData NewTankData(const FString& Type) const;
	TArray<FFSShelfSlot> NewShelfSlots(const FString& Type) const;
	FFSFishData NewFish(const FString& Sp);

	// economy
	float GetPrice(const FString& Id) const;
	void SetPrice(const FString& Id, float V);
	bool CanAfford(float V) const { return Money >= V - 0.001f; }
	bool Spend(float V, const FString& Category = TEXT("other_spent"));
	void Earn(float V);
	int32 Level() const { return 1 + (int32)FMath::Sqrt(Xp / 400.f); }
	float NextLevelXp() const { const int32 L = Level(); return 400.f * L * L; }
	void ChangeRep(float D);
	void Complain(const FString& Reason) { Today.Complaints.FindOrAdd(Reason)++; }
	bool IsUnlocked(const FString& Lic) const { return Lic.IsEmpty() || Licenses.Contains(Lic); }
	int32 UpgradeLevel(const FString& Id) const { const int32* L = Upgrades.Find(Id); return L ? *L : 0; }
	float UpgradeCost(const FString& Id) const;
	bool BuyUpgrade(const FString& Id);
	bool BuyLicense(const FString& Id);
	bool BuyExpansion();
	int32 StaffCount(const FString& Type) const;
	bool Hire(const FString& Type);
	void Fire(int32 Index);

	// achievements
	void Track(const FString& Stat, float Amount = 1.f);
	void TrackMax(const FString& Stat, float Value);

	// orders
	float DeliveryMinutes() const { return UpgradeLevel(TEXT("express_delivery")) > 0 ? 4.f : 11.f; }
	float UnitOrderCost(const FString& Type, const FString& Id) const;
	float OrderCost(const TArray<FFSOrderItem>& Items) const;
	bool PlaceOrder(const TArray<FFSOrderItem>& Items, float Fee = 0.f);

	// time
	static FString FmtTime(float M);
	static FString Money2(float V) { return FString::Printf(TEXT("$%.2f"), V); }
	void SetOpen(bool bOpen);
	void CloseForNight();
	void Advance(float Delta);
	struct FDayCosts { float Wages = 0, Electric = 0, Water = 0, Rent = 0; TArray<FFSBill> NewBills; };
	FDayCosts EndDayFinances();
	void StartNextDay();
	TArray<int32> UnpaidBills() const;
	bool PayBill(int32 Index);

	// decoration
	bool DecorOwns(const FString& Kind, const FString& Id) const;
	bool SetDecor(const FString& Kind, const FString& Id, int32 Slot = -1);
	int32 DecorScore() const;

	// save / load
	FString SavePath() const;
	bool HasSave() const;
	void SaveGame(const TArray<FFSBoxSave>& WorldBoxes);
	bool LoadGame();

private:
	void ResetToday();
	void PhoneNewDay();
	void CheckAchievements(const FString& Stat);
	void SaveKeybinds() const;
	void LoadKeybinds();
	FString KeybindPath() const;
};
