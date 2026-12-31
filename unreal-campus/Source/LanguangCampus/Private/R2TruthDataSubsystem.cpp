#include "R2TruthDataSubsystem.h"

#include "R2CoordinateSubsystem.h"
#include "Dom/JsonObject.h"
#include "Misc/FileHelper.h"
#include "Misc/Paths.h"
#include "Serialization/JsonReader.h"
#include "Serialization/JsonSerializer.h"
#include "JsonObjectConverter.h"
#include "UObject/UObjectGlobals.h"

namespace
{
using FJsonValuePtr = TSharedPtr<FJsonValue>;

bool ReadJsonText(const FString& Path, FString& OutText, FString& OutError)
{
    if (!FFileHelper::LoadFileToString(OutText, *Path))
    {
        OutError = FString::Printf(TEXT("Unable to read R2 truth file: %s"), *Path);
        return false;
    }
    return true;
}

bool ParseJsonValue(const FString& Text, TSharedPtr<FJsonValue>& OutValue, FString& OutError)
{
    const TSharedRef<TJsonReader<>> Reader = TJsonReaderFactory<>::Create(Text);
    if (!FJsonSerializer::Deserialize(Reader, OutValue) || !OutValue.IsValid())
    {
        OutError = TEXT("Invalid JSON in R2 truth data");
        return false;
    }
    return true;
}

bool ParseJsonObject(const FString& Text, TSharedPtr<FJsonObject>& OutObject, FString& OutError)
{
    const TSharedRef<TJsonReader<>> Reader = TJsonReaderFactory<>::Create(Text);
    if (!FJsonSerializer::Deserialize(Reader, OutObject) || !OutObject.IsValid())
    {
        OutError = TEXT("Invalid JSON object in R2 truth data");
        return false;
    }
    return true;
}

bool ReadNumbers(const TArray<FJsonValuePtr>& Values, TArray<double>& Out)
{
    Out.Reset();
    Out.Reserve(Values.Num());
    for (const FJsonValuePtr& Value : Values)
    {
        if (!Value.IsValid() || Value->Type != EJson::Number)
        {
            return false;
        }
        Out.Add(Value->AsNumber());
    }
    return true;
}

bool ReadPair(const TArray<FJsonValuePtr>& Values, FVector2D& Out)
{
    TArray<double> Numbers;
    return ReadNumbers(Values, Numbers) && Numbers.Num() >= 2 &&
        (Out = FVector2D(Numbers[0], Numbers[1]), true);
}

bool ReadVector3(const TArray<FJsonValuePtr>& Values, FVector& Out)
{
    TArray<double> Numbers;
    if (!ReadNumbers(Values, Numbers) || Numbers.Num() < 3)
    {
        return false;
    }
    Out = FVector(Numbers[0], Numbers[1], Numbers[2]);
    return true;
}

bool ReadPairArray(const TArray<FJsonValuePtr>& Values, TArray<FVector2D>& Out)
{
    Out.Reset();
    Out.Reserve(Values.Num());
    for (const FJsonValuePtr& Value : Values)
    {
        if (!Value.IsValid() || Value->Type != EJson::Array)
        {
            return false;
        }
        FVector2D Pair;
        if (!ReadPair(Value->AsArray(), Pair))
        {
            return false;
        }
        Out.Add(Pair);
    }
    return true;
}

FString ResolveDataRoot(const FString& DataRoot)
{
    return FPaths::ConvertRelativePathToFull(DataRoot);
}
}

void UR2TruthDataSubsystem::ClearTruthData()
{
    bLoaded = false;
    LayoutGroups.Reset();
    LayoutBlocks.Reset();
    Registration = FR2RegistrationData();
    UniformScale = 1.0;
    LayoutNotes.Reset();
    AerialShots.Reset();
    Trees.Reset();
}

