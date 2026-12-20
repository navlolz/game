#include "FSGame.h"
#include "FSCatalog.h"
#include "Engine/GameInstance.h"
#include "Engine/World.h"
#include "Kismet/GameplayStatics.h"
#include "Dom/JsonObject.h"
#include "Dom/JsonValue.h"
#include "Serialization/JsonReader.h"
#include "Serialization/JsonWriter.h"
#include "Serialization/JsonSerializer.h"
#include "Misc/FileHelper.h"
#include "Misc/Paths.h"
#include "HAL/PlatformFileManager.h"

namespace
{
	using FVal = TSharedPtr<FJsonValue>;
	float Snap(float V) { return FMath::RoundToFloat(V * 100.f) / 100.f; }
	float Num(const FJObj& O, const TCHAR* K, float D = 0.f) { double V; return O->TryGetNumberField(K, V) ? (float)V : D; }
	int32 Int(const FJObj& O, const TCHAR* K, int32 D = 0) { double V; return O->TryGetNumberField(K, V) ? FMath::RoundToInt((float)V) : D; }
	FString Str(const FJObj& O, const TCHAR* K, const FString& D = FString()) { FString V; return O->TryGetStringField(K, V) ? V : D; }
	bool Bool(const FJObj& O, const TCHAR* K, bool D = false) { bool V; return O->TryGetBoolField(K, V) ? V : D; }
	const TArray<FVal>& Arr(const FJObj& O, const TCHAR* K)
	{
		static const TArray<FVal> Empty;
		const TArray<FVal>* A;
		return O->TryGetArrayField(K, A) ? *A : Empty;
	}
	FJObj Obj(const FJObj& O, const TCHAR* K)
	{
		const TSharedPtr<FJsonObject>* P;
		return O->TryGetObjectField(K, P) ? *P : MakeShared<FJsonObject>();
	}
	template <typename T> FJObj NumMap(const TMap<FString, T>& M)
	{
		FJObj O = MakeShared<FJsonObject>();
		for (const auto& P : M) O->SetNumberField(P.Key, (double)P.Value);
		return O;
	}
	TArray<FVal> StrArr(const TArray<FString>& A)
	{
		TArray<FVal> Out;
		for (const FString& S : A) Out.Add(MakeShared<FJsonValueString>(S));
		return Out;
	}
}

UFSGame* UFSGame::Get(const UObject* WorldContext)
{
	const UWorld* W = WorldContext ? WorldContext->GetWorld() : nullptr;
	UGameInstance* GI = W ? W->GetGameInstance() : nullptr;
	return GI ? GI->GetSubsystem<UFSGame>() : nullptr;
}

void UFSGame::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);
	FFSCatalog::Get();
	Accrued = {{TEXT("Electricity"), 0.f}, {TEXT("Water"), 0.f}, {TEXT("Rent"), 0.f}};
	auto B = [this](const TCHAR* A, const TCHAR* L, FKey K) { Binds.Add({FName(A), L, K, K}); };
	B(TEXT("move_forward"), TEXT("Move forward"), EKeys::W);
	B(TEXT("move_back"), TEXT("Move back"), EKeys::S);
	B(TEXT("move_left"), TEXT("Move left"), EKeys::A);
	B(TEXT("move_right"), TEXT("Move right"), EKeys::D);
	B(TEXT("sprint"), TEXT("Sprint"), EKeys::LeftShift);
	B(TEXT("jump"), TEXT("Jump"), EKeys::SpaceBar);
	B(TEXT("crouch"), TEXT("Crouch (toggle)"), EKeys::C);
	B(TEXT("crouch_hold"), TEXT("Crouch (hold)"), EKeys::LeftControl);
	B(TEXT("interact"), TEXT("Interact / use"), EKeys::E);
	B(TEXT("secondary"), TEXT("Secondary action"), EKeys::F);
	B(TEXT("drop"), TEXT("Drop item"), EKeys::Q);
	B(TEXT("pack"), TEXT("Pack up"), EKeys::R);
	B(TEXT("phone"), TEXT("Phone"), EKeys::P);
	B(TEXT("help"), TEXT("Help"), EKeys::H);
	LoadKeybinds();
	ResetToday();
}

void UFSGame::Notify(const FString& Text, FLinearColor Color)
{
	FFSNotice N;
	N.Text = Text;
	N.Color = Color;
	N.Time = FPlatformTime::Seconds();
	Notices.Add(N);
	if (Notices.Num() > 8) Notices.RemoveAt(0);
	UE_LOG(LogTemp, Log, TEXT("FishStore: %s"), *Text);
}

// ------------------------------------------------------------------ weather
const TMap<FString, FFSWeather>& UFSGame::WeatherTable()
{
	static TMap<FString, FFSWeather> T;
	if (T.Num() == 0)
	{
		auto W = [](const TCHAR* Name, float Temp, float Mult, float Cover, float Rain, float Fog, float Storm, bool Bolt, const TCHAR* Note) {
			FFSWeather X; X.Name = Name; X.Temp = Temp; X.Mult = Mult; X.Cover = Cover; X.Rain = Rain; X.Fog = Fog; X.Storm = Storm;
			X.bBolt = Bolt; X.Note = Note; return X;
		};
		T.Add(TEXT("sunny"), W(TEXT("Sunny"), 27, 1.12f, 0.18f, 0, 0, 0, false, TEXT("Sunny days bring extra shoppers.")));
		T.Add(TEXT("partly"), W(TEXT("Partly Cloudy"), 24, 1.06f, 0.45f, 0, 0, 0, false, TEXT("Nice weather. A good day for business.")));
		T.Add(TEXT("cloudy"), W(TEXT("Cloudy"), 22, 1.0f, 0.72f, 0, 0.05f, 0.25f, false, TEXT("A normal day.")));
		T.Add(TEXT("foggy"), W(TEXT("Foggy"), 16, 0.9f, 0.85f, 0, 1.0f, 0.35f, false, TEXT("Thick fog this morning. A little quieter than usual.")));
		T.Add(TEXT("rainy"), W(TEXT("Rain"), 18, 0.78f, 0.97f, 0.65f, 0.35f, 0.8f, false, TEXT("Rain keeps some shoppers at home.")));
		T.Add(TEXT("storm"), W(TEXT("Thunderstorm"), 19, 0.6f, 1.0f, 1.0f, 0.5f, 1.0f, true,
			TEXT("Heavy rain, thunder and lightning. Only the bravest fish fans come out.")));
	}
	return T;
}

