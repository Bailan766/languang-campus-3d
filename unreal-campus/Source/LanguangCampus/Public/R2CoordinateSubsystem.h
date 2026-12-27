#pragma once

#include "CoreMinimal.h"
#include "Subsystems/WorldSubsystem.h"
#include "R2CoordinateSubsystem.generated.h"

USTRUCT(BlueprintType)
struct LANGUANGCAMPUS_API FR2CoordinateConfig
{
    GENERATED_BODY()

    UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "R2")
    double OriginPxX = 781.5;

    UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "R2")
    double OriginPxZ = 655.0;

    UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "R2")
    double MetersPerPixel = 0.3208364643913673;

    UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "R2")
    double HeightScale = 1.0694548813045577;

    UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "R2")
    double CentimetersPerMeter = 100.0;
};

UCLASS()
class LANGUANGCAMPUS_API UR2CoordinateSubsystem final : public UWorldSubsystem
{
    GENERATED_BODY()

public:
    UFUNCTION(BlueprintPure, Category = "R2|Coordinates")
    FVector PixelsToWorldCentimeters(const FVector2D& Pixel, double RawHeight) const;

    /** Returns X=px, Y=pz, Z=raw height for an Unreal world position. */
    UFUNCTION(BlueprintPure, Category = "R2|Coordinates")
    FVector WorldCentimetersToR2(const FVector& WorldCentimeters) const;

    UFUNCTION(BlueprintCallable, Category = "R2|Coordinates")
    void SetCoordinateConfig(const FR2CoordinateConfig& InConfig);

    UFUNCTION(BlueprintPure, Category = "R2|Coordinates")
    FR2CoordinateConfig GetCoordinateConfig() const;

private:
    UPROPERTY()
    FR2CoordinateConfig Config;
};
