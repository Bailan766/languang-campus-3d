#pragma once

#include "CoreMinimal.h"
#include "Subsystems/WorldSubsystem.h"
#include "CampusGtaHudSubsystem.generated.h"

UENUM(BlueprintType)
enum class ECampusMinimapZoomMode : uint8
{
    Compact = 0,
    Expanded = 1,
    FullCampus = 2,
};

UENUM(BlueprintType)
enum class ECampusRadialWheelKind : uint8
{
    None = 0,
    Character = 1,
    Radio = 2,
    WeaponTool = 3,
};

UENUM(BlueprintType)
enum class ECampusPhoneAppId : uint8
{
    Home = 0,
    MapGps = 1,
    ContactsMissions = 2,
    GarageAirdrop = 3,
    CameraSnapmatic = 4,
    WeatherTime = 5,
    Badges = 6,
    SettingsLayout = 7,
    QuickSave = 8,
};

UENUM(BlueprintType)
enum class ECampusPhoneEffect : uint8
{
    None = 0,
    NavigateApp = 1,
    SpawnVehicleRequested = 2,
    WaypointRequested = 3,
    TimePresetCycled = 4,
    WeatherToggled = 5,
    CameraShutter = 6,
    QuickSaved = 7,
    MissionStarted = 8,
};

USTRUCT(BlueprintType)
struct LANGUANGCAMPUS_API FCampusMinimapSnapshot
{
    GENERATED_BODY()

    UPROPERTY(BlueprintReadOnly, Category = "GTA|HUD")
    ECampusMinimapZoomMode ZoomMode = ECampusMinimapZoomMode::Compact;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|HUD")
    double CoverageRadiusMeters = 72.0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|HUD")
    double TiltPitchDegrees = 0.0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|HUD")
    double LookaheadMeters = 0.0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|HUD")
    bool bHeadingUp = true;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|HUD")
    double HudOpacity = 1.0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|HUD")
    bool bLowHealthPulse = false;
};

USTRUCT(BlueprintType)
struct LANGUANGCAMPUS_API FCampusRadialWheelSnapshot
{
    GENERATED_BODY()

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Wheel")
    bool bOpen = false;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Wheel")
    ECampusRadialWheelKind Kind = ECampusRadialWheelKind::None;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Wheel")
    int32 SectorCount = 4;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Wheel")
    int32 HighlightedSector = 0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Wheel")
    int32 CommittedSector = 0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Wheel")
    double TimeDilation = 1.0;
};

USTRUCT(BlueprintType)
struct LANGUANGCAMPUS_API FCampusPhoneMenuSnapshot
{
    GENERATED_BODY()

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Phone")
    bool bOpen = false;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Phone")
    ECampusPhoneAppId CurrentApp = ECampusPhoneAppId::Home;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Phone")
    int32 GridCursor = 0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Phone")
    int32 SubListCursor = 0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Phone")
    int32 SelectedVehicleIndex = 0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Phone")
    int32 SelectedTimePreset = 0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Phone")
    bool bRainEnabled = false;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Phone")
    int32 SaveCount = 0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Phone")
    int32 PhotoCount = 0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Phone")
    ECampusPhoneEffect LastEffect = ECampusPhoneEffect::None;
};

UCLASS()
class LANGUANGCAMPUS_API UCampusGtaHudSubsystem final : public UWorldSubsystem
{
    GENERATED_BODY()

public:
    UCampusGtaHudSubsystem();
    virtual ~UCampusGtaHudSubsystem();

    UFUNCTION(BlueprintCallable, Category = "GTA|HUD")
    void TickHud(double DeltaSeconds, double SpeedMetersPerSec, bool bInVehicle,
                 bool bHadRecentInput, bool bCriticalAlert, double CurrentHealth);

    UFUNCTION(BlueprintCallable, Category = "GTA|HUD")
    ECampusMinimapZoomMode CycleMinimapZoom();

    UFUNCTION(BlueprintPure, Category = "GTA|HUD")
    FVector2D ProjectWorldToMinimap(const FVector& TargetWorldCm, const FVector& PlayerWorldCm,
                                    double PlayerYawRadians, bool& bOutInBounds) const;

    UFUNCTION(BlueprintCallable, Category = "GTA|Wheel")
    void OpenWheel(ECampusRadialWheelKind Kind, int32 SectorCount, int32 InitialSector);

    UFUNCTION(BlueprintCallable, Category = "GTA|Wheel")
    int32 UpdateWheelInput(double InputX, double InputY);

    UFUNCTION(BlueprintCallable, Category = "GTA|Wheel")
    int32 CommitAndCloseWheel();

    UFUNCTION(BlueprintCallable, Category = "GTA|Phone")
    void TogglePhone();

    UFUNCTION(BlueprintCallable, Category = "GTA|Phone")
    void MovePhoneCursor(int32 DeltaX, int32 DeltaY, int32 SubListCount = 6);

    UFUNCTION(BlueprintCallable, Category = "GTA|Phone")
    ECampusPhoneEffect ConfirmPhoneSelection();

    UFUNCTION(BlueprintCallable, Category = "GTA|Phone")
    bool BackPhoneMenu();

    UFUNCTION(BlueprintPure, Category = "GTA|HUD")
    FCampusMinimapSnapshot GetMinimapSnapshot() const { return MinimapSnapshot; }

    UFUNCTION(BlueprintPure, Category = "GTA|Wheel")
    FCampusRadialWheelSnapshot GetWheelSnapshot() const { return WheelSnapshot; }

    UFUNCTION(BlueprintPure, Category = "GTA|Phone")
    FCampusPhoneMenuSnapshot GetPhoneSnapshot() const { return PhoneSnapshot; }

private:
    void EnsureState();
    void SyncSnapshots(double CurrentHealth);

    FCampusMinimapSnapshot MinimapSnapshot;
    FCampusRadialWheelSnapshot WheelSnapshot;
    FCampusPhoneMenuSnapshot PhoneSnapshot;

    struct FCoreHudState;
    TUniquePtr<FCoreHudState> CoreState;
};