const FFSWeather& UFSGame::Wx() const
{
	const FFSWeather* W = WeatherTable().Find(Weather);
	return W ? *W : WeatherTable()[TEXT("sunny")];
}

FString UFSGame::RollWeather() const
{
	const float R = FMath::FRand();
	if (R < 0.3f) return TEXT("sunny");
	if (R < 0.5f) return TEXT("partly");
	if (R < 0.67f) return TEXT("cloudy");
	if (R < 0.75f) return TEXT("foggy");
	if (R < 0.92f) return TEXT("rainy");
	return TEXT("storm");
}

float UFSGame::RainNow() const
{
	const float R = Wx().Rain;
	if (R <= 0.f) return 0.f;
	const float T = Minutes / 60.f + Day * 7.3f;
	const float Wave = 0.5f + 0.3f * FMath::Sin(T * 0.9f) + 0.2f * FMath::Sin(T * 2.3f + 1.7f);
	if (Weather == TEXT("storm")) return R * FMath::Clamp(0.55f + 0.6f * Wave, 0.4f, 1.f);
	return R * FMath::Clamp(Wave * 1.6f - 0.25f, 0.f, 1.f);
}

float UFSGame::FogNow() const
{
	float F = Wx().Fog;
	if (Weather == TEXT("foggy"))
	{
		const float H = Minutes / 60.f;
		F *= FMath::Clamp(1.15f - FMath::Max(H - 9.f, 0.f) * 0.12f, 0.35f, 1.f);
	}
	return FMath::Max(F, RainNow() * 0.45f);
}

// ------------------------------------------------------------------ phone
void UFSGame::TextMsg(const FString& From, const FString& Text, const FString& Kind)
{
	FFSMessage M;
	M.From = From; M.Text = Text; M.Kind = Kind; M.Day = Day; M.Min = Minutes;
	Messages.Insert(M, 0);
	if (Messages.Num() > 60) Messages.SetNum(60);
}

int32 UFSGame::UnreadCount() const
{
	int32 N = 0;
	for (const FFSMessage& M : Messages) if (!M.bRead) ++N;
	return N;
}

float UFSGame::DealFor(const FString& Type, const FString& Id) const
{
	if (DealCat.IsEmpty() || DealDay != Day) return 0.f;
	if (Type == TEXT("fish")) return DealCat == TEXT("Fish") ? DealPct : 0.f;
	const FFSProduct* P = FFSCatalog::Get().Products.Find(Id);
	if (Type == TEXT("product") && P && P->Cat == DealCat) return DealPct;
	return 0.f;
}

void UFSGame::PhoneNewDay()
{
	while (Forecast.Num() < 3) Forecast.Add(RollWeather());
	Weather = Forecast[0];
	Forecast.RemoveAt(0);
	Forecast.Add(RollWeather());
	DealCat.Empty();
	if (FMath::FRand() < 0.7f)
	{
		static const TCHAR* Cats[] = {TEXT("Fish"), TEXT("Food"), TEXT("Filters"), TEXT("Lighting"), TEXT("Decor"), TEXT("Plants"), TEXT("Care"), TEXT("Substrate")};
		static const float Pcts[] = {0.15f, 0.2f, 0.25f, 0.3f};
		DealCat = Cats[FMath::RandRange(0, 7)];
		DealPct = Pcts[FMath::RandRange(0, 3)];
		DealDay = Day;
		TextMsg(TEXT("AquaSupply Co."), FString::Printf(TEXT("Today only: %d%% off all %s orders! Order from the store computer or the Orders app."),
			FMath::RoundToInt(DealPct * 100), DealCat == TEXT("Fish") ? TEXT("live fish") : *DealCat.ToLower()), TEXT("deal"));
	}
	if (Weather == TEXT("rainy")) TextMsg(TEXT("Weather"), TEXT("Rain today. Expect fewer customers - a good day to clean tanks."), TEXT("weather"));
	if (Weather == TEXT("storm")) TextMsg(TEXT("Weather"), TEXT("Thunderstorm warning! Heavy rain and lightning all day."), TEXT("weather"));
	if (Weather == TEXT("foggy")) TextMsg(TEXT("Weather"), TEXT("Dense fog this morning. Drive safe!"), TEXT("weather"));
}

// ------------------------------------------------------------------ keybinds
FKey UFSGame::KeyFor(FName Action) const
{
	for (const FBind& B : Binds) if (B.Action == Action) return B.Key;
	return EKeys::Invalid;
}

FString UFSGame::KeyName(FName Action) const
{
	const FKey K = KeyFor(Action);
	return K.IsValid() ? K.GetDisplayName(false).ToString() : TEXT("-");
}

void UFSGame::Rebind(FName Action, FKey Key)
{
	const FKey Old = KeyFor(Action);
	for (FBind& B : Binds)
		if (B.Action != Action && B.Key == Key) B.Key = Old;   // a key already in use swaps over
	for (FBind& B : Binds)
		if (B.Action == Action) B.Key = Key;
	SaveKeybinds();
}

void UFSGame::ResetKeybinds()
{
	for (FBind& B : Binds) B.Key = B.Default;
	IFileManager::Get().Delete(*KeybindPath());
}

FString UFSGame::LocalizeKeys(const FString& Text) const
{
	if (!Text.Contains(TEXT("["))) return Text;
	static const TPair<const TCHAR*, const TCHAR*> Pairs[] = {
		{TEXT("[E]"), TEXT("interact")}, {TEXT("[F]"), TEXT("secondary")}, {TEXT("[Q]"), TEXT("drop")},
		{TEXT("[R]"), TEXT("pack")}, {TEXT("[C]"), TEXT("crouch")}, {TEXT("[P]"), TEXT("phone")}, {TEXT("[H]"), TEXT("help")}};
	FString T = Text;
	// two passes through placeholders so swapped keys never get replaced twice
	for (int32 I = 0; I < UE_ARRAY_COUNT(Pairs); ++I) T.ReplaceInline(Pairs[I].Key, *FString::Printf(TEXT("[\x01%d]"), I));
	for (int32 I = 0; I < UE_ARRAY_COUNT(Pairs); ++I)
		T.ReplaceInline(*FString::Printf(TEXT("[\x01%d]"), I), *FString::Printf(TEXT("[%s]"), *KeyName(FName(Pairs[I].Value))));
	return T;
}

