#pragma once
// Procedural building helpers (port of scripts/util/mk.gd). The whole world is made of engine basic
// shapes with coloured material instances, like the Godot version, so the project has no art assets.
//
// Coordinates: the game logic keeps the Godot version's numbers (metres, Y up). Mk::G converts a Godot
// position (x, y, z) to Unreal (centimetres, Z up): X = x, Y = z, Z = y.

#include "CoreMinimal.h"

class AActor;
class USceneComponent;
class UStaticMeshComponent;
class UTextRenderComponent;
class UBoxComponent;
class UMaterialInterface;
class UMaterialInstanceDynamic;

namespace Mk
{
	inline FVector G(double X, double Y, double Z) { return FVector(X * 100.0, Z * 100.0, Y * 100.0); }
	inline FVector G(const FVector& P) { return G(P.X, P.Y, P.Z); }
	/** Unreal position (cm) back to Godot metres. */
	inline FVector ToG(const FVector& U) { return FVector(U.X / 100.0, U.Z / 100.0, U.Y / 100.0); }
	/** Godot rotation around Y (radians) as an Unreal yaw. */
	inline FRotator Yaw(float GodotRotY) { return FRotator(0.f, -FMath::RadiansToDegrees(GodotRotY), 0.f); }
	/** sRGB colour (as written in the Godot scripts) to linear. */
	FLinearColor S(float R, float G, float B, float A = 1.f);

	UMaterialInterface* Mat(const FLinearColor& C, float Rough = 0.6f, float Metal = 0.f, float Emit = 0.f);
	UMaterialInstanceDynamic* MatUnique(UObject* Outer, const FLinearColor& C, float Rough = 0.6f, float Metal = 0.f, float Emit = 0.f);
	/** See-through material: C.A is the opacity. */
	UMaterialInterface* Clear(const FLinearColor& C, float Emit = 0.f);
	UMaterialInstanceDynamic* ClearUnique(UObject* Outer, const FLinearColor& C);
	bool HasGlass();

	USceneComponent* Node(AActor* Owner, USceneComponent* Parent, const FVector& GPos = FVector::ZeroVector, float GRotY = 0.f);
	UStaticMeshComponent* Box(AActor* Owner, USceneComponent* Parent, const FVector& GSize, UMaterialInterface* M, const FVector& GPos);
	UStaticMeshComponent* Box(AActor* Owner, USceneComponent* Parent, const FVector& GSize, const FLinearColor& C, const FVector& GPos);
	UStaticMeshComponent* Sphere(AActor* Owner, USceneComponent* Parent, float R, UMaterialInterface* M, const FVector& GPos,
		const FVector& GScale = FVector::OneVector);
	UStaticMeshComponent* Cyl(AActor* Owner, USceneComponent* Parent, float R, float H, UMaterialInterface* M, const FVector& GPos);
	UStaticMeshComponent* Cone(AActor* Owner, USceneComponent* Parent, float R, float H, UMaterialInterface* M, const FVector& GPos);
	UTextRenderComponent* Label(AActor* Owner, USceneComponent* Parent, const FString& Text, float SizeM, const FVector& GPos,
		const FLinearColor& C = FLinearColor::White, float YawDeg = 90.f);
	/** Invisible collision box. bNav: customers and staff walk around it. */
	UBoxComponent* Collider(AActor* Owner, USceneComponent* Parent, const FVector& GSize, const FVector& GPos, bool bNav = true,
		bool bBlockPawn = true);
	/** Destroys every component attached below Node (not Node itself). */
	void ClearChildren(USceneComponent* Node);
	/** Sets a mesh's local scale from a Godot-axes size in metres (for the basic cube). */
	FVector BoxScale(const FVector& GSize);

	FString Money(float V);
}
