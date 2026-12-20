#include "FSTypes.h"
#include "Dom/JsonValue.h"

namespace
{
	using FVal = TSharedPtr<FJsonValue>;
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
}

FJObj FSJson::FixtureToJson(const FFSFixtureData& F)
{
	FJObj O = MakeShared<FJsonObject>();
	O->SetNumberField(TEXT("uid"), F.Uid);
	O->SetStringField(TEXT("type"), F.Type);
	O->SetStringField(TEXT("slot"), F.Slot);
	if (F.bTank)
	{
		const FFSTankData& T = F.Tank;
		FJObj TO = MakeShared<FJsonObject>();
		TArray<FVal> Fish;
		for (const FFSFishData& X : T.Fish)
		{
			FJObj FO = MakeShared<FJsonObject>();
			FO->SetStringField(TEXT("sp"), X.Sp);
			FO->SetNumberField(TEXT("health"), X.Health);
			FO->SetNumberField(TEXT("hunger"), X.Hunger);
			FO->SetBoolField(TEXT("sick"), X.bSick);
			FO->SetBoolField(TEXT("dead"), X.bDead);
			FO->SetNumberField(TEXT("uid"), X.Uid);
			FO->SetNumberField(TEXT("dead_time"), X.DeadTime);
			FO->SetStringField(TEXT("sex"), X.Sex);
			if (X.Age >= 0.f) FO->SetNumberField(TEXT("age"), X.Age);
			if (X.Gravid >= 0.f) { FO->SetNumberField(TEXT("gravid"), X.Gravid); FO->SetNumberField(TEXT("gest_total"), X.GestTotal); }
			Fish.Add(MakeShared<FJsonValueObject>(FO));
		}
		TO->SetArrayField(TEXT("fish"), Fish);
		TArray<FVal> Plants;
		for (const FFSPlantData& P : T.Plants)
		{
			FJObj PO = MakeShared<FJsonObject>();
			PO->SetStringField(TEXT("id"), P.Id);
			PO->SetNumberField(TEXT("x"), P.X);
			PO->SetNumberField(TEXT("z"), P.Z);
			PO->SetNumberField(TEXT("growth"), P.Growth);
			if (P.Bleach > 0.f) PO->SetNumberField(TEXT("bleach"), P.Bleach);
			Plants.Add(MakeShared<FJsonValueObject>(PO));
		}
		TO->SetArrayField(TEXT("plants"), Plants);
		TArray<FVal> Decor;
		for (const FFSDecorData& D : T.Decor)
		{
			FJObj DO = MakeShared<FJsonObject>();
			DO->SetStringField(TEXT("id"), D.Id);
			DO->SetNumberField(TEXT("x"), D.X);
			DO->SetNumberField(TEXT("z"), D.Z);
			DO->SetNumberField(TEXT("rot"), D.Rot);
			Decor.Add(MakeShared<FJsonValueObject>(DO));
		}
		TO->SetArrayField(TEXT("decor"), Decor);
		TArray<FVal> Eggs;
		for (const FFSEggData& E : T.Eggs)
		{
			FJObj EO = MakeShared<FJsonObject>();
			EO->SetStringField(TEXT("sp"), E.Sp);
			EO->SetNumberField(TEXT("n"), E.N);
			EO->SetNumberField(TEXT("t"), E.T);
			EO->SetNumberField(TEXT("x"), E.P.X);
			EO->SetNumberField(TEXT("y"), E.P.Y);
			EO->SetNumberField(TEXT("z"), E.P.Z);
			Eggs.Add(MakeShared<FJsonValueObject>(EO));
		}
		TO->SetArrayField(TEXT("eggs"), Eggs);
		FJObj Court = MakeShared<FJsonObject>();
		for (const auto& C : T.Court) Court->SetNumberField(C.Key, C.Value);
		TO->SetObjectField(TEXT("court"), Court);
		TO->SetStringField(TEXT("substrate"), T.Substrate);
		TO->SetNumberField(TEXT("dirt"), T.Dirt);
		TO->SetNumberField(TEXT("algae"), T.Algae);
		TO->SetNumberField(TEXT("filter"), T.Filter);
		TO->SetNumberField(TEXT("light"), T.Light);
		TO->SetBoolField(TEXT("heater"), T.bHeater);
		TO->SetBoolField(TEXT("air"), T.bAir);
		TO->SetBoolField(TEXT("co2"), T.bCO2);
		TO->SetBoolField(TEXT("thermo"), T.bThermo);
		TO->SetBoolField(TEXT("skimmer"), T.bSkimmer);
		TO->SetBoolField(TEXT("wave"), T.bWave);
		TO->SetNumberField(TEXT("fert"), T.Fert);
		TO->SetNumberField(TEXT("medicated"), T.Medicated);
		TO->SetNumberField(TEXT("fed"), T.Fed);
		TO->SetNumberField(TEXT("coral_fed"), T.CoralFed);
		TO->SetNumberField(TEXT("supp"), T.Supp);
		O->SetObjectField(TEXT("tank"), TO);
	}
	else
	{
		FJObj SO = MakeShared<FJsonObject>();
		TArray<FVal> Slots;
		for (const FFSShelfSlot& S : F.Slots)
		{
			FJObj X = MakeShared<FJsonObject>();
			X->SetStringField(TEXT("pid"), S.Pid);
			X->SetNumberField(TEXT("count"), S.Count);
			Slots.Add(MakeShared<FJsonValueObject>(X));
		}
		SO->SetArrayField(TEXT("slots"), Slots);
		O->SetObjectField(TEXT("shelf"), SO);
	}
	return O;
}