FString UFSGame::KeybindPath() const { return FPaths::ProjectSavedDir() / TEXT("keybinds.json"); }

void UFSGame::SaveKeybinds() const
{
	FJObj O = MakeShared<FJsonObject>();
	for (const FBind& B : Binds) O->SetStringField(B.Action.ToString(), B.Key.GetFName().ToString());
	O->SetNumberField(TEXT("mouse_sens"), MouseSens);
	FString Out;
	TSharedRef<TJsonWriter<>> W = TJsonWriterFactory<>::Create(&Out);
	FJsonSerializer::Serialize(O.ToSharedRef(), W);
	FFileHelper::SaveStringToFile(Out, *KeybindPath());
}

void UFSGame::LoadKeybinds()
{
	FString Text;
	if (!FFileHelper::LoadFileToString(Text, *KeybindPath())) return;
	FJObj O;
	TSharedRef<TJsonReader<>> R = TJsonReaderFactory<>::Create(Text);
	if (!FJsonSerializer::Deserialize(R, O) || !O.IsValid()) return;
	for (FBind& B : Binds)
	{
		FString K;
		if (O->TryGetStringField(B.Action.ToString(), K))
		{
			const FKey Key(*K);
			if (Key.IsValid()) B.Key = Key;
		}
	}
	MouseSens = Num(O, TEXT("mouse_sens"), 1.f);
}

// ------------------------------------------------------------------ new game
void UFSGame::ResetToday()
{
	Today = FFSToday();
	Today.RepStart = Reputation;
}

void UFSGame::NewGame()
{
	StoreName = TEXT("Coral Cove Aquatics");
	DecorWall = TEXT("white"); DecorTrim = TEXT("marine"); DecorFloor = TEXT("gray");
	DecorPosters.Empty(); DecorOwned.Empty(); DecorVersion++;
	Money = 1000; Day = 1; Minutes = START_MIN; bStoreOpen = false; bClosing = false;
	Reputation = 50; Xp = 0; Expansion = 0;
	Upgrades.Empty(); Licenses.Empty(); Prices.Empty();
	Backstock = {{TEXT("flakes"), 6}, {TEXT("medicine"), 2}};
	Employees.Empty(); Bills.Empty();
	Accrued = {{TEXT("Electricity"), 0.f}, {TEXT("Water"), 0.f}, {TEXT("Rent"), 0.f}};
	PendingOrders.Empty(); UidCounter = 1; Stats.Empty(); AchievementsDone.Empty();
	Followers = 12; Posts.Empty(); Messages.Empty();
	Weather = TEXT("sunny");
	Forecast = {RollWeather(), RollWeather(), RollWeather()};
	DealCat.Empty();
	TextMsg(TEXT("Mom"), TEXT("Good luck on opening day, sweetie! So proud of you. Send me pictures of the fish!"), TEXT("family"));
	TextMsg(TEXT("AquaSupply Co."), TEXT("Welcome! Orders from the computer in the back room arrive by truck within the hour."), TEXT("deal"));
	bPowerOut = bWaterOff = bLockedOut = false;
	Fixtures.Empty();
	Boxes.Empty();
	auto Box = [this](const TCHAR* Type, const TCHAR* Id, int32 Count, FVector Pos) {
		FFSBoxSave B; B.Type = Type; B.Id = Id; B.Count = Count; B.Pos = Pos; Boxes.Add(B);
	};
	Box(TEXT("product"), TEXT("plant_java_fern"), 6, FVector(3.0, 0.3, -8.5));
	Box(TEXT("product"), TEXT("decor_skull"), 2, FVector(4.2, 0.3, -8.5));
	Box(TEXT("fish"), TEXT("guppy"), 8, FVector(5.4, 0.3, -8.5));
	// starting tank with a few neons and plants
	TSharedPtr<FFSFixtureData> T = MakeShared<FFSFixtureData>();
	T->Uid = NextUid(); T->Type = TEXT("tank_40"); T->Slot = TEXT("back_0_1"); T->bTank = true;
	T->Tank = NewTankData(T->Type);
	for (int32 I = 0; I < 6; ++I) T->Tank.Fish.Add(NewFish(TEXT("neon_tetra")));
	T->Tank.Plants.Add({TEXT("amazon_sword"), -0.35f, -0.08f, 0.8f, 0.f});
	T->Tank.Plants.Add({TEXT("vallisneria"), 0.42f, -0.12f, 0.8f, 0.f});
	T->Tank.Decor.Add({TEXT("driftwood"), 0.05f, 0.f, 0.4f});
	Fixtures.Add(T);
	TSharedPtr<FFSFixtureData> S = MakeShared<FFSFixtureData>();
	S->Uid = NextUid(); S->Type = TEXT("shelf_small"); S->Slot = TEXT("isl_1_0_f");
	S->Slots = NewShelfSlots(S->Type);
	if (S->Slots.Num() > 0) { S->Slots[0].Pid = TEXT("flakes"); S->Slots[0].Count = 8; }
	Fixtures.Add(S);
	ResetToday();
	bRunning = true;
}

FFSTankData UFSGame::NewTankData(const FString& Type) const
{
	const FFSFixture& F = FFSCatalog::Get().Fixtures[Type];
	const bool bSalt = F.Water == TEXT("salt");
	FFSTankData T;
	T.Substrate = bSalt ? TEXT("aragonite") : TEXT("gravel_natural");
	T.Light = bSalt ? (F.bJelly ? 3 : 4) : 1;
	return T;
}

TArray<FFSShelfSlot> UFSGame::NewShelfSlots(const FString& Type) const
{
	const FFSFixture& F = FFSCatalog::Get().Fixtures[Type];
	TArray<FFSShelfSlot> Out;
	Out.SetNum(F.Levels * F.Cols);
	return Out;
}

FFSFishData UFSGame::NewFish(const FString& Sp)
{
	FFSFishData F;
	F.Sp = Sp;
	F.Uid = NextUid();
	F.Sex = FMath::FRand() < 0.5f ? TEXT("f") : TEXT("m");
	return F;
}

// ------------------------------------------------------------------ economy
float UFSGame::GetPrice(const FString& Id) const
{
	if (const float* P = Prices.Find(Id)) return *P;
	return FFSCatalog::Get().MarketPrice(Id);
}