bool UR2TruthDataSubsystem::LoadTruthDataFromDirectory(const FString& DataRoot, FString& OutError)
{
    OutError.Reset();
    const FString Root = ResolveDataRoot(DataRoot);
    const FString LayoutInRoot = FPaths::Combine(Root, TEXT("layout.json"));
    const FString R2Directory = FPaths::FileExists(LayoutInRoot)
        ? Root
        : FPaths::Combine(Root, TEXT("lab/R2"));
    const FString RepositoryRoot = FPaths::ConvertRelativePathToFull(FPaths::Combine(R2Directory, TEXT("../..")));
    const FString TreesPath = FPaths::Combine(RepositoryRoot, TEXT("walk-src/r2-trees-data.json"));

    return LoadTruthDataFromFiles(
        FPaths::Combine(R2Directory, TEXT("layout.json")),
        FPaths::Combine(R2Directory, TEXT("registration.json")),
        FPaths::Combine(R2Directory, TEXT("航拍相机.json")),
        TreesPath,
        OutError);
}

bool UR2TruthDataSubsystem::LoadTruthDataFromFiles(const FString& LayoutPath, const FString& RegistrationPath,
                                                   const FString& AerialPath, const FString& TreesPath,
                                                   FString& OutError)
{
    ClearTruthData();
    OutError.Reset();

    FString LayoutText;
    FString RegistrationText;
    FString AerialText;
    FString TreesText;
    if (!ReadJsonText(LayoutPath, LayoutText, OutError) ||
        !ReadJsonText(RegistrationPath, RegistrationText, OutError) ||
        !ReadJsonText(AerialPath, AerialText, OutError) ||
        !ReadJsonText(TreesPath, TreesText, OutError))
    {
        return false;
    }

    TSharedPtr<FJsonObject> LayoutObject;
    TSharedPtr<FJsonObject> RegistrationObject;
    TSharedPtr<FJsonValue> AerialRoot;
    TSharedPtr<FJsonValue> TreesRoot;
    if (!ParseJsonObject(LayoutText, LayoutObject, OutError) ||
        !ParseJsonObject(RegistrationText, RegistrationObject, OutError) ||
        !ParseJsonValue(AerialText, AerialRoot, OutError) ||
        !ParseJsonValue(TreesText, TreesRoot, OutError))
    {
        return false;
    }

    // JsonUtilities is part of the module contract so these decoded USTRUCTs
    // can also be serialized by UE tools. The source files use a few snake_case
    // keys and nested arrays, so their decoding below intentionally uses the
    // lower-level Json DOM API to preserve every value without lossy renaming.

    const TSharedPtr<FJsonObject> GroupsObject = LayoutObject->GetObjectField(TEXT("groups"));
    if (GroupsObject.IsValid())
    {
        for (const TPair<FString, TSharedPtr<FJsonValue>>& Pair : GroupsObject->Values)
        {
            const TSharedPtr<FJsonObject> GroupObject = Pair.Value.IsValid() && Pair.Value->Type == EJson::Object
                ? Pair.Value->AsObject()
                : nullptr;
            if (!GroupObject.IsValid())
            {
                OutError = FString::Printf(TEXT("layout.groups.%s is not an object"), *Pair.Key);
                return false;
            }

            FR2LayoutGroup Group;
            Group.Id = Pair.Key;
            Group.Name = GroupObject->GetStringField(TEXT("name"));
            Group.Note = GroupObject->GetStringField(TEXT("note"));
            Group.TriangleCount = GroupObject->GetIntegerField(TEXT("triangles"));
            const TArray<FJsonValuePtr>& Bounds = GroupObject->GetArrayField(TEXT("bounds"));
            if (Bounds.Num() < 2 || !ReadVector3(Bounds[0]->AsArray(), Group.MinBounds) ||
                !ReadVector3(Bounds[1]->AsArray(), Group.MaxBounds))
            {
                OutError = FString::Printf(TEXT("layout.groups.%s has invalid bounds"), *Pair.Key);
                return false;
            }
            LayoutGroups.Add(MoveTemp(Group));
        }
    }

    const TSharedPtr<FJsonObject> BlocksObject = LayoutObject->GetObjectField(TEXT("blocks"));
    if (BlocksObject.IsValid())
    {
        for (const TPair<FString, TSharedPtr<FJsonValue>>& Pair : BlocksObject->Values)
        {
            const TSharedPtr<FJsonObject> BlockObject = Pair.Value.IsValid() && Pair.Value->Type == EJson::Object
                ? Pair.Value->AsObject()
                : nullptr;
            if (!BlockObject.IsValid())
            {
                OutError = FString::Printf(TEXT("layout.blocks.%s is not an object"), *Pair.Key);
                return false;
            }
            const TArray<FJsonValuePtr>& Rect = BlockObject->GetArrayField(TEXT("rect"));
            if (Rect.Num() < 4)
            {
                OutError = FString::Printf(TEXT("layout.blocks.%s has an invalid rect"), *Pair.Key);
                return false;
            }
            TArray<double> RectNumbers;
            if (!ReadNumbers(Rect, RectNumbers) || RectNumbers.Num() < 4)
            {
                OutError = FString::Printf(TEXT("layout.blocks.%s has non-numeric rect values"), *Pair.Key);
                return false;
            }

            FR2LayoutBlock Block;
            // Let JsonUtilities perform its reflected USTRUCT pass first. The
            // source uses the shorter `height` key, so the explicit assignments
            // below retain the exact source spelling and all four rect values.
            (void)FJsonObjectConverter::JsonObjectToUStruct(BlockObject.ToSharedRef(), &Block);
            Block.Id = Pair.Key;
            Block.Group = BlockObject->GetStringField(TEXT("group"));
            Block.RectPixels = FVector4(RectNumbers[0], RectNumbers[1], RectNumbers[2], RectNumbers[3]);
            Block.HeightMeters = BlockObject->GetNumberField(TEXT("height"));
            Block.Description = BlockObject->GetStringField(TEXT("description"));
            LayoutBlocks.Add(MoveTemp(Block));
        }
    }
    UniformScale = LayoutObject->GetNumberField(TEXT("uniformScale"));
    LayoutNotes = LayoutObject->GetStringField(TEXT("notes"));
    if (!FMath::IsFinite(UniformScale) || UniformScale <= 0.0)
    {
        OutError = TEXT("layout.uniformScale is invalid");
        return false;
    }

    TArray<double> RegistrationNumbers;
    if (!ReadNumbers(RegistrationObject->GetArrayField(TEXT("rectified_size")), RegistrationNumbers) || RegistrationNumbers.Num() < 2)
    {
        OutError = TEXT("registration.rectified_size is invalid");
        return false;
    }
    Registration.RectifiedSize = FIntPoint(FMath::RoundToInt(RegistrationNumbers[0]), FMath::RoundToInt(RegistrationNumbers[1]));
    if (!ReadPair(RegistrationObject->GetArrayField(TEXT("pixel_origin")), Registration.PixelOrigin) ||
        !ReadPair(RegistrationObject->GetArrayField(TEXT("source_image_origin")), Registration.SourceImageOrigin) ||
        !ReadPair(RegistrationObject->GetArrayField(TEXT("approx_m_per_deg")), Registration.ApproxMetersPerDegree) ||
        !ReadPairArray(RegistrationObject->GetArrayField(TEXT("control_pts")), Registration.ControlPoints) ||
        !ReadPairArray(RegistrationObject->GetArrayField(TEXT("map_to_image")), Registration.MapToImage) ||
        !ReadNumbers(RegistrationObject->GetArrayField(TEXT("corner_residual_m")), Registration.CornerResidualMeters) ||
        !ReadNumbers(RegistrationObject->GetArrayField(TEXT("pitch_edge_m")), Registration.PitchEdgeMeters))
    {
        OutError = TEXT("registration contains an invalid coordinate array");
        return false;
    }
    Registration.RotationDegrees = RegistrationObject->GetNumberField(TEXT("rotation_deg"));
    Registration.SourceRectificationFactor = RegistrationObject->GetNumberField(TEXT("source_rectification_factor"));
    Registration.MetersPerRectifiedPixel = RegistrationObject->GetNumberField(TEXT("metres_per_rectified_pixel"));

    if (!AerialRoot.IsValid() || AerialRoot->Type != EJson::Array)
    {
        OutError = TEXT("航拍相机.json must contain three shot groups");
        return false;
    }
    UR2CoordinateSubsystem* CoordinateSubsystem = GetWorld()
        ? GetWorld()->GetSubsystem<UR2CoordinateSubsystem>()
        : NewObject<UR2CoordinateSubsystem>();
    if (CoordinateSubsystem)
    {
        FR2CoordinateConfig CoordinateConfig = CoordinateSubsystem->GetCoordinateConfig();
        CoordinateConfig.OriginPxX = Registration.PixelOrigin.X;
        CoordinateConfig.OriginPxZ = Registration.PixelOrigin.Y;
        CoordinateConfig.MetersPerPixel = Registration.MetersPerRectifiedPixel;
        CoordinateConfig.HeightScale = UniformScale;
        CoordinateSubsystem->SetCoordinateConfig(CoordinateConfig);
    }
    for (const FJsonValuePtr& ShotGroupValue : AerialRoot->AsArray())
    {
        if (!ShotGroupValue.IsValid() || ShotGroupValue->Type != EJson::Array)
        {
            OutError = TEXT("航拍相机.json contains an invalid shot group");
            return false;
        }
        for (const FJsonValuePtr& ShotValue : ShotGroupValue->AsArray())
        {
            const TSharedPtr<FJsonObject> ShotObject = ShotValue.IsValid() && ShotValue->Type == EJson::Object
                ? ShotValue->AsObject()
                : nullptr;
            if (!ShotObject.IsValid())
            {
                OutError = TEXT("航拍相机.json contains an invalid shot");
                return false;
            }
            FR2AerialShot Shot;
            Shot.Shot = ShotObject->GetIntegerField(TEXT("shot"));
            Shot.Label = ShotObject->GetStringField(TEXT("label"));
            Shot.Source = ShotObject->GetIntegerField(TEXT("source"));
            Shot.Start = ShotObject->GetIntegerField(TEXT("start"));
            Shot.End = ShotObject->GetIntegerField(TEXT("end"));
            Shot.ReferenceFrame = ShotObject->GetIntegerField(TEXT("ref"));
            Shot.bGateEstimate = ShotObject->GetBoolField(TEXT("gateEstimate"));
            Shot.FlowMedian800 = ShotObject->GetNumberField(TEXT("flowMedian800"));
            if (!ReadNumbers(ShotObject->GetArrayField(TEXT("pts")), Shot.Timestamps))
            {
                OutError = FString::Printf(TEXT("shot %d has invalid timestamps"), Shot.Shot);
                return false;
            }
            if (Shot.End - Shot.Start != Shot.Timestamps.Num())
            {
                OutError = FString::Printf(TEXT("shot %d start/end does not span its timestamps"), Shot.Shot);
                return false;
            }
            for (int32 TimestampIndex = 1; TimestampIndex < Shot.Timestamps.Num(); ++TimestampIndex)
            {
                if (!(Shot.Timestamps[TimestampIndex] > Shot.Timestamps[TimestampIndex - 1]))
                {
                    OutError = FString::Printf(TEXT("shot %d timestamps are not strictly increasing"), Shot.Shot);
                    return false;
                }
            }

            const TArray<FJsonValuePtr>& PoseValues = ShotObject->GetArrayField(TEXT("pose"));
            if (PoseValues.Num() != Shot.Timestamps.Num())
            {
                OutError = FString::Printf(TEXT("shot %d timestamp/pose count mismatch"), Shot.Shot);
                return false;
            }
            Shot.Poses.Reserve(PoseValues.Num());
            for (const FJsonValuePtr& PoseValue : PoseValues)
            {
                if (!PoseValue.IsValid() || PoseValue->Type != EJson::Array)
                {
                    OutError = FString::Printf(TEXT("shot %d contains an invalid pose"), Shot.Shot);
                    return false;
                }
                TArray<double> PoseNumbers;
                if (!ReadNumbers(PoseValue->AsArray(), PoseNumbers) || PoseNumbers.Num() < 7)
                {
                    OutError = FString::Printf(TEXT("shot %d contains a short pose"), Shot.Shot);
                    return false;
                }
                FR2AerialPose Pose;
                Pose.Rodrigues = FVector(PoseNumbers[0], PoseNumbers[1], PoseNumbers[2]);
                Pose.Translation = FVector(PoseNumbers[3], PoseNumbers[4], PoseNumbers[5]);
                Pose.FocalLength = PoseNumbers[6];
                if (!FMath::IsFinite(Pose.FocalLength) || Pose.FocalLength <= 0.0)
                {
                    OutError = FString::Printf(TEXT("shot %d contains an invalid focal length"), Shot.Shot);
                    return false;
                }
                Pose.FovDegrees = FMath::RadiansToDegrees(2.0 * FMath::Atan(225.0 / Pose.FocalLength));

                if (CoordinateSubsystem)
                {
                    Pose.WorldTransform = CoordinateSubsystem->AerialPoseToWorldTransform(
                        Pose.Rodrigues, Pose.Translation, UniformScale);
                }
                Shot.Poses.Add(MoveTemp(Pose));
            }
            AerialShots.Add(MoveTemp(Shot));
        }
    }

    if (!TreesRoot.IsValid() || TreesRoot->Type != EJson::Array)
    {
        OutError = TEXT("r2-trees-data.json must contain an array");
        return false;
    }
    Trees.Reserve(TreesRoot->AsArray().Num());
    for (const FJsonValuePtr& TreeValue : TreesRoot->AsArray())
    {
        if (!TreeValue.IsValid() || TreeValue->Type != EJson::Array)
        {
            OutError = TEXT("r2-trees-data.json contains an invalid tree row");
            return false;
        }
        TArray<double> TreeNumbers;
        if (!ReadNumbers(TreeValue->AsArray(), TreeNumbers) || TreeNumbers.Num() < 4)
        {
            OutError = TEXT("r2-trees-data.json contains a short tree row");
            return false;
        }
        FR2TreeRecord Tree;
        Tree.X = TreeNumbers[0];
        Tree.Z = TreeNumbers[1];
        Tree.HeightMeters = TreeNumbers[2];
        Tree.RadiusMeters = TreeNumbers[3];
        // The third source value is a height attribute used for tree scaling,
        // not the ground elevation. Godot places these instances at y=0.
        Tree.WorldCentimeters = FVector(Tree.X * 100.0, Tree.Z * 100.0, 0.0);
        Trees.Add(MoveTemp(Tree));
    }

    int32 PoseCount = 0;
    for (const FR2AerialShot& Shot : AerialShots)
    {
        PoseCount += Shot.Poses.Num();
    }
    if (AerialShots.Num() != 21 || PoseCount != 5143 || Trees.Num() != 698)
    {
        OutError = FString::Printf(TEXT("R2 truth cardinality mismatch. shots=%d poses=%d trees=%d, expected 21/5143/698"),
                                   AerialShots.Num(), PoseCount, Trees.Num());
        ClearTruthData();
        return false;
    }

    bLoaded = true;
    return true;
}