TSharedPtr<FFSFixtureData> FSJson::FixtureFromJson(const FJObj& O)
{
	if (!O.IsValid()) return nullptr;
	TSharedPtr<FFSFixtureData> F = MakeShared<FFSFixtureData>();
	F->Uid = Int(O, TEXT("uid"));
	F->Type = Str(O, TEXT("type"));
	F->Slot = Str(O, TEXT("slot"));
	const TSharedPtr<FJsonObject>* TP;
	const TSharedPtr<FJsonObject>* SP;
	if (O->TryGetObjectField(TEXT("tank"), TP))
	{
		const FJObj& TO = *TP;
		F->bTank = true;
		FFSTankData& T = F->Tank;
		for (const FVal& V : Arr(TO, TEXT("fish")))
		{
			const FJObj X = V->AsObject();
			if (!X.IsValid()) continue;
			FFSFishData D;
			D.Sp = Str(X, TEXT("sp"));
			D.Health = Num(X, TEXT("health"), 100);
			D.Hunger = Num(X, TEXT("hunger"), 10);
			D.bSick = Bool(X, TEXT("sick"));
			D.bDead = Bool(X, TEXT("dead"));
			D.Uid = Int(X, TEXT("uid"));
			D.DeadTime = Num(X, TEXT("dead_time"));
			// fish saved before breeding existed have no sex: derive a stable one from the id
			D.Sex = Str(X, TEXT("sex"), (D.Uid % 2 == 0) ? TEXT("f") : TEXT("m"));
			D.Age = X->HasField(TEXT("age")) ? Num(X, TEXT("age")) : -1.f;
			D.Gravid = X->HasField(TEXT("gravid")) ? Num(X, TEXT("gravid")) : -1.f;
			D.GestTotal = Num(X, TEXT("gest_total"));
			T.Fish.Add(D);
		}
		for (const FVal& V : Arr(TO, TEXT("plants")))
		{
			const FJObj X = V->AsObject();
			if (!X.IsValid()) continue;
			FFSPlantData P;
			P.Id = Str(X, TEXT("id")); P.X = Num(X, TEXT("x")); P.Z = Num(X, TEXT("z"));
			P.Growth = Num(X, TEXT("growth"), 0.3f); P.Bleach = Num(X, TEXT("bleach"));
			T.Plants.Add(P);
		}
		for (const FVal& V : Arr(TO, TEXT("decor")))
		{
			const FJObj X = V->AsObject();
			if (!X.IsValid()) continue;
			FFSDecorData D;
			D.Id = Str(X, TEXT("id")); D.X = Num(X, TEXT("x")); D.Z = Num(X, TEXT("z")); D.Rot = Num(X, TEXT("rot"));
			T.Decor.Add(D);
		}
		for (const FVal& V : Arr(TO, TEXT("eggs")))
		{
			const FJObj X = V->AsObject();
			if (!X.IsValid()) continue;
			FFSEggData E;
			E.Sp = Str(X, TEXT("sp")); E.N = Int(X, TEXT("n")); E.T = Num(X, TEXT("t"));
			E.P = FVector(Num(X, TEXT("x")), Num(X, TEXT("y")), Num(X, TEXT("z")));
			T.Eggs.Add(E);
		}
		const TSharedPtr<FJsonObject>* CP;
		if (TO->TryGetObjectField(TEXT("court"), CP))
			for (const auto& C : (*CP)->Values) T.Court.Add(C.Key, (float)C.Value->AsNumber());
		T.Substrate = Str(TO, TEXT("substrate"), TEXT("gravel_natural"));
		T.Dirt = Num(TO, TEXT("dirt"), 5);
		T.Algae = Num(TO, TEXT("algae"));
		T.Filter = Int(TO, TEXT("filter"), 1);
		T.Light = Int(TO, TEXT("light"), 1);
		T.bHeater = Bool(TO, TEXT("heater"), true);
		T.bAir = Bool(TO, TEXT("air"));
		T.bCO2 = Bool(TO, TEXT("co2"));
		T.bThermo = Bool(TO, TEXT("thermo"));
		T.bSkimmer = Bool(TO, TEXT("skimmer"));
		T.bWave = Bool(TO, TEXT("wave"));
		T.Fert = Num(TO, TEXT("fert"));
		T.Medicated = Num(TO, TEXT("medicated"));
		T.Fed = Num(TO, TEXT("fed"));
		T.CoralFed = Num(TO, TEXT("coral_fed"));
		T.Supp = Num(TO, TEXT("supp"));
	}
	else if (O->TryGetObjectField(TEXT("shelf"), SP))
	{
		for (const FVal& V : Arr(*SP, TEXT("slots")))
		{
			const FJObj X = V->AsObject();
			FFSShelfSlot S;
			if (X.IsValid()) { S.Pid = Str(X, TEXT("pid")); S.Count = Int(X, TEXT("count")); }
			F->Slots.Add(S);
		}
	}
	return F;
}
