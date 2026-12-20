#pragma once
// Delivery truck: drives up the back alley, stops at the loading door, unloads, drives off.

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "FSTruck.generated.h"

UCLASS()
class FISHSTORE_API AFSTruck : public AActor
{
	GENERATED_BODY()
public:
	AFSTruck();
	void Setup(float Z, float DockX);
	virtual void Tick(float Dt) override;
	TFunction<void()> OnUnloaded;
private:
	float DockX = 0, X = -60.f, Z = 0, WaitT = 0;
	int32 Stage = 0;   // 0 arriving, 1 unloading, 2 leaving
	TArray<USceneComponent*> Wheels;
};
