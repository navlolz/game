#include "FSPlayer.h"
#include "FSGame.h"
#include "FSBox.h"
#include "FSStore.h"
#include "FSInteractable.h"
#include "Camera/CameraComponent.h"
#include "Components/CapsuleComponent.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/PlayerController.h"
#include "Engine/World.h"

namespace { constexpr float STAND_EYE = 162.f; constexpr float CROUCH_EYE = 98.f; constexpr float HALF_H = 87.5f; }

AFSPlayer::AFSPlayer()
{
	PrimaryActorTick.bCanEverTick = true;
	GetCapsuleComponent()->InitCapsuleSize(30.f, HALF_H);
	Cam = CreateDefaultSubobject<UCameraComponent>(TEXT("Cam"));
	Cam->SetupAttachment(GetCapsuleComponent());
	Cam->SetRelativeLocation(FVector(0, 0, STAND_EYE - HALF_H));
	Cam->bUsePawnControlRotation = true;
	Cam->SetFieldOfView(80.f);
	Hand = CreateDefaultSubobject<USceneComponent>(TEXT("Hand"));
	Hand->SetupAttachment(Cam);
	Hand->SetRelativeLocation(FVector(75.f, 0.f, -42.f));
	bUseControllerRotationYaw = true;
	UCharacterMovementComponent* M = GetCharacterMovement();
	M->MaxWalkSpeed = 330.f;
	M->JumpZVelocity = 450.f;
	M->GravityScale = 1.8f;
	M->AirControl = 0.3f;
	M->MaxStepHeight = 25.f;
	M->BrakingDecelerationWalking = 3000.f;
}

bool AFSPlayer::Pressed(FName Action) const
{
	const APlayerController* PC = Cast<APlayerController>(GetController());
	const UFSGame* G = UFSGame::Get(this);
	return PC && G && PC->WasInputKeyJustPressed(G->KeyFor(Action));
}

bool AFSPlayer::Down(FName Action) const
{
	const APlayerController* PC = Cast<APlayerController>(GetController());
	const UFSGame* G = UFSGame::Get(this);
	return PC && G && PC->IsInputKeyDown(G->KeyFor(Action));
}

void AFSPlayer::Tick(float Dt)
{
	Super::Tick(Dt);
	APlayerController* PC = Cast<APlayerController>(GetController());
	UFSGame* G = UFSGame::Get(this);
	if (!PC || !G) return;
	FVector2D In = FVector2D::ZeroVector;
	if (bEnabled)
	{
		// look
		float DX = 0, DY = 0;
		PC->GetInputMouseDelta(DX, DY);
		FRotator R = PC->GetControlRotation();
		const float Sens = 0.07f * G->MouseSens;
		R.Yaw += DX * Sens;
		R.Pitch = FMath::Clamp(FRotator::NormalizeAxis(R.Pitch) + DY * Sens, -83.f, 83.f);
		PC->SetControlRotation(R);
		// move
		if (Down(TEXT("move_forward")) || PC->IsInputKeyDown(EKeys::Up)) In.X += 1;
		if (Down(TEXT("move_back")) || PC->IsInputKeyDown(EKeys::Down)) In.X -= 1;
		if (Down(TEXT("move_right")) || PC->IsInputKeyDown(EKeys::Right)) In.Y += 1;
		if (Down(TEXT("move_left")) || PC->IsInputKeyDown(EKeys::Left)) In.Y -= 1;
		if (Pressed(TEXT("crouch"))) bCrouchToggle = !bCrouchToggle;
		if (Pressed(TEXT("jump")))
		{
			if (bCrouchToggle) bCrouchToggle = false;   // Space stands back up
			else Jump();
		}
		if (Pressed(TEXT("interact")) || PC->WasInputKeyJustPressed(EKeys::LeftMouseButton)) Use(TEXT("interact"));
		else if (Pressed(TEXT("secondary")) || PC->WasInputKeyJustPressed(EKeys::RightMouseButton)) Use(TEXT("secondary"));
		else if (Pressed(TEXT("pack"))) Use(TEXT("pack"));
		else if (Pressed(TEXT("drop"))) Drop();
	}
	const bool bCrouching = bCrouchToggle || (bEnabled && Down(TEXT("crouch_hold")));
	float Spd = Down(TEXT("sprint")) ? 520.f : 330.f;
	if (bCrouching) Spd = 160.f;
	GetCharacterMovement()->MaxWalkSpeed = Spd;
	const FRotator YawRot(0.f, PC->GetControlRotation().Yaw, 0.f);
	if (!In.IsNearlyZero())
	{
		const FVector Dir = FRotationMatrix(YawRot).GetUnitAxis(EAxis::X) * In.X + FRotationMatrix(YawRot).GetUnitAxis(EAxis::Y) * In.Y;
		AddMovementInput(Dir.GetSafeNormal(), 1.f);
		if (GetCharacterMovement()->IsMovingOnGround()) StepT += Dt * Spd / 100.f * 2.2f;
	}
	EyeH = FMath::FInterpConstantTo(EyeH, bCrouching ? CROUCH_EYE : STAND_EYE, Dt, 400.f);
	const float Bob = In.IsNearlyZero() ? 0.f : FMath::Sin(StepT) * (bCrouching ? 1.2f : 2.5f);
	Cam->SetRelativeLocation(FVector(0, 0, EyeH - HALF_H + Bob));
	// safety net: back into the store if we ever fall out of the world
	if (GetActorLocation().Z < -200.f || GetActorLocation().Z > 800.f)
	{
		SetActorLocation(FVector(0, 250, HALF_H + 10));
		GetCharacterMovement()->Velocity = FVector::ZeroVector;
	}
	UpdateLook();
}

