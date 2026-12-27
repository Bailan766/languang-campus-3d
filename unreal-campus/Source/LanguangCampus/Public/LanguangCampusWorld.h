#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "R2CoordinateSubsystem.h"
#include "LanguangCampusWorld.generated.h"

UCLASS(Blueprintable)
class LANGUANGCAMPUS_API ALanguangCampusWorld final : public AActor
{
    GENERATED_BODY()

public:
    ALanguangCampusWorld();

    virtual void BeginPlay() override;

    UFUNCTION(BlueprintCallable, Category = "Campus|Coordinates")
    FVector R2PixelsToWorld(const FVector2D& Pixel, double RawHeight) const;

    UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Campus|Coordinates")
    FR2CoordinateConfig CoordinateConfig;
};
