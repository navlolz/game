#include "FSNav.h"
#include "Engine/World.h"
#include "Components/BoxComponent.h"
#include "EngineUtils.h"
#include "GameFramework/Actor.h"

void FFSNavGrid::Build(UWorld* World, const FVector2D& Min, const FVector2D& Max, float AgentRadius)
{
	Origin = Min;
	W = FMath::Max(1, FMath::CeilToInt((Max.X - Min.X) / Cell));
	H = FMath::Max(1, FMath::CeilToInt((Max.Y - Min.Y) / Cell));
	Blocked.Init(0, W * H);
	if (!World) return;
	for (TActorIterator<AActor> It(World); It; ++It)
	{
		TArray<UBoxComponent*> Boxes;
		It->GetComponents<UBoxComponent>(Boxes);
		for (UBoxComponent* B : Boxes)
		{
			if (!B || !B->IsRegistered() || !B->ComponentHasTag(TEXT("Nav"))) continue;
			const FTransform T = B->GetComponentTransform();
			const FVector Ext = B->GetScaledBoxExtent();
			const FVector C = T.GetLocation();
			if (C.Z - Ext.Z > 150.f) continue;   // above head height: walk under it
			// footprint corners -> grid bounding box, then test each cell centre in the box's local frame
			const FVector AX = T.GetUnitAxis(EAxis::X), AY = T.GetUnitAxis(EAxis::Y);
			const float RX = FMath::Abs(AX.X) * Ext.X + FMath::Abs(AY.X) * Ext.Y + AgentRadius;
			const float RY = FMath::Abs(AX.Y) * Ext.X + FMath::Abs(AY.Y) * Ext.Y + AgentRadius;
			const int32 X0 = FMath::Max(0, FMath::FloorToInt((C.X - RX - Origin.X) / Cell));
			const int32 X1 = FMath::Min(W - 1, FMath::FloorToInt((C.X + RX - Origin.X) / Cell));
			const int32 Y0 = FMath::Max(0, FMath::FloorToInt((C.Y - RY - Origin.Y) / Cell));
			const int32 Y1 = FMath::Min(H - 1, FMath::FloorToInt((C.Y + RY - Origin.Y) / Cell));
			for (int32 Y = Y0; Y <= Y1; ++Y)
				for (int32 X = X0; X <= X1; ++X)
				{
					const FVector P(Origin.X + (X + 0.5f) * Cell, Origin.Y + (Y + 0.5f) * Cell, C.Z);
					const FVector D = P - C;
					if (FMath::Abs(FVector::DotProduct(D, AX)) <= Ext.X + AgentRadius &&
						FMath::Abs(FVector::DotProduct(D, AY)) <= Ext.Y + AgentRadius)
						Blocked[Y * W + X] = 1;
				}
		}
	}
}

FIntPoint FFSNavGrid::ToCell(const FVector& P) const
{
	return FIntPoint(FMath::Clamp(FMath::FloorToInt((P.X - Origin.X) / Cell), 0, W - 1),
		FMath::Clamp(FMath::FloorToInt((P.Y - Origin.Y) / Cell), 0, H - 1));
}

FVector FFSNavGrid::ToWorld(const FIntPoint& C) const
{
	return FVector(Origin.X + (C.X + 0.5f) * Cell, Origin.Y + (C.Y + 0.5f) * Cell, 0.f);
}

FIntPoint FFSNavGrid::NearestFree(FIntPoint C) const
{
	if (Free(C.X, C.Y)) return C;
	for (int32 R = 1; R < 40; ++R)
		for (int32 DY = -R; DY <= R; ++DY)
			for (int32 DX = -R; DX <= R; ++DX)
				if ((FMath::Abs(DX) == R || FMath::Abs(DY) == R) && Free(C.X + DX, C.Y + DY))
					return FIntPoint(C.X + DX, C.Y + DY);
	return C;
}