void AFSPlayer::UpdateLook()
{
	LookTarget = nullptr;
	if (!bEnabled) return;
	const FVector From = Cam->GetComponentLocation();
	const FVector To = From + Cam->GetForwardVector() * 260.f;
	FCollisionQueryParams Q(TEXT("FSLook"), false, this);
	if (Held) Q.AddIgnoredActor(Held);
	FHitResult Hit;
	if (GetWorld()->LineTraceSingleByChannel(Hit, From, To, ECC_Visibility, Q))
	{
		LookTarget = Cast<AFSInteractable>(Hit.GetActor());
		LookHit = Hit.ImpactPoint;
	}
}

void AFSPlayer::Use(FName Action)
{
	if (LookTarget && IsValid(LookTarget)) LookTarget->Interact(this, Action, LookHit);
}

FString AFSPlayer::PromptText() const
{
	if (LookTarget && IsValid(LookTarget))
	{
		const FString P = LookTarget->GetPrompt(const_cast<AFSPlayer*>(this), LookHit);
		if (!P.IsEmpty()) return P;
	}
	if (Held) return FString::Printf(TEXT("Carrying: %s   [Q] Drop"), *Held->Title());
	return FString();
}

void AFSPlayer::PickUp(AFSBox* Box)
{
	if (Held || !Box) return;
	Held = Box;
	Box->bDelivery = false;   // you've handled it: staff leave it alone now
	Box->ClaimedBy = nullptr;
	Box->SetHeld(true);
	Box->AttachToComponent(Hand, FAttachmentTransformRules::SnapToTargetNotIncludingScale);
	if (Box->Type == TEXT("fixture")) Box->SetActorRelativeLocation(FVector(30.f, 0.f, -10.f));
	if (Store) Store->OnHeldChanged();
}

void AFSPlayer::Drop()
{
	if (!Held) return;
	AFSBox* Box = Held;
	Held = nullptr;
	Box->DetachFromActor(FDetachmentTransformRules::KeepWorldTransform);
	Box->SetHeld(false);
	Box->Body->SetPhysicsLinearVelocity(Cam->GetForwardVector() * 200.f + GetVelocity() * 0.5f);
	if (Store) Store->OnHeldChanged();
}

void AFSPlayer::ReleaseHeld()
{
	if (Held)
	{
		Held->Destroy();
		Held = nullptr;
	}
	if (Store) Store->OnHeldChanged();
}
