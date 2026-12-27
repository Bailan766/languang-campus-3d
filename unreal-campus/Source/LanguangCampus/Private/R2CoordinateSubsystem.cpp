#include "R2CoordinateSubsystem.h"

FVector UR2CoordinateSubsystem::PixelsToWorldCentimeters(const FVector2D& Pixel, const double RawHeight) const
{
    const double X = (Pixel.X - Config.OriginPxX) * Config.MetersPerPixel * Config.CentimetersPerMeter;
    const double Y = RawHeight * Config.HeightScale * Config.CentimetersPerMeter;
    const double Z = (Pixel.Y - Config.OriginPxZ) * Config.MetersPerPixel * Config.CentimetersPerMeter;
    return FVector(X, Y, Z);
}

FVector UR2CoordinateSubsystem::WorldCentimetersToR2(const FVector& WorldCentimeters) const
{
    const double PixelX = (WorldCentimeters.X / Config.CentimetersPerMeter / Config.MetersPerPixel) + Config.OriginPxX;
    const double PixelZ = (WorldCentimeters.Z / Config.CentimetersPerMeter / Config.MetersPerPixel) + Config.OriginPxZ;
    const double RawHeight = WorldCentimeters.Y / Config.CentimetersPerMeter / Config.HeightScale;
    return FVector(PixelX, PixelZ, RawHeight);
}

void UR2CoordinateSubsystem::SetCoordinateConfig(const FR2CoordinateConfig& InConfig)
{
    Config = InConfig;
}

FR2CoordinateConfig UR2CoordinateSubsystem::GetCoordinateConfig() const
{
    return Config;
}
