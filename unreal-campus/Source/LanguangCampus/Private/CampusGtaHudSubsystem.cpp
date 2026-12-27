#include "CampusGtaHudSubsystem.h"

#include "CampusHudCore.h"

namespace
{
using namespace LanguangCampus::Hud;

ECampusMinimapZoomMode ToUnrealZoom(const MinimapZoomMode Mode)
{
    switch (Mode)
    {
    case MinimapZoomMode::Expanded: return ECampusMinimapZoomMode::Expanded;
    case MinimapZoomMode::FullCampus: return ECampusMinimapZoomMode::FullCampus;
    default: return ECampusMinimapZoomMode::Compact;
    }
}

RadialWheelKind ToCoreWheel(const ECampusRadialWheelKind Kind)
{
    switch (Kind)
    {
    case ECampusRadialWheelKind::Character: return RadialWheelKind::Character;
    case ECampusRadialWheelKind::Radio: return RadialWheelKind::Radio;
    case ECampusRadialWheelKind::WeaponTool: return RadialWheelKind::WeaponTool;
    default: return RadialWheelKind::None;
    }
}

ECampusRadialWheelKind ToUnrealWheel(const RadialWheelKind Kind)
{
    switch (Kind)
    {
    case RadialWheelKind::Character: return ECampusRadialWheelKind::Character;
    case RadialWheelKind::Radio: return ECampusRadialWheelKind::Radio;
    case RadialWheelKind::WeaponTool: return ECampusRadialWheelKind::WeaponTool;
    default: return ECampusRadialWheelKind::None;
    }
}

ECampusPhoneAppId ToUnrealApp(const PhoneAppId App)
{
    return static_cast<ECampusPhoneAppId>(static_cast<uint8>(App));
}

ECampusPhoneEffect ToUnrealEffect(const PhoneEffect Effect)
{
    return static_cast<ECampusPhoneEffect>(static_cast<uint8>(Effect));
}
}

struct UCampusGtaHudSubsystem::FCoreHudState
{
    MinimapViewState Minimap;
    RadialWheelState Wheel;
    PhoneMenuState Phone;
    HudImmersionState Immersion;
};

UCampusGtaHudSubsystem::UCampusGtaHudSubsystem()
    : CoreState(MakeUnique<FCoreHudState>())
{
    SyncSnapshots(100.0);
}

UCampusGtaHudSubsystem::~UCampusGtaHudSubsystem() = default;

void UCampusGtaHudSubsystem::EnsureState()
{
    if (!CoreState)
    {
        CoreState = MakeUnique<FCoreHudState>();
    }
}

void UCampusGtaHudSubsystem::TickHud(const double DeltaSeconds, const double SpeedMetersPerSec,
                                     const bool bInVehicle, const bool bHadRecentInput,
                                     const bool bCriticalAlert, const double CurrentHealth)
{
    EnsureState();
    UpdateMinimapView(CoreState->Minimap, SpeedMetersPerSec, bInVehicle, DeltaSeconds);
    UpdateHudImmersion(CoreState->Immersion, bHadRecentInput || CoreState->Wheel.Open || CoreState->Phone.Open,
                       bCriticalAlert || CurrentHealth < 25.0, DeltaSeconds);
    SyncSnapshots(CurrentHealth);
}

ECampusMinimapZoomMode UCampusGtaHudSubsystem::CycleMinimapZoom()
{
    EnsureState();
    const ECampusMinimapZoomMode Mode = ToUnrealZoom(CycleMinimapZoom(CoreState->Minimap));
    SyncSnapshots(100.0);
    return Mode;
}

FVector2D UCampusGtaHudSubsystem::ProjectWorldToMinimap(const FVector& TargetWorldCm,
                                                        const FVector& PlayerWorldCm,
                                                        const double PlayerYawRadians,
                                                        bool& bOutInBounds) const
{
    if (!CoreState)
    {
        bOutInBounds = true;
        return FVector2D(0.5, 0.5);
    }
    const MinimapPoint2D Point = ProjectWorldCmToMinimap(
        TargetWorldCm.X, TargetWorldCm.Y,
        PlayerWorldCm.X, PlayerWorldCm.Y,
        PlayerYawRadians, CoreState->Minimap);
    bOutInBounds = Point.InBounds;
    return FVector2D(Point.U, Point.V);
}

