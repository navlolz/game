#include "FSMk.h"
#include "GameFramework/Actor.h"
#include "Components/StaticMeshComponent.h"
#include "Components/TextRenderComponent.h"
#include "Components/BoxComponent.h"
#include "Engine/StaticMesh.h"
#include "Materials/MaterialInterface.h"
#include "Materials/MaterialInstanceDynamic.h"
#include "UObject/Package.h"

namespace
{
	UStaticMesh* Shape(const TCHAR* Path)
	{
		static TMap<FString, UStaticMesh*> Cache;
		if (UStaticMesh** Found = Cache.Find(Path)) return *Found;
		UStaticMesh* M = LoadObject<UStaticMesh>(nullptr, Path);
		if (M) M->AddToRoot();
		Cache.Add(Path, M);
		return M;
	}

	UMaterialInterface* Base(bool bGlass)
	{
		static UMaterialInterface* Solid = nullptr;
		static UMaterialInterface* Glass = nullptr;
		static bool bTried = false;
		if (!bTried)
		{
			bTried = true;
			Solid = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/FishStore/Materials/M_FSSolid.M_FSSolid"));
			Glass = LoadObject<UMaterialInterface>(nullptr, TEXT("/Game/FishStore/Materials/M_FSGlass.M_FSGlass"));
			if (!Solid)
			{
				// fallback until the editor has created the project's materials (see Content/Python/init_unreal.py)
				Solid = LoadObject<UMaterialInterface>(nullptr, TEXT("/Engine/BasicShapes/BasicShapeMaterial.BasicShapeMaterial"));
				UE_LOG(LogTemp, Warning, TEXT("FishStore: M_FSSolid not found, using BasicShapeMaterial"));
			}
			if (Solid) Solid->AddToRoot();
			if (Glass) Glass->AddToRoot();
		}
		return bGlass ? Glass : Solid;
	}

	UMaterialInstanceDynamic* Make(UObject* Outer, bool bGlass, const FLinearColor& C, float Rough, float Metal, float Emit)
	{
		UMaterialInterface* B = Base(bGlass);
		if (!B) return nullptr;
		UMaterialInstanceDynamic* M = UMaterialInstanceDynamic::Create(B, Outer ? Outer : GetTransientPackage());
		M->SetVectorParameterValue(TEXT("Color"), FLinearColor(C.R, C.G, C.B, 1.f));
		M->SetScalarParameterValue(TEXT("Roughness"), Rough);
		M->SetScalarParameterValue(TEXT("Metallic"), Metal);
		M->SetScalarParameterValue(TEXT("Emissive"), Emit);
		if (bGlass) M->SetScalarParameterValue(TEXT("Opacity"), C.A);
		return M;
	}

	UMaterialInterface* Cached(bool bGlass, const FLinearColor& C, float Rough, float Metal, float Emit)
	{
		static TMap<FString, TWeakObjectPtr<UMaterialInstanceDynamic>> Cache;
		const FString Key = FString::Printf(TEXT("%d|%.3f|%.3f|%.3f|%.3f|%.2f|%.2f|%.2f"), bGlass ? 1 : 0, C.R, C.G, C.B, C.A, Rough, Metal, Emit);
		if (TWeakObjectPtr<UMaterialInstanceDynamic>* W = Cache.Find(Key))
			if (W->IsValid()) return W->Get();
		UMaterialInstanceDynamic* M = Make(GetTransientPackage(), bGlass, C, Rough, Metal, Emit);
		Cache.Add(Key, M);
		return M;
	}

	template <typename T>
	T* Add(AActor* Owner, USceneComponent* Parent)
	{
		T* C = NewObject<T>(Owner);
		if (Parent) C->SetupAttachment(Parent);
		else Owner->SetRootComponent(C);
		C->RegisterComponent();
		Owner->AddInstanceComponent(C);
		return C;
	}

	UStaticMeshComponent* MeshComp(AActor* Owner, USceneComponent* Parent, UStaticMesh* Mesh, UMaterialInterface* M,
		const FVector& Pos, const FVector& Scale)
	{
		UStaticMeshComponent* C = NewObject<UStaticMeshComponent>(Owner);
		C->SetStaticMesh(Mesh);
		C->SetCollisionEnabled(ECollisionEnabled::NoCollision);
		C->SetGenerateOverlapEvents(false);
		C->SetRelativeLocation(Pos);
		C->SetRelativeScale3D(Scale);
		if (M) C->SetMaterial(0, M);
		if (Parent) C->SetupAttachment(Parent);
		C->RegisterComponent();
		Owner->AddInstanceComponent(C);
		return C;
	}
}

FLinearColor Mk::S(float R, float G, float B, float A)
{
	FLinearColor L = FLinearColor::FromSRGBColor(FColor(
		(uint8)FMath::Clamp(FMath::RoundToInt(R * 255.f), 0, 255),
		(uint8)FMath::Clamp(FMath::RoundToInt(G * 255.f), 0, 255),
		(uint8)FMath::Clamp(FMath::RoundToInt(B * 255.f), 0, 255)));
	L.A = A;
	return L;
}

