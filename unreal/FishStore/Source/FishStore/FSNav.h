#pragma once
// Walking paths for customers and staff: a 25 cm grid over the shop, street and back room, with every
// collider tagged "Nav" (walls, fixtures, counter, rack) marked as blocked, and A* to find the way.
// Replaces Godot's NavigationRegion3D without needing a nav mesh volume in a level.

#include "CoreMinimal.h"

class UWorld;

class FFSNavGrid
{
public:
	/** Rebuilds the grid over the Unreal-space XY rectangle [Min, Max] (cm). */
	void Build(UWorld* World, const FVector2D& Min, const FVector2D& Max, float AgentRadius = 28.f);
	/** Path from A to B (Unreal cm, Z ignored). The first point is the first waypoint after A. */
	TArray<FVector> FindPath(const FVector& A, const FVector& B) const;
	bool IsBuilt() const { return W > 0; }

private:
	float Cell = 25.f;
	FVector2D Origin;
	int32 W = 0, H = 0;
	TArray<uint8> Blocked;

	bool InBounds(int32 X, int32 Y) const { return X >= 0 && Y >= 0 && X < W && Y < H; }
	bool Free(int32 X, int32 Y) const { return InBounds(X, Y) && !Blocked[Y * W + X]; }
	FIntPoint ToCell(const FVector& P) const;
	FVector ToWorld(const FIntPoint& C) const;
	FIntPoint NearestFree(FIntPoint C) const;
	bool LineFree(const FIntPoint& A, const FIntPoint& B) const;
};