void UFSGame::SetPrice(const FString& Id, float V) { Prices.Add(Id, Snap(FMath::Max(V, 0.01f))); }

bool UFSGame::Spend(float V, const FString& Category)
{
	if (!CanAfford(V))
	{
		Notify(TEXT("Not enough money!"), FLinearColor(1, 0.4f, 0.4f));
		return false;
	}
	Money -= V;
	if (Category == TEXT("stock_spent")) Today.StockSpent += V;
	else if (Category == TEXT("bills_paid")) Today.BillsPaid += V;
	else Today.OtherSpent += V;
	return true;
}

void UFSGame::Earn(float V)
{
	Track(TEXT("revenue"), V);
	Money += V;
	Xp += V;
	Today.Revenue += V;
}

void UFSGame::ChangeRep(float D)
{
	Reputation = FMath::Clamp(Reputation + D, 0.f, 100.f);
	TrackMax(TEXT("reputation"), Reputation);
}

float UFSGame::UpgradeCost(const FString& Id) const
{
	return FFSCatalog::Get().Upgrades[Id].Cost * FMath::Pow(2.2f, (float)UpgradeLevel(Id));
}

bool UFSGame::BuyUpgrade(const FString& Id)
{
	const FFSUpgrade& U = FFSCatalog::Get().Upgrades[Id];
	if (UpgradeLevel(Id) >= U.Max || Level() < U.Level) return false;
	if (!Spend(UpgradeCost(Id))) return false;
	Upgrades.Add(Id, UpgradeLevel(Id) + 1);
	Notify(TEXT("Upgrade purchased: ") + U.Name, FLinearColor(0.5f, 1, 0.6f));
	return true;
}

bool UFSGame::BuyLicense(const FString& Id)
{
	const FFSLicense& L = FFSCatalog::Get().Licenses[Id];
	if (Licenses.Contains(Id) || Level() < L.Level) return false;
	if (!Spend(L.Cost)) return false;
	Licenses.Add(Id, true);
	Notify(TEXT("License acquired: ") + L.Name, FLinearColor(0.5f, 1, 0.6f));
	return true;
}

bool UFSGame::BuyExpansion()
{
	const TArray<FFSExpansion>& E = FFSCatalog::Get().Expansions;
	if (Expansion >= E.Num() || Level() < E[Expansion].Level) return false;
	if (!Spend(E[Expansion].Cost)) return false;
	Notify(E[Expansion].Name + TEXT(" complete!"), FLinearColor(0.5f, 1, 0.6f));
	Expansion++;
	Track(TEXT("expansions"));
	return true;
}

int32 UFSGame::StaffCount(const FString& Type) const
{
	int32 N = 0;
	for (const FFSEmployee& E : Employees) if (E.Type == Type) ++N;
	return N;
}

bool UFSGame::Hire(const FString& Type)
{
	const FFSCatalog& C = FFSCatalog::Get();
	const FFSStaff& S = C.Staff[Type];
	if (Xp < S.Unlock || StaffCount(Type) >= S.Max) return false;
	const FString Name = C.StaffNames.Num() ? C.StaffNames[FMath::RandRange(0, C.StaffNames.Num() - 1)] : TEXT("Sam");
	Employees.Add({Type, Name});
	Notify(FString::Printf(TEXT("Hired %s the %s"), *Name, *S.Name), FLinearColor(0.5f, 1, 0.6f));
	Track(TEXT("staff_hired"));
	StaffVersion++;
	return true;
}

void UFSGame::Fire(int32 Index)
{
	if (!Employees.IsValidIndex(Index)) return;
	Notify(FString::Printf(TEXT("%s has left the store."), *Employees[Index].Name), FLinearColor(1, 0.8f, 0.4f));
	Employees.RemoveAt(Index);
	StaffVersion++;
}

// ------------------------------------------------------------------ achievements
void UFSGame::Track(const FString& Stat, float Amount)
{
	Stats.FindOrAdd(Stat) += Amount;
	CheckAchievements(Stat);
}

void UFSGame::TrackMax(const FString& Stat, float Value)
{
	float& S = Stats.FindOrAdd(Stat);
	if (Value > S)
	{
		S = Value;
		CheckAchievements(Stat);
	}
}

void UFSGame::CheckAchievements(const FString& Stat)
{
	const float V = Stats.FindRef(Stat);
	for (const FFSAchievement& A : FFSCatalog::Get().Achievements)
	{
		if (A.Stat == Stat && !AchievementsDone.Contains(A.Id) && V >= A.Goal)
		{
			AchievementsDone.Add(A.Id, Day);
			Money += A.Reward;
			Notify(FString::Printf(TEXT("Achievement unlocked: %s (+%s)"), *A.Name, *Money2(A.Reward)), FLinearColor(1, 0.85f, 0.3f));
		}
	}
}

// ------------------------------------------------------------------ orders
float UFSGame::UnitOrderCost(const FString& Type, const FString& Id) const
{
	const FFSCatalog& C = FFSCatalog::Get();
	const float Off = 1.f - DealFor(Type, Id);
	if (Type == TEXT("product") && C.Products.Contains(Id)) return C.Products[Id].Cost * C.Products[Id].Box * Off;
	if (Type == TEXT("fish") && C.Fish.Contains(Id)) return C.Fish[Id].Cost * C.Fish[Id].Batch * Off;
	if (Type == TEXT("fixture") && C.Fixtures.Contains(Id)) return C.Fixtures[Id].Cost;
	return 0.f;
}

float UFSGame::OrderCost(const TArray<FFSOrderItem>& Items) const
{
	float T = 0;
	for (const FFSOrderItem& I : Items) T += UnitOrderCost(I.Type, I.Id) * I.Count;
	return T;
}

bool UFSGame::PlaceOrder(const TArray<FFSOrderItem>& Items, float Fee)
{
	if (Items.Num() == 0) return false;
	const float Cost = Snap(OrderCost(Items) * (1.f + Fee));
	if (!Spend(Cost, TEXT("stock_spent"))) return false;
	FFSOrder O;
	O.Items = Items;
	O.ArriveDay = Day;
	O.ArriveMin = Minutes + DeliveryMinutes();
	if (O.ArriveMin > CLOSE_MIN + 30)
	{
		O.ArriveDay = Day + 1;
		O.ArriveMin = START_MIN + 10;
	}
	PendingOrders.Add(O);
	Notify(FString::Printf(TEXT("Order placed (%s). Truck arriving around %s."), *Money2(Cost), *FmtTime(O.ArriveMin)),
		FLinearColor(0.6f, 0.85f, 1));
	return true;
}

