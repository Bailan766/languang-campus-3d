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

    /**
     * Returns X=px, Y=pz, Z=raw height for an Unreal world position.
     *
     * R2/glTF is Y-up and uses +X east, +Z south, +Y up.  Unreal is Z-up,
     * so the world centimeter vector is (R2 X, R2 Z, R2 Y), scaled by 100.
     */
    UFUNCTION(BlueprintPure, Category = "R2|Coordinates")
    FVector WorldCentimetersToR2(const FVector& WorldCentimeters) const;

    /**
     * Converts one [rx, ry, rz, tx, ty, tz, focal] aerial pose from
     * lab/R2/航拍相机.json into an Unreal camera transform. Rotation is an
     * OpenCV Rodrigues vector, translation is in the source meter units, and
     * UniformScale is the track scale (normally layout.uniformScale). The
     * returned location is Unreal centimeters.
     */
    UFUNCTION(BlueprintPure, Category = "R2|Coordinates")
    FTransform AerialPoseToWorldTransform(const TArray<double>& Pose, double UniformScale = 1.0694548813045577) const;

    /** C++ overload used by the truth-data loader after decoding a pose array. */
    FTransform AerialPoseToWorldTransform(const FVector& Rodrigues, const FVector& Translation, double UniformScale = 1.0694548813045577) const;

    /** Converts the focal length in a pose to the Godot/Unreal vertical FOV. */
    UFUNCTION(BlueprintPure, Category = "R2|Coordinates")
    double AerialPoseToFovDegrees(const TArray<double>& Pose) const;

    /** Returns the exact R2/glTF to Unreal axis mapping used by this subsystem. */
    UFUNCTION(BlueprintPure, Category = "R2|Coordinates")
    static FString GetAxisMappingDocumentation();

    UFUNCTION(BlueprintCallable, Category = "R2|Coordinates")
    void SetCoordinateConfig(const FR2CoordinateConfig& InConfig);

    UFUNCTION(BlueprintPure, Category = "R2|Coordinates")
    FR2CoordinateConfig GetCoordinateConfig() const;

private:
    UPROPERTY()
    FR2CoordinateConfig Config;
};
