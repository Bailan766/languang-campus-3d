#pragma once

#include "CoreMinimal.h"
#include "Subsystems/WorldSubsystem.h"
#include "CampusWorldProgressionSubsystem.generated.h"

UENUM(BlueprintType)
enum class ECampusNpcScheduleActivity : uint8
{
    MorningAssembly = 0,
    InClassroom = 1,
    BreakCourtyardStroll = 2,
    PETrackRun = 3,
    EveningStudy = 4,
    NightPatrol = 5,
};

USTRUCT(BlueprintType)
struct LANGUANGCAMPUS_API FCampusProgressionSnapshot
{
    GENERATED_BODY()

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Progression")
    int32 CollectedBadges = 0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Progression")
    bool bInfiniteNitroUnlocked = false;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Progression")
    int32 ActiveMissionId = 0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Progression")
    int32 ActiveMissionProgress = 0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Progression")
    float ActiveMissionTimerSec = 0.0f;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Progression")
    int32 Cash = 1500;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Progression")
    int32 Respect = 10;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Progression")
    int32 AerialReplayFrame = 0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Progression")
    bool bSplitScreenEnabled = false;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Progression")
    float SplitRatio = 0.5f;
};

UCLASS()
class LANGUANGCAMPUS_API UCampusWorldProgressionSubsystem : public UWorldSubsystem
{
    GENERATED_BODY()

public:
    UFUNCTION(BlueprintCallable, Category = "GTA|Progression")
    bool TryCollectBadge(int32 BadgeIndex);

    UFUNCTION(BlueprintCallable, Category = "GTA|Progression")
    void StartMission(int32 MissionId);

    UFUNCTION(BlueprintCallable, Category = "GTA|Progression")
    bool AdvanceMissionProgress(int32 Delta = 1);

    UFUNCTION(BlueprintCallable, Category = "GTA|Progression")
    void SetAerialReplayPlaying(bool bPlaying, float Rate = 1.0f);

    UFUNCTION(BlueprintCallable, Category = "GTA|Progression")
    void SeekAerialShot(int32 ShotIndex);

    UFUNCTION(BlueprintCallable, Category = "GTA|Progression")
    void SetSplitScreenCompare(bool bEnabled, float SplitRatio = 0.5f);

    UFUNCTION(BlueprintCallable, Category = "GTA|Progression")
    void TickProgression(float DeltaTime);

    UFUNCTION(BlueprintPure, Category = "GTA|Progression")
    ECampusNpcScheduleActivity GetNpcScheduleForHour(float HourOfDay) const;

    UFUNCTION(BlueprintPure, Category = "GTA|Progression")
    FCampusProgressionSnapshot GetSnapshot() const;

private:
    struct Impl;
    Impl* State = nullptr;

    void EnsureImpl();
    virtual void Deinitialize() override;
};
