#pragma once

#include "CoreMinimal.h"
#include "Subsystems/GameInstanceSubsystem.h"
#include "CampusInputAdaptationSubsystem.generated.h"

UENUM(BlueprintType)
enum class ECampusInputDeviceKind : uint8
{
    KeyboardMouse = 0,
    Gamepad = 1,
    Touch = 2,
};

UENUM(BlueprintType)
enum class ECampusGameActionId : uint8
{
    Interact = 0,
    SwitchCharacterWheel = 1,
    RadioWheel = 2,
    OpenPhone = 3,
    ZoomMinimap = 4,
    Handbrake = 5,
    Nitro = 6,
    Sprint = 7,
    PhotoMode = 8,
    PauseMenu = 9,
};

UENUM(BlueprintType)
enum class ECampusHudLayoutPreset : uint8
{
    DefaultTouch = 0,
    DualPedalDrive = 1,
    LeftHanded = 2,
    MinimalImmersive = 3,
};

USTRUCT(BlueprintType)
struct LANGUANGCAMPUS_API FCampusSafeZoneLayout
{
    GENERATED_BODY()

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Adaptation")
    double LeftPx = 16.0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Adaptation")
    double RightPx = 16.0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Adaptation")
    double TopPx = 14.0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Adaptation")
    double BottomPx = 14.0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Adaptation")
    double DpiScale = 1.0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Adaptation")
    bool bIsUltrawide = false;
};

USTRUCT(BlueprintType)
struct LANGUANGCAMPUS_API FCampusHudElementPlacement
{
    GENERATED_BODY()

    UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "GTA|Layout")
    FString Id;

    UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "GTA|Layout")
    double NormX = 0.0;

    UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "GTA|Layout")
    double NormY = 0.0;

    UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "GTA|Layout")
    double Scale = 1.0;

    UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "GTA|Layout")
    double Opacity = 0.92;
};

UCLASS()
class LANGUANGCAMPUS_API UCampusInputAdaptationSubsystem final : public UGameInstanceSubsystem
{
    GENERATED_BODY()

public:
    UCampusInputAdaptationSubsystem();
    virtual ~UCampusInputAdaptationSubsystem();

    UFUNCTION(BlueprintCallable, Category = "GTA|Adaptation")
    void NotifyActiveInputDevice(ECampusInputDeviceKind DeviceKind);

    UFUNCTION(BlueprintPure, Category = "GTA|Adaptation")
    ECampusInputDeviceKind GetActiveInputDevice() const { return ActiveDevice; }

    UFUNCTION(BlueprintPure, Category = "GTA|Adaptation")
    FString GetActionPromptGlyph(ECampusGameActionId ActionId) const;

    UFUNCTION(BlueprintCallable, Category = "GTA|Adaptation")
    FCampusSafeZoneLayout UpdateSafeZone(int32 ViewportWidth, int32 ViewportHeight,
                                         double HardwareLeftInset, double HardwareRightInset,
                                         double HardwareTopInset, double HardwareBottomInset,
                                         double UserUiScale = 1.0);

    UFUNCTION(BlueprintPure, Category = "GTA|Adaptation")
    FCampusSafeZoneLayout GetSafeZoneLayout() const { return SafeZone; }

    UFUNCTION(BlueprintCallable, Category = "GTA|Layout")
    void ApplyLayoutPreset(ECampusHudLayoutPreset Preset);

    UFUNCTION(BlueprintCallable, Category = "GTA|Layout")
    bool UpdateElementPlacement(const FString& ElementId, double NormX, double NormY, double Scale, double Opacity);

    UFUNCTION(BlueprintPure, Category = "GTA|Layout")
    TArray<FCampusHudElementPlacement> GetLayoutElements() const { return Elements; }

    UFUNCTION(BlueprintPure, Category = "GTA|Layout")
    FString ExportLayoutJson() const;

    UFUNCTION(BlueprintCallable, Category = "GTA|Layout")
    bool ImportLayoutJson(const FString& JsonString);

    UFUNCTION(BlueprintPure, Category = "GTA|Adaptation")
    TArray<FString> GetCjkFontFallbackChain() const;

private:
    void SyncFromCore();

    ECampusInputDeviceKind ActiveDevice = ECampusInputDeviceKind::KeyboardMouse;
    FCampusSafeZoneLayout SafeZone;
    TArray<FCampusHudElementPlacement> Elements;

    struct FCoreInputState;
    TUniquePtr<FCoreInputState> CoreState;
};
