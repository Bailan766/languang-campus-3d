#pragma once

#include "CoreMinimal.h"
#include "Subsystems/WorldSubsystem.h"
#include "R2TruthDataSubsystem.generated.h"

/** One named layout group from lab/R2/layout.json. Bounds are glTF meters. */
USTRUCT(BlueprintType)
struct LANGUANGCAMPUS_API FR2LayoutGroup
{
    GENERATED_BODY()

    UPROPERTY(BlueprintReadOnly, Category = "R2|Layout")
    FString Id;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Layout")
    FString Name;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Layout")
    FString Note;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Layout")
    FVector MinBounds = FVector::ZeroVector;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Layout")
    FVector MaxBounds = FVector::ZeroVector;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Layout")
    int32 TriangleCount = 0;
};

/** A pixel rectangle and estimated height from lab/R2/layout.json. */
USTRUCT(BlueprintType)
struct LANGUANGCAMPUS_API FR2LayoutBlock
{
    GENERATED_BODY()

    UPROPERTY(BlueprintReadOnly, Category = "R2|Layout")
    FString Id;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Layout")
    FString Group;

    /** left, right, top, bottom in rectified pixels. */
    UPROPERTY(BlueprintReadOnly, Category = "R2|Layout")
    FVector4 RectPixels = FVector4(0.0, 0.0, 0.0, 0.0);

    UPROPERTY(BlueprintReadOnly, Category = "R2|Layout")
    double HeightMeters = 0.0;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Layout")
    FString Description;
};

/** Registration metadata retained without changing the lab truth file. */
USTRUCT(BlueprintType)
struct LANGUANGCAMPUS_API FR2RegistrationData
{
    GENERATED_BODY()

    UPROPERTY(BlueprintReadOnly, Category = "R2|Registration")
    FIntPoint RectifiedSize = FIntPoint::ZeroValue;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Registration")
    FVector2D PixelOrigin = FVector2D::ZeroVector;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Registration")
    double RotationDegrees = 0.0;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Registration")
    FVector2D SourceImageOrigin = FVector2D::ZeroVector;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Registration")
    double SourceRectificationFactor = 1.0;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Registration")
    double MetersPerRectifiedPixel = 0.0;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Registration")
    TArray<FVector2D> ControlPoints;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Registration")
    FVector2D ApproxMetersPerDegree = FVector2D::ZeroVector;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Registration")
    TArray<FVector2D> MapToImage;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Registration")
    TArray<double> CornerResidualMeters;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Registration")
    TArray<double> PitchEdgeMeters;
};

/** One row from walk-src/r2-trees-data.json. */
USTRUCT(BlueprintType)
struct LANGUANGCAMPUS_API FR2TreeRecord
{
    GENERATED_BODY()

    /** Source values are glTF meters: x, z, tree-height attribute, crown radius. */
    UPROPERTY(BlueprintReadOnly, Category = "R2|Trees")
    double X = 0.0;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Trees")
    double Z = 0.0;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Trees")
    double HeightMeters = 0.0;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Trees")
    double RadiusMeters = 0.0;

    /** Ground origin in Unreal centimeters. HeightMeters remains an attribute. */
    UPROPERTY(BlueprintReadOnly, Category = "R2|Trees")
    FVector WorldCentimeters = FVector::ZeroVector;
};

/** One decoded pose from lab/R2/航拍相机.json. */
USTRUCT(BlueprintType)
struct LANGUANGCAMPUS_API FR2AerialPose
{
    GENERATED_BODY()

    UPROPERTY(BlueprintReadOnly, Category = "R2|Aerial")
    FVector Rodrigues = FVector::ZeroVector;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Aerial")
    FVector Translation = FVector::ZeroVector;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Aerial")
    double FocalLength = 0.0;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Aerial")
    double FovDegrees = 0.0;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Aerial")
    FTransform WorldTransform;
};

/** One of the 21 aerial shots. */
USTRUCT(BlueprintType)
struct LANGUANGCAMPUS_API FR2AerialShot
{
    GENERATED_BODY()

