#include "FSCatalog.h"
#include "Dom/JsonObject.h"
#include "Serialization/JsonReader.h"
#include "Serialization/JsonSerializer.h"
#include "Misc/FileHelper.h"
#include "Misc/Paths.h"

FLinearColor FSHexColor(const FString& Hex)
{
	FString H = Hex;
	H.RemoveFromStart(TEXT("#"));
	// Godot colours are sRGB like FColor: convert so they look the same in Unreal
	return FLinearColor(FColor::FromHex(H));
}

namespace
{
	using FObj = TSharedPtr<FJsonObject>;
	float Num(const FObj& O, const TCHAR* K, float D = 0.f) { double V; return O->TryGetNumberField(K, V) ? (float)V : D; }
	int32 Int(const FObj& O, const TCHAR* K, int32 D = 0) { double V; return O->TryGetNumberField(K, V) ? FMath::RoundToInt((float)V) : D; }
	FString Str(const FObj& O, const TCHAR* K, const FString& D = FString()) { FString V; return O->TryGetStringField(K, V) ? V : D; }
	bool Bool(const FObj& O, const TCHAR* K, bool D = false) { bool V; return O->TryGetBoolField(K, V) ? V : D; }
	FLinearColor Col(const FObj& O, const TCHAR* K) { return FSHexColor(Str(O, K, TEXT("ffffff"))); }

	template <typename F>
	void EachObj(const FObj& Root, const TCHAR* Key, F&& Fn)
	{
		const TSharedPtr<FJsonObject>* Sub;
		if (!Root->TryGetObjectField(Key, Sub)) return;
		for (const auto& Pair : (*Sub)->Values)
		{
			const TSharedPtr<FJsonObject>* O;
			if (Pair.Value->TryGetObject(O)) Fn(Pair.Key, *O);
		}
	}
	template <typename F>
	void EachArr(const FObj& Root, const TCHAR* Key, F&& Fn)
	{
		const TArray<TSharedPtr<FJsonValue>>* A;
		if (!Root->TryGetArrayField(Key, A)) return;
		for (const auto& V : *A) Fn(V);
	}
}

const FFSCatalog& FFSCatalog::Get()
{
	static FFSCatalog Cat;
	if (!Cat.bLoaded) Cat.Load();
	return Cat;
}