// ------------------------------------------------------------------ time
FString UFSGame::FmtTime(float M)
{
	const int32 H = (int32)M / 60;
	const int32 MM = (int32)M % 60;
	int32 H12 = H % 12;
	if (H12 == 0) H12 = 12;
	return FString::Printf(TEXT("%d:%02d %s"), H12, MM, (H % 24) < 12 ? TEXT("AM") : TEXT("PM"));
}

void UFSGame::SetOpen(bool bOpen)
{
	if (bOpen && bClosing)
	{
		Notify(TEXT("You've closed up for the night. Come back tomorrow!"), FLinearColor(1, 0.7f, 0.4f));
		return;
	}
	if (bOpen && bLockedOut)
	{
		Notify(TEXT("The landlord locked the store! Pay your rent at the computer."), FLinearColor(1, 0.4f, 0.4f));
		return;
	}
	if (!bOpen && bStoreOpen && Minutes >= NIGHT_MIN)
	{
		CloseForNight();
		return;
	}
	bStoreOpen = bOpen;
	if (!bOpen)
		Notify(TEXT("Store closed for now - flip the sign to reopen. After 5 PM, closing the sign ends the day."), FLinearColor(0.9f, 0.85f, 0.6f));
}

void UFSGame::CloseForNight()
{
	if (bClosing) return;
	bClosing = true;
	bStoreOpen = false;
	Notify(TEXT("Closed for the night. Finish up with the last customers!"), FLinearColor(1, 0.8f, 0.4f));
}

void UFSGame::Advance(float Delta)
{
	if (!bRunning || bClosing) return;
	if (Minutes >= LATE_MIN)
	{
		Notify(TEXT("It's midnight - time to go home!"), FLinearColor(1, 0.8f, 0.4f));
		CloseForNight();
		return;
	}
	const int32 Before = (int32)Minutes;
	Minutes += Delta / SecPerGameMin;
	if ((int32)Minutes != Before)
	{
		if ((int32)Minutes == OPEN_MIN && !bStoreOpen)
			Notify(TEXT("It's 8:00 AM - open the store at the front door sign!"), FLinearColor(0.7f, 1, 0.7f));
		if ((int32)Minutes == CLOSE_MIN)
			Notify(TEXT("It's 8:00 PM - turn the front door sign to CLOSED when you're ready to end the day."), FLinearColor(1, 0.85f, 0.5f));
	}
}

UFSGame::FDayCosts UFSGame::EndDayFinances()
{
	const FFSCatalog& C = FFSCatalog::Get();
	FDayCosts R;
	for (const FFSEmployee& E : Employees)
		if (const FFSStaff* S = C.Staff.Find(E.Type)) R.Wages += S->Wage;
	if (R.Wages > 0)
	{
		Money -= R.Wages;
		Today.Wages += R.Wages;
	}
	int32 Tanks = 0;
	float Equip = 0, WaterTanks = 0;
	for (const TSharedPtr<FFSFixtureData>& F : Fixtures)
	{
		if (!F->bTank) continue;
		++Tanks;
		const FFSTankData& T = F->Tank;
		Equip += T.Light * 1.2f + T.Filter * 0.8f + (T.bHeater ? 1.5f : 0.f) + (T.bAir ? 0.5f : 0.f) + (T.bCO2 ? 0.8f : 0.f);
		if (const FFSFixture* FX = C.Fixtures.Find(F->Type)) WaterTanks += FX->Cap / 20.f;
	}
	const float EMult = UpgradeLevel(TEXT("efficient_leds")) > 0 ? 0.7f : 1.f;
	const float WMult = UpgradeLevel(TEXT("water_recycling")) > 0 ? 0.7f : 1.f;
	R.Electric = (10.f + 4.f * Tanks + Equip + 6.f * Expansion) * EMult;
	R.Water = (3.f + 1.5f * WaterTanks + 4.f * Today.WaterChanges) * WMult;
	R.Rent = 45.f + 35.f * Expansion;
	Accrued.FindOrAdd(TEXT("Electricity")) += R.Electric;
	Accrued.FindOrAdd(TEXT("Water")) += R.Water;
	Accrued.FindOrAdd(TEXT("Rent")) += R.Rent;
	if (Day % BILL_PERIOD == 0)
	{
		for (auto& A : Accrued)
		{
			if (A.Value <= 0.01f) continue;
			FFSBill B;
			B.Kind = A.Key; B.Amount = Snap(A.Value); B.Issued = Day; B.Due = Day + BILL_PERIOD;
			Bills.Add(B);
			R.NewBills.Add(B);
			A.Value = 0.f;
		}
	}
	return R;
}

void UFSGame::StartNextDay()
{
	Day++;
	TrackMax(TEXT("days"), Day);
	Minutes = START_MIN;
	bClosing = false;
	bStoreOpen = false;
	bPowerOut = bWaterOff = bLockedOut = false;
	for (FFSBill& B : Bills)
	{
		if (B.bPaid || Day <= B.Due) continue;
		if (!B.bLate) { B.bLate = true; B.Amount = Snap(B.Amount * 1.10f); }
		else B.Amount = Snap(B.Amount * 1.05f);
		const int32 Over = Day - B.Due;
		if (B.Kind == TEXT("Electricity") && Over >= 2) bPowerOut = true;
		if (B.Kind == TEXT("Water") && Over >= 2) bWaterOff = true;
		if (B.Kind == TEXT("Rent") && Over >= 4) bLockedOut = true;
	}
	if (bPowerOut) Notify(TEXT("POWER CUT! Electricity bill is overdue - filters and lights are off!"), FLinearColor(1, 0.3f, 0.3f));
	if (bWaterOff) Notify(TEXT("WATER SHUT OFF! Pay the water bill to do water changes."), FLinearColor(1, 0.3f, 0.3f));
	if (bLockedOut) Notify(TEXT("LOCKED OUT! Rent is very late. Pay it at the computer to reopen."), FLinearColor(1, 0.3f, 0.3f));
	ResetToday();
	PhoneNewDay();
}

