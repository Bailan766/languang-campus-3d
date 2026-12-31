#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "CampusWorldProgressionSubsystem.h"
#include "CampusNpcAndBadgeActors.generated.h"

class UStaticMeshComponent;

UCLASS()
class LANGUANGCAMPUS_API ACampusCollectibleBadgeActor : public AActor
{
    GENERATED_BODY()

public:
    ACampusCollectibleBadgeActor();

    UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Campus|Progression")
    int32 BadgeIndex = 0;

    UPROPERTY(BlueprintReadOnly, Category = "Campus|Progression")
    bool bCollected = false;

    UFUNCTION(BlueprintCallable, Category = "Campus|Progression")
    bool TryCollect();

protected:
    virtual void Tick(float DeltaTime) override;

private:
    UPROPERTY(VisibleAnywhere)
    UStaticMeshComponent* BadgeMesh = nullptr;
};

UCLASS()
class LANGUANGCAMPUS_API ACampusNpcActor : public AActor
{
    GENERATED_BODY()

public:
    ACampusNpcActor();

    UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Campus|Ecology")
    bool bIsPoliceOfficer = false;

    UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Campus|Ecology")
    float PatrolRadiusCm = 1400.0f;

    UPROPERTY(BlueprintReadWrite, Category = "Campus|Ecology")
    bool bPanicked = false;

    UPROPERTY(BlueprintReadOnly, Category = "Campus|Ecology")
    ECampusNpcScheduleActivity CurrentActivity = ECampusNpcScheduleActivity::InClassroom;

    UFUNCTION(BlueprintCallable, Category = "Campus|Ecology")
    void SyncScheduleHour(float HourOfDay);

protected:
    virtual void BeginPlay() override;
    virtual void Tick(float DeltaTime) override;

private:
    UPROPERTY(VisibleAnywhere)
    UStaticMeshComponent* BodyMesh = nullptr;

    FVector AnchorLocation = FVector::ZeroVector;
    float WalkPhase = 0.0f;
};