UMaterialInterface* Mk::Mat(const FLinearColor& C, float Rough, float Metal, float Emit) { return Cached(false, C, Rough, Metal, Emit); }
UMaterialInstanceDynamic* Mk::MatUnique(UObject* Outer, const FLinearColor& C, float Rough, float Metal, float Emit)
{
	return Make(Outer, false, C, Rough, Metal, Emit);
}
bool Mk::HasGlass() { return Base(true) != nullptr; }
UMaterialInterface* Mk::Clear(const FLinearColor& C, float Emit)
{
	return HasGlass() ? Cached(true, C, 0.05f, 0.f, Emit) : nullptr;
}
UMaterialInstanceDynamic* Mk::ClearUnique(UObject* Outer, const FLinearColor& C)
{
	return HasGlass() ? Make(Outer, true, C, 0.05f, 0.f, 0.f) : nullptr;
}

USceneComponent* Mk::Node(AActor* Owner, USceneComponent* Parent, const FVector& GPos, float GRotY)
{
	USceneComponent* C = Add<USceneComponent>(Owner, Parent);
	C->SetRelativeLocationAndRotation(G(GPos), Yaw(GRotY));
	return C;
}

FVector Mk::BoxScale(const FVector& GSize) { return FVector(GSize.X, GSize.Z, GSize.Y); }

UStaticMeshComponent* Mk::Box(AActor* Owner, USceneComponent* Parent, const FVector& GSize, UMaterialInterface* M, const FVector& GPos)
{
	UStaticMeshComponent* C = MeshComp(Owner, Parent, Shape(TEXT("/Engine/BasicShapes/Cube.Cube")), M, G(GPos), BoxScale(GSize));
	if (!M) C->SetVisibility(false);   // see-through material missing: leave the pane out rather than make it opaque
	return C;
}

UStaticMeshComponent* Mk::Box(AActor* Owner, USceneComponent* Parent, const FVector& GSize, const FLinearColor& Col, const FVector& GPos)
{
	return Box(Owner, Parent, GSize, Mat(Col), GPos);
}

UStaticMeshComponent* Mk::Sphere(AActor* Owner, USceneComponent* Parent, float R, UMaterialInterface* M, const FVector& GPos, const FVector& GScale)
{
	return MeshComp(Owner, Parent, Shape(TEXT("/Engine/BasicShapes/Sphere.Sphere")), M, G(GPos),
		FVector(GScale.X, GScale.Z, GScale.Y) * (2.f * R));
}

UStaticMeshComponent* Mk::Cyl(AActor* Owner, USceneComponent* Parent, float R, float H, UMaterialInterface* M, const FVector& GPos)
{
	return MeshComp(Owner, Parent, Shape(TEXT("/Engine/BasicShapes/Cylinder.Cylinder")), M, G(GPos), FVector(2.f * R, 2.f * R, H));
}

UStaticMeshComponent* Mk::Cone(AActor* Owner, USceneComponent* Parent, float R, float H, UMaterialInterface* M, const FVector& GPos)
{
	return MeshComp(Owner, Parent, Shape(TEXT("/Engine/BasicShapes/Cone.Cone")), M, G(GPos), FVector(2.f * R, 2.f * R, H));
}

UTextRenderComponent* Mk::Label(AActor* Owner, USceneComponent* Parent, const FString& Text, float SizeM, const FVector& GPos,
	const FLinearColor& Col, float YawDeg)
{
	UTextRenderComponent* T = NewObject<UTextRenderComponent>(Owner);
	T->SetText(FText::FromString(Text));
	T->SetTextRenderColor(Col.ToFColor(true));
	T->SetWorldSize(SizeM * 100.f);
	T->SetHorizontalAlignment(EHTA_Center);
	T->SetVerticalAlignment(EVRTA_TextCenter);
	T->SetRelativeLocationAndRotation(G(GPos), FRotator(0.f, YawDeg, 0.f));
	T->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	T->SetCastShadow(false);
	if (Parent) T->SetupAttachment(Parent);
	T->RegisterComponent();
	Owner->AddInstanceComponent(T);
	return T;
}

UBoxComponent* Mk::Collider(AActor* Owner, USceneComponent* Parent, const FVector& GSize, const FVector& GPos, bool bNav, bool bBlockPawn)
{
	UBoxComponent* B = NewObject<UBoxComponent>(Owner);
	B->SetBoxExtent(BoxScale(GSize) * 50.f);
	B->SetRelativeLocation(G(GPos));
	B->SetCollisionEnabled(ECollisionEnabled::QueryAndPhysics);
	B->SetCollisionObjectType(ECC_WorldStatic);
	B->SetCollisionResponseToAllChannels(ECR_Block);
	if (!bBlockPawn) B->SetCollisionResponseToChannel(ECC_Pawn, ECR_Ignore);
	B->SetHiddenInGame(true);
	if (bNav) B->ComponentTags.Add(TEXT("Nav"));
	if (Parent) B->SetupAttachment(Parent);
	B->RegisterComponent();
	Owner->AddInstanceComponent(B);
	return B;
}

void Mk::ClearChildren(USceneComponent* N)
{
	if (!N) return;
	TArray<USceneComponent*> Kids = N->GetAttachChildren();
	for (USceneComponent* K : Kids)
	{
		if (!K) continue;
		ClearChildren(K);
		K->DestroyComponent();
	}
}

FString Mk::Money(float V) { return FString::Printf(TEXT("$%.2f"), V); }