TArray<int32> UFSGame::UnpaidBills() const
{
	TArray<int32> Out;
	for (int32 I = 0; I < Bills.Num(); ++I) if (!Bills[I].bPaid) Out.Add(I);
	return Out;
}

bool UFSGame::PayBill(int32 Index)
{
	if (!Bills.IsValidIndex(Index) || Bills[Index].bPaid) return false;
	FFSBill& B = Bills[Index];
	if (!Spend(B.Amount, TEXT("bills_paid"))) return false;
	B.bPaid = true;
	if (!B.bLate) Track(TEXT("bills_on_time"));
	bool E = false, W = false, R = false;
	for (const FFSBill& O : Bills)
	{
		if (O.bPaid || Day <= O.Due) continue;
		if (O.Kind == TEXT("Electricity") && Day - O.Due >= 2) E = true;
		if (O.Kind == TEXT("Water") && Day - O.Due >= 2) W = true;
		if (O.Kind == TEXT("Rent") && Day - O.Due >= 4) R = true;
	}
	bPowerOut = E; bWaterOff = W; bLockedOut = R;
	Notify(FString::Printf(TEXT("Paid %s bill: %s"), *B.Kind, *Money2(B.Amount)), FLinearColor(0.6f, 1, 0.6f));
	return true;
}

// ------------------------------------------------------------------ decoration
static float DecorCost(const FString& Kind, const FString& Id, bool& bFound)
{
	const FFSCatalog& C = FFSCatalog::Get();
	bFound = true;
	if (Kind == TEXT("wall") && C.WallPaints.Contains(Id)) return C.WallPaints[Id].Cost;
	if (Kind == TEXT("trim") && C.Trims.Contains(Id)) return C.Trims[Id].Cost;
	if (Kind == TEXT("floor") && C.Floors.Contains(Id)) return C.Floors[Id].Cost;
	if (Kind == TEXT("poster") && C.Posters.Contains(Id)) return C.Posters[Id].Cost;
	bFound = false;
	return 0.f;
}

bool UFSGame::DecorOwns(const FString& Kind, const FString& Id) const
{
	bool bFound;
	const float Cost = DecorCost(Kind, Id, bFound);
	return bFound && (Cost <= 0.f || DecorOwned.Contains(Kind + TEXT(":") + Id));
}

bool UFSGame::SetDecor(const FString& Kind, const FString& Id, int32 Slot)
{
	if (!Id.IsEmpty() && !DecorOwns(Kind, Id))
	{
		bool bFound;
		const float Cost = DecorCost(Kind, Id, bFound);
		if (!bFound || !Spend(Cost)) return false;
		DecorOwned.Add(Kind + TEXT(":") + Id);
	}
	if (Kind == TEXT("poster"))
	{
		if (Id.IsEmpty()) DecorPosters.Remove(Slot);
		else DecorPosters.Add(Slot, Id);
	}
	else if (Kind == TEXT("wall")) DecorWall = Id;
	else if (Kind == TEXT("trim")) DecorTrim = Id;
	else if (Kind == TEXT("floor")) DecorFloor = Id;
	TrackMax(TEXT("decor_score"), DecorScore());
	DecorVersion++;
	return true;
}

int32 UFSGame::DecorScore() const
{
	int32 S = 0;
	if (DecorWall != TEXT("white")) S += 2;
	if (DecorTrim != TEXT("marine")) S += 1;
	if (DecorFloor != TEXT("gray")) S += 2;
	S += FMath::Min(DecorPosters.Num(), 5);
	return FMath::Min(S, 10);
}

// ------------------------------------------------------------------ save / load
FString UFSGame::SavePath() const { return FPaths::ProjectSavedDir() / TEXT("SaveGames/aquarium_shop_save.json"); }
bool UFSGame::HasSave() const { return FPaths::FileExists(SavePath()); }

