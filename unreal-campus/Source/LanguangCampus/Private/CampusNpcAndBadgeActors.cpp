#include "CampusNpcAndBadgeActors.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/World.h"

ACampusCollectibleBadgeActor::ACampusCollectibleBadgeActor()
{
    PrimaryActorTick.bCanEverTick = true;
    BadgeMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("BadgeMesh"));
    RootComponent = BadgeMesh;
}

bool ACampusCollectibleBadgeActor::TryCollect()
{
    if (bCollected)
    {
        return false;
    }
    if (UWorld* World = GetWorld())
    {
        if (UCampusWorldProgressionSubsystem* Sub = World->GetSubsystem<UCampusWorldProgressionSubsystem>())
        {
            if (Sub->TryCollectBadge(BadgeIndex))
            {
                bCollected = true;
                SetActorHiddenInGame(true);
                SetActorEnableCollision(false);
                return true;
            }
        }
    }
    return false;
}

void ACampusCollectibleBadgeActor::Tick(float DeltaTime)
{
    Super::Tick(DeltaTime);
    if (!bCollected)
    {
        AddActorLocalRotation(FRotator(0.0f, 110.0f * DeltaTime, 0.0f));
    }
}

ACampusNpcActor::ACampusNpcActor()
{
    PrimaryActorTick.bCanEverTick = true;
    BodyMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("BodyMesh"));
    RootComponent = BodyMesh;
}

void ACampusNpcActor::BeginPlay()
{
    Super::BeginPlay();
    AnchorLocation = GetActorLocation();
}

void ACampusNpcActor::SyncScheduleHour(float HourOfDay)
{
    if (UWorld* World = GetWorld())
    {
        if (UCampusWorldProgressionSubsystem* Sub = World->GetSubsystem<UCampusWorldProgressionSubsystem>())
        {
            CurrentActivity = Sub->GetNpcScheduleForHour(HourOfDay);
        }
    }
}

void ACampusNpcActor::Tick(float DeltaTime)
{
    Super::Tick(DeltaTime);
    const float SpeedScale = bPanicked ? 2.4f : (bIsPoliceOfficer ? 1.15f : 0.75f);
    WalkPhase += DeltaTime * SpeedScale;
    const float OffsetX = FMath::Cos(WalkPhase) * PatrolRadiusCm;
    const float OffsetY = FMath::Sin(WalkPhase * 0.7f) * PatrolRadiusCm * 0.5f;
    SetActorLocation(AnchorLocation + FVector(OffsetX, OffsetY, 0.0f));
}