    UPROPERTY(BlueprintReadOnly, Category = "R2|Aerial")
    int32 Shot = -1;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Aerial")
    FString Label;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Aerial")
    int32 Source = 0;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Aerial")
    int32 Start = 0;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Aerial")
    int32 End = 0;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Aerial")
    int32 ReferenceFrame = 0;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Aerial")
    bool bGateEstimate = false;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Aerial")
    double FlowMedian800 = 0.0;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Aerial")
    TArray<double> Timestamps;

    UPROPERTY(BlueprintReadOnly, Category = "R2|Aerial")
    TArray<FR2AerialPose> Poses;
};

UCLASS()
class LANGUANGCAMPUS_API UR2TruthDataSubsystem final : public UWorldSubsystem
{
    GENERATED_BODY()

public:
    /** DataRoot may be the repository root or the lab/R2 directory. */
    UFUNCTION(BlueprintCallable, Category = "R2|Truth")
    bool LoadTruthDataFromDirectory(const FString& DataRoot, FString& OutError);

    UFUNCTION(BlueprintCallable, Category = "R2|Truth")
    void ClearTruthData();

    UFUNCTION(BlueprintPure, Category = "R2|Truth")
    bool IsLoaded() const { return bLoaded; }

    UFUNCTION(BlueprintPure, Category = "R2|Truth")
    TArray<FR2LayoutGroup> GetLayoutGroups() const { return LayoutGroups; }

    UFUNCTION(BlueprintPure, Category = "R2|Truth")
    TArray<FR2LayoutBlock> GetLayoutBlocks() const { return LayoutBlocks; }

    UFUNCTION(BlueprintPure, Category = "R2|Truth")
    FR2RegistrationData GetRegistration() const { return Registration; }

    UFUNCTION(BlueprintPure, Category = "R2|Truth")
    double GetUniformScale() const { return UniformScale; }

    UFUNCTION(BlueprintPure, Category = "R2|Truth")
    FString GetLayoutNotes() const { return LayoutNotes; }

    UFUNCTION(BlueprintPure, Category = "R2|Truth")
    TArray<FR2AerialShot> GetAerialShots() const { return AerialShots; }

    UFUNCTION(BlueprintPure, Category = "R2|Truth")
    TArray<FR2TreeRecord> GetTrees() const { return Trees; }

    UFUNCTION(BlueprintPure, Category = "R2|Truth")
    int32 GetTotalPoseCount() const;

    UFUNCTION(BlueprintPure, Category = "R2|Truth")
    bool FindAerialShot(int32 Shot, FR2AerialShot& OutShot) const;

    UFUNCTION(BlueprintPure, Category = "R2|Truth")
    bool GetAerialPose(int32 Shot, int32 Frame, FR2AerialPose& OutPose) const;

    UFUNCTION(BlueprintPure, Category = "R2|Truth")
    bool GetTree(int32 Index, FR2TreeRecord& OutTree) const;

    UFUNCTION(BlueprintPure, Category = "R2|Truth")
    bool FindLayoutGroup(const FString& Id, FR2LayoutGroup& OutGroup) const;

    UFUNCTION(BlueprintPure, Category = "R2|Truth")
    bool FindLayoutBlock(const FString& Id, FR2LayoutBlock& OutBlock) const;

    const TArray<FR2LayoutGroup>& GetLayoutGroupsRef() const { return LayoutGroups; }
    const TArray<FR2LayoutBlock>& GetLayoutBlocksRef() const { return LayoutBlocks; }
    const TArray<FR2AerialShot>& GetAerialShotsRef() const { return AerialShots; }
    const TArray<FR2TreeRecord>& GetTreesRef() const { return Trees; }

private:
    bool LoadTruthDataFromFiles(const FString& LayoutPath, const FString& RegistrationPath,
                                const FString& AerialPath, const FString& TreesPath,
                                FString& OutError);

    UPROPERTY()
    bool bLoaded = false;

    UPROPERTY()
    TArray<FR2LayoutGroup> LayoutGroups;

    UPROPERTY()
    TArray<FR2LayoutBlock> LayoutBlocks;

    UPROPERTY()
    FR2RegistrationData Registration;

    UPROPERTY()
    double UniformScale = 1.0;

    UPROPERTY()
    FString LayoutNotes;

    UPROPERTY()
    TArray<FR2AerialShot> AerialShots;

    UPROPERTY()
    TArray<FR2TreeRecord> Trees;
};