void UFSGame::SaveGame(const TArray<FFSBoxSave>& WorldBoxes)
{
	Boxes = WorldBoxes;
	FJObj D = MakeShared<FJsonObject>();
	D->SetNumberField(TEXT("version"), 1);
	D->SetStringField(TEXT("store_name"), StoreName);
	D->SetNumberField(TEXT("money"), Money);
	D->SetNumberField(TEXT("day"), Day);
	D->SetNumberField(TEXT("reputation"), Reputation);
	D->SetNumberField(TEXT("xp"), Xp);
	D->SetNumberField(TEXT("expansion"), Expansion);
	D->SetObjectField(TEXT("upgrades"), NumMap(Upgrades));
	FJObj Lic = MakeShared<FJsonObject>();
	for (const auto& L : Licenses) Lic->SetBoolField(L.Key, true);
	D->SetObjectField(TEXT("licenses"), Lic);
	D->SetObjectField(TEXT("prices"), NumMap(Prices));
	D->SetObjectField(TEXT("backstock"), NumMap(Backstock));
	TArray<FVal> Fx;
	for (const TSharedPtr<FFSFixtureData>& F : Fixtures) Fx.Add(MakeShared<FJsonValueObject>(FSJson::FixtureToJson(*F)));
	D->SetArrayField(TEXT("fixtures"), Fx);
	TArray<FVal> Bx;
	for (const FFSBoxSave& B : Boxes)
	{
		FJObj O = MakeShared<FJsonObject>();
		O->SetStringField(TEXT("type"), B.Type);
		O->SetStringField(TEXT("id"), B.Id);
		O->SetNumberField(TEXT("count"), B.Count);
		O->SetBoolField(TEXT("delivery"), B.bDelivery);
		TArray<FVal> Pos;
		Pos.Add(MakeShared<FJsonValueNumber>(B.Pos.X));
		Pos.Add(MakeShared<FJsonValueNumber>(B.Pos.Y));
		Pos.Add(MakeShared<FJsonValueNumber>(B.Pos.Z));
		O->SetArrayField(TEXT("pos"), Pos);
		Bx.Add(MakeShared<FJsonValueObject>(O));
	}
	D->SetArrayField(TEXT("boxes"), Bx);
	TArray<FVal> Em;
	for (const FFSEmployee& E : Employees)
	{
		FJObj O = MakeShared<FJsonObject>();
		O->SetStringField(TEXT("type"), E.Type);
		O->SetStringField(TEXT("name"), E.Name);
		Em.Add(MakeShared<FJsonValueObject>(O));
	}
	D->SetArrayField(TEXT("employees"), Em);
	TArray<FVal> Bi;
	for (const FFSBill& B : Bills)
	{
		FJObj O = MakeShared<FJsonObject>();
		O->SetStringField(TEXT("kind"), B.Kind);
		O->SetNumberField(TEXT("amount"), B.Amount);
		O->SetNumberField(TEXT("issued"), B.Issued);
		O->SetNumberField(TEXT("due"), B.Due);
		O->SetBoolField(TEXT("paid"), B.bPaid);
		O->SetBoolField(TEXT("late"), B.bLate);
		Bi.Add(MakeShared<FJsonValueObject>(O));
	}
	D->SetArrayField(TEXT("bills"), Bi);
	D->SetObjectField(TEXT("accrued"), NumMap(Accrued));
	TArray<FVal> Po;
	for (const FFSOrder& O : PendingOrders)
	{
		FJObj OO = MakeShared<FJsonObject>();
		TArray<FVal> It;
		for (const FFSOrderItem& I : O.Items)
		{
			FJObj IO = MakeShared<FJsonObject>();
			IO->SetStringField(TEXT("type"), I.Type);
			IO->SetStringField(TEXT("id"), I.Id);
			IO->SetNumberField(TEXT("count"), I.Count);
			It.Add(MakeShared<FJsonValueObject>(IO));
		}
		OO->SetArrayField(TEXT("items"), It);
		OO->SetNumberField(TEXT("arrive_day"), O.ArriveDay);
		OO->SetNumberField(TEXT("arrive_min"), O.ArriveMin);
		Po.Add(MakeShared<FJsonValueObject>(OO));
	}
	D->SetArrayField(TEXT("pending_orders"), Po);
	D->SetNumberField(TEXT("uid_counter"), UidCounter);
	D->SetBoolField(TEXT("power_out"), bPowerOut);
	D->SetBoolField(TEXT("water_off"), bWaterOff);
	D->SetBoolField(TEXT("locked_out"), bLockedOut);
	D->SetObjectField(TEXT("stats"), NumMap(Stats));
	D->SetObjectField(TEXT("achievements"), NumMap(AchievementsDone));
	D->SetNumberField(TEXT("followers"), Followers);
	TArray<FVal> Ps;
	for (const FFSPost& P : Posts)
	{
		FJObj O = MakeShared<FJsonObject>();
		O->SetNumberField(TEXT("id"), P.Id);
		O->SetStringField(TEXT("user"), P.User);
		O->SetStringField(TEXT("color"), P.Color);
		O->SetNumberField(TEXT("stars"), P.Stars);
		O->SetStringField(TEXT("text"), P.Text);
		O->SetNumberField(TEXT("likes"), P.Likes);
		O->SetBoolField(TEXT("liked"), P.bLiked);
		O->SetNumberField(TEXT("day"), P.Day);
		O->SetNumberField(TEXT("min"), P.Min);
		O->SetStringField(TEXT("photo"), P.Photo);
		if (P.bOwn) { O->SetBoolField(TEXT("own"), true); O->SetNumberField(TEXT("score"), P.Score); }
		Ps.Add(MakeShared<FJsonValueObject>(O));
	}
	D->SetArrayField(TEXT("posts"), Ps);
	FJObj Dec = MakeShared<FJsonObject>();
	Dec->SetStringField(TEXT("wall"), DecorWall);
	Dec->SetStringField(TEXT("trim"), DecorTrim);
	Dec->SetStringField(TEXT("floor"), DecorFloor);
	FJObj Pst = MakeShared<FJsonObject>();
	for (const auto& P : DecorPosters) Pst->SetStringField(FString::FromInt(P.Key), P.Value);
	Dec->SetObjectField(TEXT("posters"), Pst);
	D->SetObjectField(TEXT("decor"), Dec);
	D->SetArrayField(TEXT("decor_owned"), StrArr(DecorOwned));
	TArray<FVal> Ms;
	for (const FFSMessage& M : Messages)
	{
		FJObj O = MakeShared<FJsonObject>();
		O->SetStringField(TEXT("from"), M.From);
		O->SetStringField(TEXT("text"), M.Text);
		O->SetNumberField(TEXT("day"), M.Day);
		O->SetNumberField(TEXT("min"), M.Min);
		O->SetBoolField(TEXT("read"), M.bRead);
		O->SetStringField(TEXT("kind"), M.Kind);
		Ms.Add(MakeShared<FJsonValueObject>(O));
	}
	D->SetArrayField(TEXT("messages"), Ms);
	D->SetStringField(TEXT("weather"), Weather);
	D->SetArrayField(TEXT("forecast"), StrArr(Forecast));
	FJObj Deal = MakeShared<FJsonObject>();
	if (!DealCat.IsEmpty())
	{
		Deal->SetStringField(TEXT("cat"), DealCat);
		Deal->SetNumberField(TEXT("pct"), DealPct);
		Deal->SetNumberField(TEXT("day"), DealDay);
	}
	D->SetObjectField(TEXT("deal"), Deal);

	FString Out;
	TSharedRef<TJsonWriter<>> W = TJsonWriterFactory<>::Create(&Out);
	FJsonSerializer::Serialize(D.ToSharedRef(), W);
	FFileHelper::SaveStringToFile(Out, *SavePath(), FFileHelper::EEncodingOptions::ForceUTF8WithoutBOM);
}