bool FFSNavGrid::LineFree(const FIntPoint& A, const FIntPoint& B) const
{
	const int32 Steps = FMath::Max(FMath::Abs(B.X - A.X), FMath::Abs(B.Y - A.Y)) * 2 + 1;
	for (int32 I = 0; I <= Steps; ++I)
	{
		const float T = (float)I / Steps;
		const float X = FMath::Lerp((float)A.X, (float)B.X, T) + 0.5f;
		const float Y = FMath::Lerp((float)A.Y, (float)B.Y, T) + 0.5f;
		// check a little to each side of the line so smoothed paths never clip a corner
		for (float OY = -0.3f; OY <= 0.31f; OY += 0.6f)
			for (float OX = -0.3f; OX <= 0.31f; OX += 0.6f)
				if (!Free(FMath::FloorToInt(X + OX), FMath::FloorToInt(Y + OY))) return false;
	}
	return true;
}

TArray<FVector> FFSNavGrid::FindPath(const FVector& A, const FVector& B) const
{
	TArray<FVector> Out;
	if (W == 0) { Out.Add(B); return Out; }
	const FIntPoint S = NearestFree(ToCell(A));
	const FIntPoint G = NearestFree(ToCell(B));
	if (S == G) { Out.Add(B); return Out; }

	const int32 N = W * H;
	TArray<float> Cost; Cost.Init(TNumericLimits<float>::Max(), N);
	TArray<int32> Prev; Prev.Init(-1, N);
	TArray<uint8> Closed; Closed.Init(0, N);
	struct FNode { int32 Idx; float F; bool operator<(const FNode& O) const { return F < O.F; } };
	TArray<FNode> Open;
	const int32 SI = S.Y * W + S.X, GI = G.Y * W + G.X;
	auto Heur = [&](int32 I) { const int32 X = I % W, Y = I / W; return FMath::Sqrt((float)FMath::Square(X - G.X) + FMath::Square(Y - G.Y)); };
	Cost[SI] = 0;
	Open.HeapPush({SI, Heur(SI)});
	static const int32 DX[] = {1, -1, 0, 0, 1, 1, -1, -1};
	static const int32 DY[] = {0, 0, 1, -1, 1, -1, 1, -1};
	bool bFound = false;
	int32 Iter = 0;
	while (Open.Num() > 0 && Iter++ < 60000)
	{
		FNode Cur;
		Open.HeapPop(Cur);
		if (Closed[Cur.Idx]) continue;
		Closed[Cur.Idx] = 1;
		if (Cur.Idx == GI) { bFound = true; break; }
		const int32 CX = Cur.Idx % W, CY = Cur.Idx / W;
		for (int32 K = 0; K < 8; ++K)
		{
			const int32 NX = CX + DX[K], NY = CY + DY[K];
			if (!Free(NX, NY)) continue;
			if (K >= 4 && (!Free(CX + DX[K], CY) || !Free(CX, CY + DY[K]))) continue;   // no squeezing past corners
			const int32 NI = NY * W + NX;
			const float NC = Cost[Cur.Idx] + (K >= 4 ? 1.4142f : 1.f);
			if (NC < Cost[NI])
			{
				Cost[NI] = NC;
				Prev[NI] = Cur.Idx;
				Open.HeapPush({NI, NC + Heur(NI)});
			}
		}
	}
	if (!bFound) { Out.Add(B); return Out; }
	TArray<FIntPoint> Cells;
	for (int32 I = GI; I != -1; I = Prev[I]) Cells.Insert(FIntPoint(I % W, I / W), 0);
	// string-pull: skip every waypoint we can see past
	TArray<FIntPoint> Smooth;
	int32 From = 0;
	while (From < Cells.Num() - 1)
	{
		int32 To = Cells.Num() - 1;
		while (To > From + 1 && !LineFree(Cells[From], Cells[To])) --To;
		Smooth.Add(Cells[To]);
		From = To;
	}
	for (int32 I = 0; I < Smooth.Num() - 1; ++I) Out.Add(ToWorld(Smooth[I]));
	Out.Add(FVector(B.X, B.Y, 0.f));
	return Out;
}
