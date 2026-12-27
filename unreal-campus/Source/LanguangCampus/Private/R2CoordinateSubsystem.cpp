#include "R2CoordinateSubsystem.h"

#include "Math/RotationMatrix.h"

FVector UR2CoordinateSubsystem::PixelsToWorldCentimeters(const FVector2D& Pixel, const double RawHeight) const
{
    // R2/glTF is (X east, Y up, Z south).  Unreal is Z-up, therefore
    // (R2 X, R2 Z, R2 Y) becomes (Unreal X, Unreal Y, Unreal Z).
    const double EastCm = (Pixel.X - Config.OriginPxX) * Config.MetersPerPixel * Config.CentimetersPerMeter;
    const double SouthCm = (Pixel.Y - Config.OriginPxZ) * Config.MetersPerPixel * Config.CentimetersPerMeter;
    const double UpCm = RawHeight * Config.HeightScale * Config.CentimetersPerMeter;
    return FVector(EastCm, SouthCm, UpCm);
}

FVector UR2CoordinateSubsystem::WorldCentimetersToR2(const FVector& WorldCentimeters) const
{
    const double PixelX = (WorldCentimeters.X / Config.CentimetersPerMeter / Config.MetersPerPixel) + Config.OriginPxX;
    const double PixelZ = (WorldCentimeters.Y / Config.CentimetersPerMeter / Config.MetersPerPixel) + Config.OriginPxZ;
    const double RawHeight = WorldCentimeters.Z / Config.CentimetersPerMeter / Config.HeightScale;
    return FVector(PixelX, PixelZ, RawHeight);
}

FTransform UR2CoordinateSubsystem::AerialPoseToWorldTransform(const TArray<double>& Pose, const double UniformScale) const
{
    if (Pose.Num() < 7 || !FMath::IsFinite(UniformScale) || UniformScale <= 0.0)
    {
        return FTransform::Identity;
    }

    return AerialPoseToWorldTransform(
        FVector(Pose[0], Pose[1], Pose[2]),
        FVector(Pose[3], Pose[4], Pose[5]),
        UniformScale);
}

FTransform UR2CoordinateSubsystem::AerialPoseToWorldTransform(const FVector& Rodrigues, const FVector& Translation, const double UniformScale) const
{
    if (!FMath::IsFinite(UniformScale) || UniformScale <= 0.0)
    {
        return FTransform::Identity;
    }

    const double Angle = Rodrigues.Size();
    const FQuat Rotation = Angle < 1.0e-8
        ? FQuat::Identity
        : FQuat(Rodrigues / Angle, Angle);

    // Godot's aerial_sync.gd computes inverse(Transform3D(R, t)) and then
    // multiplies its basis by flip = diag(1, -1, -1).  Keep that operation
    // exact here before changing the world axes to Unreal. FQuat::RotateVector
    // avoids mixing Unreal's row-vector FMatrix convention with the column
    // notation used by the reference script.
    const FQuat SourceInverseRotation = Rotation.Inverse();
    const FVector SourceTranslation = Translation * UniformScale * Config.CentimetersPerMeter;
    const FVector SourceOrigin = SourceInverseRotation.RotateVector(-SourceTranslation);

    // World conversion is glTF (X, Y, Z) -> Unreal (X, Z, Y).  That swap is
    // a handedness change.  The right-most matrix converts Unreal's camera
    // local axes (forward, right, up) to Godot's (right, up, backward), so
    // the resulting FTransform remains a proper rotation quaternion.
    const auto GlTfToUnreal = [](const FVector& Value)
    {
        return FVector(Value.X, Value.Z, Value.Y);
    };
    const auto GodotBasisColumnToUnreal = [&SourceInverseRotation, &GlTfToUnreal](const FVector& LocalColumn)
    {
        const FVector FlippedColumn(LocalColumn.X, -LocalColumn.Y, -LocalColumn.Z);
        return GlTfToUnreal(SourceInverseRotation.RotateVector(FlippedColumn));
    };
    const FVector BasisColumnX = GodotBasisColumnToUnreal(FVector(0.0, 0.0, -1.0));
    const FVector BasisColumnZ = GodotBasisColumnToUnreal(FVector(0.0, 1.0, 0.0));

    // Let Unreal build its native matrix layout from the forward/up columns.
    // The columns are orthonormal, so MakeFromXZ preserves the full camera
    // basis while avoiding a row/column convention conversion at this point.
    const FQuat UnrealRotation = FRotationMatrix::MakeFromXZ(BasisColumnX, BasisColumnZ).ToQuat();

    return FTransform(UnrealRotation, GlTfToUnreal(SourceOrigin));
}

double UR2CoordinateSubsystem::AerialPoseToFovDegrees(const TArray<double>& Pose) const
{
    if (Pose.Num() < 7 || !FMath::IsFinite(Pose[6]) || Pose[6] <= 0.0)
    {
        return 0.0;
    }
    return FMath::RadiansToDegrees(2.0 * FMath::Atan(225.0 / Pose[6]));
}

FString UR2CoordinateSubsystem::GetAxisMappingDocumentation()
{
    return TEXT("R2/glTF meters (X east, Y up, Z south) -> Unreal centimeters (X east, Y south, Z up): UE=(R2.X, R2.Z, R2.Y)*100. Pixel=(px,pz), height=rawHeight*HeightScale.");
}

void UR2CoordinateSubsystem::SetCoordinateConfig(const FR2CoordinateConfig& InConfig)
{
    Config = InConfig;
}

FR2CoordinateConfig UR2CoordinateSubsystem::GetCoordinateConfig() const
{
    return Config;
}