void UCampusGtaHudSubsystem::OpenWheel(const ECampusRadialWheelKind Kind, const int32 SectorCount,
                                       const int32 InitialSector)
{
    EnsureState();
    OpenRadialWheel(CoreState->Wheel, ToCoreWheel(Kind), SectorCount, InitialSector);
    SyncSnapshots(100.0);
}

int32 UCampusGtaHudSubsystem::UpdateWheelInput(const double InputX, const double InputY)
{
    EnsureState();
    const int32 Result = UpdateRadialWheelInput(CoreState->Wheel, InputX, InputY);
    SyncSnapshots(100.0);
    return Result;
}

int32 UCampusGtaHudSubsystem::CommitAndCloseWheel()
{
    EnsureState();
    const int32 Result = CommitAndCloseRadialWheel(CoreState->Wheel);
    SyncSnapshots(100.0);
    return Result;
}

void UCampusGtaHudSubsystem::TogglePhone()
{
    EnsureState();
    TogglePhoneMenu(CoreState->Phone);
    SyncSnapshots(100.0);
}

void UCampusGtaHudSubsystem::MovePhoneCursor(const int32 DeltaX, const int32 DeltaY, const int32 SubListCount)
{
    EnsureState();
    LanguangCampus::Hud::MovePhoneCursor(CoreState->Phone, DeltaX, DeltaY, SubListCount);
    SyncSnapshots(100.0);
}

ECampusPhoneEffect UCampusGtaHudSubsystem::ConfirmPhoneSelection()
{
    EnsureState();
    const ECampusPhoneEffect Effect = ToUnrealEffect(ConfirmPhoneSelection(CoreState->Phone));
    SyncSnapshots(100.0);
    return Effect;
}

bool UCampusGtaHudSubsystem::BackPhoneMenu()
{
    EnsureState();
    const bool bStayedOpen = LanguangCampus::Hud::BackPhoneMenu(CoreState->Phone);
    SyncSnapshots(100.0);
    return bStayedOpen;
}

void UCampusGtaHudSubsystem::SyncSnapshots(const double CurrentHealth)
{
    EnsureState();
    MinimapSnapshot.ZoomMode = ToUnrealZoom(CoreState->Minimap.Mode);
    MinimapSnapshot.CoverageRadiusMeters = CoreState->Minimap.CoverageRadiusMeters;
    MinimapSnapshot.TiltPitchDegrees = CoreState->Minimap.TiltPitchDegrees;
    MinimapSnapshot.LookaheadMeters = CoreState->Minimap.LookaheadMeters;
    MinimapSnapshot.bHeadingUp = CoreState->Minimap.HeadingUp;
    MinimapSnapshot.HudOpacity = CoreState->Immersion.HudOpacity;
    MinimapSnapshot.bLowHealthPulse = (CurrentHealth < 25.0);

    WheelSnapshot.bOpen = CoreState->Wheel.Open;
    WheelSnapshot.Kind = ToUnrealWheel(CoreState->Wheel.Kind);
    WheelSnapshot.SectorCount = CoreState->Wheel.SectorCount;
    WheelSnapshot.HighlightedSector = CoreState->Wheel.HighlightedSector;
    WheelSnapshot.CommittedSector = CoreState->Wheel.CommittedSector;
    WheelSnapshot.TimeDilation = CoreState->Wheel.TimeDilation;

    PhoneSnapshot.bOpen = CoreState->Phone.Open;
    PhoneSnapshot.CurrentApp = ToUnrealApp(CoreState->Phone.CurrentApp);
    PhoneSnapshot.GridCursor = CoreState->Phone.GridCursor;
    PhoneSnapshot.SubListCursor = CoreState->Phone.SubListCursor;
    PhoneSnapshot.SelectedVehicleIndex = CoreState->Phone.SelectedVehicleIndex;
    PhoneSnapshot.SelectedTimePreset = CoreState->Phone.SelectedTimePreset;
    PhoneSnapshot.bRainEnabled = CoreState->Phone.RainEnabled;
    PhoneSnapshot.SaveCount = CoreState->Phone.SaveCount;
    PhoneSnapshot.PhotoCount = CoreState->Phone.PhotoCount;
    PhoneSnapshot.LastEffect = ToUnrealEffect(CoreState->Phone.LastEffect);
}
