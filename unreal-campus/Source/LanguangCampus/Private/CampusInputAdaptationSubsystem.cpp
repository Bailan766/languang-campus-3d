#include "CampusInputAdaptationSubsystem.h"

#include "CampusInputAdaptationCore.h"

namespace
{
using namespace LanguangCampus::InputAdaptation;

InputDeviceKind ToCoreDevice(const ECampusInputDeviceKind Device)
{
    return static_cast<InputDeviceKind>(static_cast<uint8>(Device));
}

GameActionId ToCoreAction(const ECampusGameActionId Action)
{
    return static_cast<GameActionId>(static_cast<uint8>(Action));
}

HudLayoutPreset ToCorePreset(const ECampusHudLayoutPreset Preset)
{
    return static_cast<HudLayoutPreset>(static_cast<uint8>(Preset));
}
}

struct UCampusInputAdaptationSubsystem::FCoreInputState
{
    HudLayoutProfile Profile = BuildPresetLayout(HudLayoutPreset::DefaultTouch);
};

UCampusInputAdaptationSubsystem::UCampusInputAdaptationSubsystem()
    : CoreState(MakeUnique<FCoreInputState>())
{
    SyncFromCore();
}

UCampusInputAdaptationSubsystem::~UCampusInputAdaptationSubsystem() = default;

void UCampusInputAdaptationSubsystem::NotifyActiveInputDevice(const ECampusInputDeviceKind DeviceKind)
{
    ActiveDevice = DeviceKind;
}

FString UCampusInputAdaptationSubsystem::GetActionPromptGlyph(const ECampusGameActionId ActionId) const
{
    const std::string Glyph = GetActionGlyph(ToCoreAction(ActionId), ToCoreDevice(ActiveDevice));
    return UTF8_TO_TCHAR(Glyph.c_str());
}

FCampusSafeZoneLayout UCampusInputAdaptationSubsystem::UpdateSafeZone(
    const int32 ViewportWidth, const int32 ViewportHeight,
    const double HardwareLeftInset, const double HardwareRightInset,
    const double HardwareTopInset, const double HardwareBottomInset,
    const double UserUiScale)
{
    const SafeZoneLayout CoreSafe = ComputeSafeZoneLayout(
        ViewportWidth, ViewportHeight,
        HardwareLeftInset, HardwareRightInset,
        HardwareTopInset, HardwareBottomInset,
        UserUiScale);
    SafeZone.LeftPx = CoreSafe.LeftPx;
    SafeZone.RightPx = CoreSafe.RightPx;
    SafeZone.TopPx = CoreSafe.TopPx;
    SafeZone.BottomPx = CoreSafe.BottomPx;
    SafeZone.DpiScale = CoreSafe.DpiScale;
    SafeZone.bIsUltrawide = CoreSafe.IsUltrawide;
    return SafeZone;
}

void UCampusInputAdaptationSubsystem::ApplyLayoutPreset(const ECampusHudLayoutPreset Preset)
{
    if (!CoreState)
    {
        CoreState = MakeUnique<FCoreInputState>();
    }
    CoreState->Profile = BuildPresetLayout(ToCorePreset(Preset));
    SyncFromCore();
}

bool UCampusInputAdaptationSubsystem::UpdateElementPlacement(const FString& ElementId,
                                                             const double NormX, const double NormY,
                                                             const double Scale, const double Opacity)
{
    if (!CoreState)
    {
        CoreState = MakeUnique<FCoreInputState>();
    }
    const std::string TargetId(TCHAR_TO_UTF8(*ElementId));
    for (HudElementPlacement& El : CoreState->Profile.Elements)
    {
        if (El.Id == TargetId)
        {
            El.NormX = NormX;
            El.NormY = NormY;
            El.Scale = Scale;
            El.Opacity = Opacity;
            ClampElementPlacement(El);
            SyncFromCore();
            return true;
        }
    }
    return false;
}

FString UCampusInputAdaptationSubsystem::ExportLayoutJson() const
{
    if (!CoreState)
    {
        return TEXT("{}");
    }
    const std::string Json = SerializeHudLayoutJson(CoreState->Profile);
    return UTF8_TO_TCHAR(Json.c_str());
}

bool UCampusInputAdaptationSubsystem::ImportLayoutJson(const FString& JsonString)
{
    if (!CoreState)
    {
        CoreState = MakeUnique<FCoreInputState>();
    }
    const std::string Utf8Json(TCHAR_TO_UTF8(*JsonString));
    const bool bOk = DeserializeHudLayoutJson(Utf8Json, CoreState->Profile);
    SyncFromCore();
    return bOk;
}

TArray<FString> UCampusInputAdaptationSubsystem::GetCjkFontFallbackChain() const
{
    TArray<FString> Out;
    for (const std::string& FontName : LanguangCampus::InputAdaptation::GetCjkFontFallbackChain())
    {
        Out.Add(UTF8_TO_TCHAR(FontName.c_str()));
    }
    return Out;
}

void UCampusInputAdaptationSubsystem::SyncFromCore()
{
    if (!CoreState) return;
    Elements.Reset();
    Elements.Reserve(static_cast<int32>(CoreState->Profile.Elements.size()));
    for (const HudElementPlacement& El : CoreState->Profile.Elements)
    {
        FCampusHudElementPlacement Item;
        Item.Id = UTF8_TO_TCHAR(El.Id.c_str());
        Item.NormX = El.NormX;
        Item.NormY = El.NormY;
        Item.Scale = El.Scale;
        Item.Opacity = El.Opacity;
        Elements.Add(MoveTemp(Item));
    }
}
