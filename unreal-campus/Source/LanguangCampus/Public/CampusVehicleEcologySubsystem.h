#pragma once

#include "CoreMinimal.h"
#include "Subsystems/WorldSubsystem.h"
#include "CampusVehicleEcologySubsystem.generated.h"

UENUM(BlueprintType)
enum class ECampusVehicleKind : uint8
{
    SuperGT = 0,
    MuscleCar = 1,
    PoliceCruiser = 2,
    SchoolBus = 3,
    EScooter = 4,
    RoadRacer = 5,
    Infernus = 6,
    Cheetah = 7,
};

USTRUCT(BlueprintType)
struct LANGUANGCAMPUS_API FCampusVehicleSnapshot
{
    GENERATED_BODY()

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Vehicle")
    ECampusVehicleKind VehicleKind = ECampusVehicleKind::SuperGT;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Vehicle")
    FVector PositionMeters = FVector::ZeroVector;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Vehicle")
    float SpeedMs = 0.0f;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Vehicle")
    float HeadingDeg = 0.0f;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Vehicle")
    float BodyRollDeg = 0.0f;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Vehicle")
    float NitroCharge = 1.0f;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Vehicle")
    bool bOccupied = false;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Vehicle")
    bool bHandbraking = false;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Vehicle")
    bool bBurnoutActive = false;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Vehicle")
    int32 DispatchedCruisers = 0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Vehicle")
    int32 DispatchedRoadblocks = 0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Vehicle")
    int32 ActiveRadioStation = 1;
};

UCLASS()
class LANGUANGCAMPUS_API UCampusVehicleEcologySubsystem : public UWorldSubsystem
{
    GENERATED_BODY()

public:
    UFUNCTION(BlueprintCallable, Category = "GTA|Vehicle")
    void SelectVehicle(ECampusVehicleKind Kind);

    UFUNCTION(BlueprintCallable, Category = "GTA|Vehicle")
    void EnterVehicle();

    UFUNCTION(BlueprintCallable, Category = "GTA|Vehicle")
    FVector ExitVehicle();

    UFUNCTION(BlueprintCallable, Category = "GTA|Vehicle")
    void TickVehicle(float Throttle, float Brake, float Steer, bool bHandbrake, bool bNitro, float AirPitch, float AirRoll, float DeltaTime);

    UFUNCTION(BlueprintCallable, Category = "GTA|Vehicle")
    void UpdatePoliceDispatch(int32 WantedStars, bool bHasLineOfSight);

    UFUNCTION(BlueprintCallable, Category = "GTA|Vehicle")
    FString ExportCheckpointJson() const;

    UFUNCTION(BlueprintCallable, Category = "GTA|Vehicle")
    bool RestoreCheckpointJson(const FString& JsonText);

    UFUNCTION(BlueprintPure, Category = "GTA|Vehicle")
    FCampusVehicleSnapshot GetSnapshot() const;

private:
    struct Impl;
    Impl* State = nullptr;

    void EnsureImpl();
    virtual void Deinitialize() override;
};
