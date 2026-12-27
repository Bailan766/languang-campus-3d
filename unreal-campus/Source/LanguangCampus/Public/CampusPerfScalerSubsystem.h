#pragma once

#include "CoreMinimal.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "CampusPerfScalerSubsystem.generated.h"

UENUM(BlueprintType)
enum class ECampusPerfPlatform : uint8
{
    PcDesktop = 0,
    AndroidMobile = 1,
};

USTRUCT(BlueprintType)
struct LANGUANGCAMPUS_API FCampusPerfSnapshot
{
    GENERATED_BODY()

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Performance")
    float AvgFps = 60.0f;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Performance")
    float OnePercentLowFps = 60.0f;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Performance")
    float AvgFrameTimeMs = 16.666f;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Performance")
    float ScreenPercentage = 100.0f;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Performance")
    float TreeCullDistanceM = 450.0f;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Performance")
    bool bPsoWarmupActive = false;
};

UCLASS()
class LANGUANGCAMPUS_API UCampusPerfScalerSubsystem : public UGameInstanceSubsystem
{
    GENERATED_BODY()

public:
    UFUNCTION(BlueprintCallable, Category = "GTA|Performance")
    void SetPlatformProfile(ECampusPerfPlatform Platform);

    UFUNCTION(BlueprintCallable, Category = "GTA|Performance")
    void RecordFrameTimeMs(float FrameTimeMs, bool bPsoCompiling = false);

    UFUNCTION(BlueprintPure, Category = "GTA|Performance")
    FCampusPerfSnapshot GetSnapshot() const;

private:
    struct Impl;
    Impl* State = nullptr;

    void EnsureImpl();
    virtual void Deinitialize() override;
};