void FFSCatalog::Load()
{
	bLoaded = true;
	FString Text;
	const FString Path = FPaths::ProjectContentDir() / TEXT("Data/catalog.json");
	if (!FFileHelper::LoadFileToString(Text, *Path))
	{
		UE_LOG(LogTemp, Error, TEXT("FishStore: missing catalog %s"), *Path);
		return;
	}
	FObj Root;
	TSharedRef<TJsonReader<>> Reader = TJsonReaderFactory<>::Create(Text);
	if (!FJsonSerializer::Deserialize(Reader, Root) || !Root.IsValid())
	{
		UE_LOG(LogTemp, Error, TEXT("FishStore: catalog.json does not parse"));
		return;
	}

	EachObj(Root, TEXT("products"), [this](const FString& K, const FObj& O) {
		FFSProduct P;
		P.Id = K; P.Name = Str(O, TEXT("name")); P.Cat = Str(O, TEXT("cat")); P.Size = Str(O, TEXT("size"), TEXT("s"));
		P.Shape = Str(O, TEXT("shape")); P.Lic = Str(O, TEXT("lic")); P.Install = Str(O, TEXT("install"));
		P.Plant = Str(O, TEXT("plant")); P.Decor = Str(O, TEXT("decor"));
		P.Cost = Num(O, TEXT("cost")); P.Price = Num(O, TEXT("price")); P.Box = FMath::Max(1, Int(O, TEXT("box"), 1));
		P.Tier = Int(O, TEXT("tier")); P.bSalt = Bool(O, TEXT("salt")); P.Color = Col(O, TEXT("color"));
		Products.Add(K, P); ProductOrder.Add(K);
	});
	EachObj(Root, TEXT("fish"), [this](const FString& K, const FObj& O) {
		FFSFish F;
		F.Id = K; F.Name = Str(O, TEXT("name")); F.Shape = Str(O, TEXT("shape")); F.Water = Str(O, TEXT("water"), TEXT("fresh"));
		F.Zone = Str(O, TEXT("zone"), TEXT("mid")); F.Lic = Str(O, TEXT("lic"));
		F.Cost = Num(O, TEXT("cost")); F.Price = Num(O, TEXT("price")); F.Size = Num(O, TEXT("size"), 1);
		F.Len = Num(O, TEXT("len"), 0.05f); F.Shy = Num(O, TEXT("shy"), 0.3f); F.Playful = Num(O, TEXT("playful"), 0.4f);
		F.Hardy = Num(O, TEXT("hardy"), 0.5f); F.Algae = Num(O, TEXT("algae")); F.MinW = Num(O, TEXT("min_w"));
		F.Pattern = Int(O, TEXT("pattern")); F.Batch = FMath::Max(1, Int(O, TEXT("batch"), 2));
		F.bSchool = Bool(O, TEXT("school")); F.bShark = Bool(O, TEXT("shark")); F.bJelly = Bool(O, TEXT("jelly"));
		F.C1 = Col(O, TEXT("c1")); F.C2 = Col(O, TEXT("c2")); F.C3 = Col(O, TEXT("c3"));
		Fish.Add(K, F); FishOrder.Add(K);
	});
	EachObj(Root, TEXT("plants"), [this](const FString& K, const FObj& O) {
		FFSPlant P; P.Id = K; P.Name = Str(O, TEXT("name")); P.Kind = Str(O, TEXT("kind")); P.Color = Col(O, TEXT("color"));
		P.Height = Num(O, TEXT("height"), 0.15f); P.bSalt = Bool(O, TEXT("salt"));
		Plants.Add(K, P);
	});
	EachObj(Root, TEXT("decor"), [this](const FString& K, const FObj& O) {
		FFSDecor D; D.Id = K; D.Name = Str(O, TEXT("name")); D.Kind = Str(O, TEXT("kind")); D.Color = Col(O, TEXT("color"));
		D.Size = Num(O, TEXT("size"), 0.1f); D.bHide = Bool(O, TEXT("hide"));
		Decor.Add(K, D);
	});
	EachObj(Root, TEXT("fixtures"), [this](const FString& K, const FObj& O) {
		FFSFixture F; F.Id = K; F.Name = Str(O, TEXT("name")); F.Kind = Str(O, TEXT("kind")); F.Water = Str(O, TEXT("water"), TEXT("fresh"));
		F.Lic = Str(O, TEXT("lic")); F.Cost = Num(O, TEXT("cost")); F.W = Num(O, TEXT("w"), 1); F.D = Num(O, TEXT("d"), 0.4f);
		F.H = Num(O, TEXT("h"), 0.5f); F.Cap = Int(O, TEXT("cap"), 10); F.Levels = Int(O, TEXT("levels")); F.Cols = Int(O, TEXT("cols"));
		F.bJelly = Bool(O, TEXT("jelly")); F.bShark = Bool(O, TEXT("shark"));
		Fixtures.Add(K, F); FixtureOrder.Add(K);
	});
	EachObj(Root, TEXT("upgrades"), [this](const FString& K, const FObj& O) {
		FFSUpgrade U; U.Id = K; U.Name = Str(O, TEXT("name")); U.Desc = Str(O, TEXT("desc")); U.Cost = Num(O, TEXT("cost"));
		U.Level = Int(O, TEXT("level"), 1); U.Max = Int(O, TEXT("max"), 1);
		Upgrades.Add(K, U); UpgradeOrder.Add(K);
	});
	EachObj(Root, TEXT("licenses"), [this](const FString& K, const FObj& O) {
		FFSLicense L; L.Id = K; L.Name = Str(O, TEXT("name")); L.Desc = Str(O, TEXT("desc")); L.Cost = Num(O, TEXT("cost"));
		L.Level = Int(O, TEXT("level"), 1);
		Licenses.Add(K, L); LicenseOrder.Add(K);
	});
	EachObj(Root, TEXT("staff"), [this](const FString& K, const FObj& O) {
		FFSStaff S; S.Id = K; S.Name = Str(O, TEXT("name")); S.Desc = Str(O, TEXT("desc")); S.Wage = Num(O, TEXT("wage"));
		S.Unlock = Num(O, TEXT("unlock")); S.Max = Int(O, TEXT("max"), 1);
		Staff.Add(K, S); StaffOrder.Add(K);
	});
	EachObj(Root, TEXT("breed"), [this](const FString& K, const FObj& O) {
		FFSBreed B; B.Kind = Str(O, TEXT("kind")); B.Needs = Str(O, TEXT("needs")); B.Spot = Str(O, TEXT("spot"), TEXT("floor"));
		B.Gest = Num(O, TEXT("gest"), 20); B.Rate = Num(O, TEXT("rate"), 0.01f); B.Grow = Num(O, TEXT("grow"), 48); B.Q = Num(O, TEXT("q"), 50);
		const TArray<TSharedPtr<FJsonValue>>* Brood;
		if (O->TryGetArrayField(TEXT("brood"), Brood) && Brood->Num() == 2)
		{
			B.BroodMin = FMath::RoundToInt((*Brood)[0]->AsNumber());
			B.BroodMax = FMath::RoundToInt((*Brood)[1]->AsNumber());
		}
		Breed.Add(K, B);
	});
	const TSharedPtr<FJsonObject>* Subs;
	if (Root->TryGetObjectField(TEXT("substrate_colors"), Subs))
		for (const auto& P : (*Subs)->Values) SubstrateColors.Add(P.Key, FSHexColor(P.Value->AsString()));
	EachArr(Root, TEXT("categories"), [this](const TSharedPtr<FJsonValue>& V) { Categories.Add(V->AsString()); });
	EachArr(Root, TEXT("staff_names"), [this](const TSharedPtr<FJsonValue>& V) { StaffNames.Add(V->AsString()); });
	EachArr(Root, TEXT("reef_lights"), [this](const TSharedPtr<FJsonValue>& V) { ReefLights.Add(FMath::RoundToInt(V->AsNumber())); });
	EachArr(Root, TEXT("expansions"), [this](const TSharedPtr<FJsonValue>& V) {
		const FObj O = V->AsObject();
		FFSExpansion E; E.Name = Str(O, TEXT("name")); E.Cost = Num(O, TEXT("cost")); E.Level = Int(O, TEXT("level"), 1);
		Expansions.Add(E);
	});
	EachArr(Root, TEXT("light_tiers"), [this](const TSharedPtr<FJsonValue>& V) {
		const FObj O = V->AsObject();
		FFSLightTier L; L.Name = Str(O, TEXT("name")); L.Color = Col(O, TEXT("color")); L.Energy = Num(O, TEXT("energy"));
		L.Growth = Num(O, TEXT("growth"), 1);
		LightTiers.Add(L);
	});
	EachArr(Root, TEXT("achievements"), [this](const TSharedPtr<FJsonValue>& V) {
		const FObj O = V->AsObject();
		FFSAchievement A; A.Id = Str(O, TEXT("id")); A.Name = Str(O, TEXT("name")); A.Desc = Str(O, TEXT("desc"));
		A.Stat = Str(O, TEXT("stat")); A.Goal = Num(O, TEXT("goal"), 1); A.Reward = Num(O, TEXT("reward"));
		Achievements.Add(A);
	});
	auto Paints = [&Root](const TCHAR* Key, TMap<FString, FFSPaint>& Out, TArray<FString>& Order) {
		EachObj(Root, Key, [&](const FString& K, const FObj& O) {
			FFSPaint P; P.Id = K; P.Name = Str(O, TEXT("name")); P.Color = Col(O, TEXT("color")); P.Cost = Num(O, TEXT("cost"));
			Out.Add(K, P); Order.Add(K);
		});
	};
	Paints(TEXT("wall_paints"), WallPaints, WallOrder);
	Paints(TEXT("trims"), Trims, TrimOrder);
	EachObj(Root, TEXT("floors"), [this](const FString& K, const FObj& O) {
		FFSFloor F; F.Id = K; F.Name = Str(O, TEXT("name")); F.A = Col(O, TEXT("a")); F.B = Col(O, TEXT("b"));
		F.Mode = Int(O, TEXT("mode")); F.Tile = Num(O, TEXT("tile"), 1); F.Cost = Num(O, TEXT("cost"));
		Floors.Add(K, F); FloorOrder.Add(K);
	});
	EachObj(Root, TEXT("posters"), [this](const FString& K, const FObj& O) {
		FFSPoster P; P.Id = K; P.Name = Str(O, TEXT("name")); P.Title = Str(O, TEXT("title")); P.Sub = Str(O, TEXT("sub"));
		P.Shape = Str(O, TEXT("shape")); P.Bg1 = Col(O, TEXT("bg1")); P.Bg2 = Col(O, TEXT("bg2")); P.Fish = Col(O, TEXT("fish"));
		P.Accent = Col(O, TEXT("accent")); P.Cost = Num(O, TEXT("cost"));
		Posters.Add(K, P); PosterOrder.Add(K);
	});
	UE_LOG(LogTemp, Log, TEXT("FishStore: catalog loaded (%d products, %d fish)"), Products.Num(), Fish.Num());
}