int32 UR2TruthDataSubsystem::GetTotalPoseCount() const
{
    int32 Total = 0;
    for (const FR2AerialShot& Shot : AerialShots)
    {
        Total += Shot.Poses.Num();
    }
    return Total;
}

bool UR2TruthDataSubsystem::FindAerialShot(const int32 Shot, FR2AerialShot& OutShot) const
{
    for (const FR2AerialShot& Candidate : AerialShots)
    {
        if (Candidate.Shot == Shot)
        {
            OutShot = Candidate;
            return true;
        }
    }
    return false;
}

bool UR2TruthDataSubsystem::GetAerialPose(const int32 Shot, const int32 Frame, FR2AerialPose& OutPose) const
{
    for (const FR2AerialShot& Candidate : AerialShots)
    {
        if (Candidate.Shot == Shot && Candidate.Poses.IsValidIndex(Frame))
        {
            OutPose = Candidate.Poses[Frame];
            return true;
        }
    }
    return false;
}

bool UR2TruthDataSubsystem::GetTree(const int32 Index, FR2TreeRecord& OutTree) const
{
    if (!Trees.IsValidIndex(Index))
    {
        return false;
    }
    OutTree = Trees[Index];
    return true;
}

bool UR2TruthDataSubsystem::FindLayoutGroup(const FString& Id, FR2LayoutGroup& OutGroup) const
{
    for (const FR2LayoutGroup& Candidate : LayoutGroups)
    {
        if (Candidate.Id == Id)
        {
            OutGroup = Candidate;
            return true;
        }
    }
    return false;
}

bool UR2TruthDataSubsystem::FindLayoutBlock(const FString& Id, FR2LayoutBlock& OutBlock) const
{
    for (const FR2LayoutBlock& Candidate : LayoutBlocks)
    {
        if (Candidate.Id == Id)
        {
            OutBlock = Candidate;
            return true;
        }
    }
    return false;
}