bool UFSGame::LoadGame()
{
	FString Text;
	if (!FFileHelper::LoadFileToString(Text, *SavePath())) return false;
	FJObj D;
	TSharedRef<TJsonReader<>> R = TJsonReaderFactory<>::Create(Text);
	if (!FJsonSerializer::Deserialize(R, D) || !D.IsValid()) return false;

	StoreName = Str(D, TEXT("store_name"), StoreName);
	const FJObj Dec = Obj(D, TEXT("decor"));
	DecorWall = Str(Dec, TEXT("wall"), TEXT("white"));
	DecorTrim = Str(Dec, TEXT("trim"), TEXT("marine"));
	DecorFloor = Str(Dec, TEXT("floor"), TEXT("gray"));
	DecorPosters.Empty();
	for (const auto& P : Obj(Dec, TEXT("posters"))->Values) DecorPosters.Add(FCString::Atoi(*P.Key), P.Value->AsString());
	DecorOwned.Empty();
	for (const FVal& V : Arr(D, TEXT("decor_owned"))) DecorOwned.Add(V->AsString());
	DecorVersion++;
	Money = Num(D, TEXT("money"), 1000);
	Day = Int(D, TEXT("day"), 1);
	Reputation = Num(D, TEXT("reputation"), 50);
	Xp = Num(D, TEXT("xp"));
	Expansion = Int(D, TEXT("expansion"));
	Upgrades.Empty();
	for (const auto& P : Obj(D, TEXT("upgrades"))->Values) Upgrades.Add(P.Key, FMath::RoundToInt(P.Value->AsNumber()));
	Licenses.Empty();
	for (const auto& P : Obj(D, TEXT("licenses"))->Values) Licenses.Add(P.Key, true);
	Prices.Empty();
	for (const auto& P : Obj(D, TEXT("prices"))->Values) Prices.Add(P.Key, (float)P.Value->AsNumber());
	Backstock.Empty();
	for (const auto& P : Obj(D, TEXT("backstock"))->Values) Backstock.Add(P.Key, FMath::RoundToInt(P.Value->AsNumber()));
	Fixtures.Empty();
	for (const FVal& V : Arr(D, TEXT("fixtures")))
		if (TSharedPtr<FFSFixtureData> F = FSJson::FixtureFromJson(V->AsObject())) Fixtures.Add(F);
	Boxes.Empty();
	for (const FVal& V : Arr(D, TEXT("boxes")))
	{
		const FJObj O = V->AsObject();
		FFSBoxSave B;
		B.Type = Str(O, TEXT("type")); B.Id = Str(O, TEXT("id")); B.Count = Int(O, TEXT("count"), 1); B.bDelivery = Bool(O, TEXT("delivery"));
		const TArray<FVal>& P = Arr(O, TEXT("pos"));
		if (P.Num() == 3) B.Pos = FVector(P[0]->AsNumber(), P[1]->AsNumber(), P[2]->AsNumber());
		Boxes.Add(B);
	}
	Employees.Empty();
	for (const FVal& V : Arr(D, TEXT("employees")))
		Employees.Add({Str(V->AsObject(), TEXT("type")), Str(V->AsObject(), TEXT("name"))});
	Bills.Empty();
	for (const FVal& V : Arr(D, TEXT("bills")))
	{
		const FJObj O = V->AsObject();
		FFSBill B;
		B.Kind = Str(O, TEXT("kind")); B.Amount = Num(O, TEXT("amount")); B.Issued = Int(O, TEXT("issued")); B.Due = Int(O, TEXT("due"));
		B.bPaid = Bool(O, TEXT("paid")); B.bLate = Bool(O, TEXT("late"));
		Bills.Add(B);
	}
	Accrued = {{TEXT("Electricity"), 0.f}, {TEXT("Water"), 0.f}, {TEXT("Rent"), 0.f}};
	for (const auto& P : Obj(D, TEXT("accrued"))->Values) Accrued.Add(P.Key, (float)P.Value->AsNumber());
	PendingOrders.Empty();
	for (const FVal& V : Arr(D, TEXT("pending_orders")))
	{
		const FJObj O = V->AsObject();
		FFSOrder Ord;
		Ord.ArriveDay = Int(O, TEXT("arrive_day"), Day);
		Ord.ArriveMin = Num(O, TEXT("arrive_min"), START_MIN);
		for (const FVal& IV : Arr(O, TEXT("items")))
		{
			const FJObj I = IV->AsObject();
			Ord.Items.Add({Str(I, TEXT("type")), Str(I, TEXT("id")), Int(I, TEXT("count"), 1)});
		}
		PendingOrders.Add(Ord);
	}
	UidCounter = Int(D, TEXT("uid_counter"), 1);
	bPowerOut = Bool(D, TEXT("power_out"));
	bWaterOff = Bool(D, TEXT("water_off"));
	bLockedOut = Bool(D, TEXT("locked_out"));
	Stats.Empty();
	for (const auto& P : Obj(D, TEXT("stats"))->Values) Stats.Add(P.Key, (float)P.Value->AsNumber());
	AchievementsDone.Empty();
	for (const auto& P : Obj(D, TEXT("achievements"))->Values) AchievementsDone.Add(P.Key, FMath::RoundToInt(P.Value->AsNumber()));
	Followers = Int(D, TEXT("followers"), 12);
	Posts.Empty();
	for (const FVal& V : Arr(D, TEXT("posts")))
	{
		const FJObj O = V->AsObject();
		FFSPost P;
		P.Id = Int(O, TEXT("id")); P.User = Str(O, TEXT("user")); P.Color = Str(O, TEXT("color")); P.Stars = Int(O, TEXT("stars"), 5);
		P.Text = Str(O, TEXT("text")); P.Likes = Int(O, TEXT("likes")); P.bLiked = Bool(O, TEXT("liked")); P.Day = Int(O, TEXT("day"), 1);
		P.Min = Num(O, TEXT("min")); P.Photo = Str(O, TEXT("photo")); P.bOwn = Bool(O, TEXT("own")); P.Score = Num(O, TEXT("score"));
		Posts.Add(P);
	}
	Messages.Empty();
	for (const FVal& V : Arr(D, TEXT("messages")))
	{
		const FJObj O = V->AsObject();
		FFSMessage M;
		M.From = Str(O, TEXT("from")); M.Text = Str(O, TEXT("text")); M.Day = Int(O, TEXT("day"), 1); M.Min = Num(O, TEXT("min"));
		M.bRead = Bool(O, TEXT("read")); M.Kind = Str(O, TEXT("kind"));
		Messages.Add(M);
	}
	Weather = Str(D, TEXT("weather"), TEXT("sunny"));
	if (!WeatherTable().Contains(Weather)) Weather = TEXT("sunny");
	Forecast.Empty();
	for (const FVal& V : Arr(D, TEXT("forecast"))) Forecast.Add(V->AsString());
	if (Forecast.Num() < 3) Forecast = {RollWeather(), RollWeather(), RollWeather()};
	const FJObj Deal = Obj(D, TEXT("deal"));
	DealCat = Str(Deal, TEXT("cat"));
	DealPct = Num(Deal, TEXT("pct"));
	DealDay = Int(Deal, TEXT("day"), -1);
	Minutes = START_MIN;
	bStoreOpen = false;
	bClosing = false;
	ResetToday();
	bRunning = true;
	return true;
}
