#pragma once

#include "CoreMinimal.h"
#include "Subsystems/WorldSubsystem.h"
#include "CampusCharacterSubsystem.generated.h"

UENUM(BlueprintType)
enum class ECampusLocomotionStance : uint8
{
    Idle = 0,
    Walk = 1,
    Sprint = 2,
    Vaulting = 3,
    Airborne = 4,
    Ragdoll = 5,
};

UENUM(BlueprintType)
enum class ECampusSkySwitchStage : uint8
{
    Inactive = 0,
    Ascend = 1,
    Pan = 2,
    Descend = 3,
};

USTRUCT(BlueprintType)
struct LANGUANGCAMPUS_API FCampusCharacterSnapshot
{
    GENERATED_BODY()

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Character")
    FVector PositionMeters = FVector::ZeroVector;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Character")
    float Stamina = 100.0f;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Character")
    float Health = 100.0f;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Character")
    ECampusLocomotionStance Stance = ECampusLocomotionStance::Idle;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Character")
    ECampusSkySwitchStage SkySwitchStage = ECampusSkySwitchStage::Inactive;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Character")
    FVector SkyCameraPositionMeters = FVector::ZeroVector;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Character")
    bool bInInteriorExemptionZone = false;
};

UCLASS()
class LANGUANGCAMPUS_API UCampusCharacterSubsystem : public UWorldSubsystem
{
    GENERATED_BODY()

public:
    UFUNCTION(BlueprintCallable, Category = "GTA|Character")
    void TickCharacter(float InputRight, float InputForward, bool bSprint, float ExteriorGroundM, float PixelX, float PixelZ, float DeltaTime);

    UFUNCTION(BlueprintCallable, Category = "GTA|Character")
    bool TryVault(float ObstacleHeightM);

    UFUNCTION(BlueprintCallable, Category = "GTA|Character")
    void TriggerSkySwitch(FVector TargetPosMeters, float PeakHeightM = 110.0f);

    UFUNCTION(BlueprintPure, Category = "GTA|Character")
    float ComputeHorizontalFovDeg(float FocalLengthMm) const;

    UFUNCTION(BlueprintPure, Category = "GTA|Character")
    bool IsInteriorCollisionExempt(float PixelX, float PixelZ) const;

    UFUNCTION(BlueprintPure, Category = "GTA|Character")
    FCampusCharacterSnapshot GetSnapshot() const;

private:
    struct Impl;
    Impl* State = nullptr;

    void EnsureImpl();
    virtual void Deinitialize() override;
};