FString FFSCatalog::ItemName(const FString& Id) const
{
	if (const FFSProduct* P = Products.Find(Id)) return P->Name;
	if (const FFSFish* F = Fish.Find(Id)) return F->Name;
	if (const FFSFixture* X = Fixtures.Find(Id)) return X->Name;
	return Id;
}

float FFSCatalog::MarketPrice(const FString& Id) const
{
	if (const FFSProduct* P = Products.Find(Id)) return P->Price;
	if (const FFSFish* F = Fish.Find(Id)) return F->Price;
	return 0.f;
}

int32 FFSCatalog::SlotCapacity(const FString& Pid) const
{
	const FFSProduct* P = Products.Find(Pid);
	if (!P) return 0;
	if (P->Size == TEXT("s")) return 12;
	if (P->Size == TEXT("m")) return 6;
	if (P->Size == TEXT("l")) return 3;
	return 1;
}

TArray<FFSSlot> FFSCatalog::GetSlots(int32 Expansion) const
{
	// Store interior spans x in [-8, 8 + 8*expansion], z in [-6, 6] (Godot metres).
	TArray<FFSSlot> Out;
	const int32 Sections = 2 + Expansion;
	for (int32 S = 0; S < Sections; ++S)
	{
		const float X0 = -8.f + 8.f * S;
		for (int32 I = 0; I < 2; ++I)
		{
			const float X = X0 + 2.5f + 3.f * I;
			Out.Add({FString::Printf(TEXT("back_%d_%d"), S, I), FVector(X, 0, -5.35f), 0.f});
			Out.Add({FString::Printf(TEXT("isl_%d_%d_f"), S, I), FVector(X, 0, 0.45f), 0.f});
			Out.Add({FString::Printf(TEXT("isl_%d_%d_b"), S, I), FVector(X, 0, -0.75f), PI});
			if (S > 0) Out.Add({FString::Printf(TEXT("front_%d_%d"), S, I), FVector(X, 0, 5.35f), PI});
		}
	}
	return Out;
}

bool FFSCatalog::SlotById(int32 Expansion, const FString& Id, FFSSlot& Out) const
{
	for (const FFSSlot& S : GetSlots(Expansion))
		if (S.Id == Id) { Out = S; return true; }
	return false;
}

const FFSLightTier& FFSCatalog::Light(int32 Tier) const
{
	static FFSLightTier None;
	if (LightTiers.Num() == 0) return None;
	return LightTiers[FMath::Clamp(Tier, 0, LightTiers.Num() - 1)];
}
