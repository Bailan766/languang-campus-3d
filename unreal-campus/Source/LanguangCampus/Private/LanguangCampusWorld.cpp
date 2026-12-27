#include "LanguangCampusWorld.h"

#include "R2CoordinateSubsystem.h"

ALanguangCampusWorld::ALanguangCampusWorld()
{
    PrimaryActorTick.bCanEverTick = false;
}

void ALanguangCampusWorld::BeginPlay()
{
    Super::BeginPlay();

    if (UWorld* World = GetWorld())
    {
        if (UR2CoordinateSubsystem* R2 = World->GetSubsystem<UR2CoordinateSubsystem>())
        {
            R2->SetCoordinateConfig(CoordinateConfig);
        }
    }
}

FVector ALanguangCampusWorld::R2PixelsToWorld(const FVector2D& Pixel, const double RawHeight) const
{
    if (const UWorld* World = GetWorld())
    {
        if (const UR2CoordinateSubsystem* R2 = World->GetSubsystem<UR2CoordinateSubsystem>())
        {
            return R2->PixelsToWorldCentimeters(Pixel, RawHeight);
        }
    }
    return FVector::ZeroVector;
}
