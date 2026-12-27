#pragma once

// UE-independent core state & math for 1:1 GTA V HUD, dynamic GPS minimap,
// hold-to-open radial wheels (with slow-motion & hysteresis), and multi-app iFruit phone.

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <string>
#include <vector>

namespace LanguangCampus::Hud
{
constexpr double Pi = 3.14159265358979323846;

inline double ClampD(const double Value, const double MinV, const double MaxV)
{
    return std::max(MinV, std::min(MaxV, Value));
}

inline double LerpD(const double A, const double B, const double Alpha)
{
    const double T = ClampD(Alpha, 0.0, 1.0);
    return A + (B - A) * T;
}

enum class MinimapZoomMode : std::uint8_t
{
    Compact = 0,
    Expanded = 1,
    FullCampus = 2,
};

struct MinimapViewState
{
    MinimapZoomMode Mode = MinimapZoomMode::Compact;
    double CoverageRadiusMeters = 72.0;
    double TiltPitchDegrees = 0.0;
    double LookaheadMeters = 0.0;
    double TargetCoverageMeters = 72.0;
    double TargetTiltDegrees = 0.0;
    double TargetLookaheadMeters = 0.0;
    bool HeadingUp = true;
};

inline MinimapZoomMode CycleMinimapZoom(MinimapViewState& State)
{
    const int Next = (static_cast<int>(State.Mode) + 1) % 3;
    State.Mode = static_cast<MinimapZoomMode>(Next);
    State.HeadingUp = (State.Mode != MinimapZoomMode::FullCampus);
    return State.Mode;
}

inline void UpdateMinimapView(MinimapViewState& State, const double SpeedMetersPerSec,
                              const bool bInVehicle, const double DeltaSeconds)
{
    const double SpeedNorm = ClampD(SpeedMetersPerSec / 28.0, 0.0, 1.0);
    switch (State.Mode)
    {
    case MinimapZoomMode::Compact:
        State.TargetCoverageMeters = bInVehicle ? LerpD(95.0, 165.0, SpeedNorm) : 68.0;
        State.TargetTiltDegrees = bInVehicle ? LerpD(22.0, 36.0, SpeedNorm) : 0.0;
        State.TargetLookaheadMeters = bInVehicle ? LerpD(14.0, 38.0, SpeedNorm) : 4.0;
        State.HeadingUp = true;
        break;
    case MinimapZoomMode::Expanded:
        State.TargetCoverageMeters = bInVehicle ? LerpD(175.0, 240.0, SpeedNorm) : 145.0;
        State.TargetTiltDegrees = bInVehicle ? 18.0 : 0.0;
        State.TargetLookaheadMeters = bInVehicle ? 22.0 : 6.0;
        State.HeadingUp = true;
        break;
    case MinimapZoomMode::FullCampus:
        State.TargetCoverageMeters = 280.0;
        State.TargetTiltDegrees = 0.0;
        State.TargetLookaheadMeters = 0.0;
        State.HeadingUp = false;
        break;
    }

    const double Alpha = ClampD(DeltaSeconds * 7.5, 0.0, 1.0);
    if (DeltaSeconds <= 0.0)
    {
        return;
    }
    State.CoverageRadiusMeters = LerpD(State.CoverageRadiusMeters, State.TargetCoverageMeters, Alpha);
    State.TiltPitchDegrees = LerpD(State.TiltPitchDegrees, State.TargetTiltDegrees, Alpha);
    State.LookaheadMeters = LerpD(State.LookaheadMeters, State.TargetLookaheadMeters, Alpha);
}

struct MinimapPoint2D
{
    double U = 0.5;
    double V = 0.5;
    bool InBounds = true;
};

inline MinimapPoint2D ProjectWorldCmToMinimap(const double TargetEastCm, const double TargetSouthCm,
                                              const double PlayerEastCm, const double PlayerSouthCm,
                                              const double PlayerYawRadians, const MinimapViewState& View)
{
    const double RadiusCm = std::max(100.0, View.CoverageRadiusMeters * 100.0);
    double Dx = TargetEastCm - PlayerEastCm;
    double Dy = TargetSouthCm - PlayerSouthCm;

    if (View.HeadingUp)
    {
        const double FwdX = std::cos(PlayerYawRadians);
        const double FwdY = std::sin(PlayerYawRadians);
        const double RightX = -FwdY;
        const double RightY = FwdX;

        const double LocalForward = Dx * FwdX + Dy * FwdY - View.LookaheadMeters * 100.0;
        const double LocalRight = Dx * RightX + Dy * RightY;

        const double U = 0.5 + (LocalRight / (2.0 * RadiusCm));
        const double V = 0.5 - (LocalForward / (2.0 * RadiusCm));
        return {ClampD(U, 0.0, 1.0), ClampD(V, 0.0, 1.0), U >= 0.0 && U <= 1.0 && V >= 0.0 && V <= 1.0};
    }

    const double U = 0.5 + (Dx / (2.0 * RadiusCm));
    const double V = 0.5 + (Dy / (2.0 * RadiusCm));
    return {ClampD(U, 0.0, 1.0), ClampD(V, 0.0, 1.0), U >= 0.0 && U <= 1.0 && V >= 0.0 && V <= 1.0};
}

struct PoliceVisionCone
{
    double OriginEastCm = 0.0;
    double OriginSouthCm = 0.0;
    double YawRadians = 0.0;
    double HalfAngleRadians = 0.52;
    double RangeCm = 4200.0;
};

inline bool IsPointInsidePoliceCone(const double PlayerEastCm, const double PlayerSouthCm,
                                    const PoliceVisionCone& Cone)
{
    const double Dx = PlayerEastCm - Cone.OriginEastCm;
    const double Dy = PlayerSouthCm - Cone.OriginSouthCm;
    const double DistSq = Dx * Dx + Dy * Dy;
    if (DistSq > Cone.RangeCm * Cone.RangeCm)
    {
        return false;
    }
    if (DistSq <= 1.0e-4)
    {
        return true;
    }
    const double Dist = std::sqrt(DistSq);
    const double DirX = std::cos(Cone.YawRadians);
    const double DirY = std::sin(Cone.YawRadians);
    const double Dot = ClampD((Dx * DirX + Dy * DirY) / Dist, -1.0, 1.0);
    return std::acos(Dot) <= Cone.HalfAngleRadians;
}

struct GpsRouteSummary
{
    bool HasTarget = false;
    double DistanceMeters = 0.0;
    double EtaSeconds = 0.0;
};

inline GpsRouteSummary ComputeGpsSummary(const bool HasTarget, const double PlayerEastCm, const double PlayerSouthCm,
                                         const double TargetEastCm, const double TargetSouthCm,
                                         const double SpeedMps)
{
    if (!HasTarget)
    {
        return {};
    }
    const double DistMeters = std::hypot(TargetEastCm - PlayerEastCm, TargetSouthCm - PlayerSouthCm) / 100.0;
    const double CruiseSpeed = std::max(4.5, SpeedMps);
    return {true, DistMeters, DistMeters / CruiseSpeed};
}

enum class RadialWheelKind : std::uint8_t
{
    None = 0,
    Character = 1,
    Radio = 2,
    WeaponTool = 3,
};

struct RadialWheelState
{
    bool Open = false;
    RadialWheelKind Kind = RadialWheelKind::None;
    int SectorCount = 4;
    int HighlightedSector = 0;
    int CommittedSector = 0;
    double TimeDilation = 1.0;
    double Deadzone = 0.22;
    double HysteresisRadians = 0.14;
};

inline void OpenRadialWheel(RadialWheelState& State, const RadialWheelKind Kind,
                            const int SectorCount, const int InitialSector)
{
    State.Open = true;
    State.Kind = Kind;
    State.SectorCount = std::max(2, SectorCount);
    const int Clamped = std::max(0, std::min(State.SectorCount - 1, InitialSector));
    State.HighlightedSector = Clamped;
    State.CommittedSector = Clamped;
    State.TimeDilation = 0.25;
}

inline int UpdateRadialWheelInput(RadialWheelState& State, const double InputX, const double InputY)
{
    if (!State.Open || State.SectorCount <= 0)
    {
        return -1;
    }
    const double Mag = std::hypot(InputX, InputY);
    if (Mag < State.Deadzone)
    {
        return State.HighlightedSector;
    }

    double Angle = std::atan2(InputX, -InputY); // 0 = 12 o'clock clockwise
    if (Angle < 0.0)
    {
        Angle += 2.0 * Pi;
    }

    const double SectorWidth = (2.0 * Pi) / static_cast<double>(State.SectorCount);
    const int Candidate = static_cast<int>(std::floor((Angle + SectorWidth * 0.5) / SectorWidth)) % State.SectorCount;

    if (Candidate != State.HighlightedSector)
    {
        const double CurrentCenter = static_cast<double>(State.HighlightedSector) * SectorWidth;
        double Diff = std::abs(Angle - CurrentCenter);
        if (Diff > Pi)
        {
            Diff = 2.0 * Pi - Diff;
        }
        if (Diff >= (SectorWidth * 0.5 + State.HysteresisRadians))
        {
            State.HighlightedSector = Candidate;
        }
    }
    return State.HighlightedSector;
}

inline int CommitAndCloseRadialWheel(RadialWheelState& State)
{
    if (!State.Open)
    {
        return State.CommittedSector;
    }
    State.CommittedSector = State.HighlightedSector;
    State.Open = false;
    State.Kind = RadialWheelKind::None;
    State.TimeDilation = 1.0;
    return State.CommittedSector;
}

enum class PhoneAppId : std::uint8_t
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

enum class PhoneEffect : std::uint8_t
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

struct PhoneMenuState
{
    bool Open = false;
    PhoneAppId CurrentApp = PhoneAppId::Home;
    int GridCursor = 0; // 0..7 on home 2x4 grid, or list index inside an app
    int SubListCursor = 0;
    int SelectedVehicleIndex = 0;
    int SelectedTimePreset = 0; // 0=Morning, 1=Noon, 2=Dusk, 3=NightSelfStudy
    bool RainEnabled = false;
    int SaveCount = 0;
    int PhotoCount = 0;
    PhoneEffect LastEffect = PhoneEffect::None;
};

inline void TogglePhoneMenu(PhoneMenuState& Phone)
{
    Phone.Open = !Phone.Open;
    if (Phone.Open)
    {
        Phone.CurrentApp = PhoneAppId::Home;
    }
}

inline void MovePhoneCursor(PhoneMenuState& Phone, const int DeltaX, const int DeltaY, const int SubListItemCount = 6)
{
    if (!Phone.Open)
    {
        return;
    }
    if (Phone.CurrentApp == PhoneAppId::Home)
    {
        const int Col = ((Phone.GridCursor % 3) + DeltaX + 3) % 3;
        const int Row = ((Phone.GridCursor / 3) + DeltaY + 3) % 3;
        const int Next = Row * 3 + Col;
        Phone.GridCursor = std::min(7, Next);
    }
    else
    {
        const int Count = std::max(1, SubListItemCount);
        Phone.SubListCursor = ((Phone.SubListCursor + DeltaY) % Count + Count) % Count;
    }
}

inline PhoneEffect ConfirmPhoneSelection(PhoneMenuState& Phone)
{
    if (!Phone.Open)
    {
        return PhoneEffect::None;
    }
    if (Phone.CurrentApp == PhoneAppId::Home)
    {
        static constexpr std::array<PhoneAppId, 8> GridApps{
            PhoneAppId::MapGps,
            PhoneAppId::ContactsMissions,
            PhoneAppId::GarageAirdrop,
            PhoneAppId::CameraSnapmatic,
            PhoneAppId::WeatherTime,
            PhoneAppId::Badges,
            PhoneAppId::SettingsLayout,
            PhoneAppId::QuickSave,
        };
        Phone.CurrentApp = GridApps[static_cast<std::size_t>(ClampD(Phone.GridCursor, 0.0, 7.0))];
        Phone.SubListCursor = 0;
        if (Phone.CurrentApp == PhoneAppId::QuickSave)
        {
            ++Phone.SaveCount;
            Phone.LastEffect = PhoneEffect::QuickSaved;
            return Phone.LastEffect;
        }
        Phone.LastEffect = PhoneEffect::NavigateApp;
        return Phone.LastEffect;
    }

    switch (Phone.CurrentApp)
    {
    case PhoneAppId::MapGps:
        Phone.LastEffect = PhoneEffect::WaypointRequested;
        break;
    case PhoneAppId::ContactsMissions:
        Phone.LastEffect = PhoneEffect::MissionStarted;
        break;
    case PhoneAppId::GarageAirdrop:
        Phone.SelectedVehicleIndex = Phone.SubListCursor;
        Phone.LastEffect = PhoneEffect::SpawnVehicleRequested;
        break;
    case PhoneAppId::CameraSnapmatic:
        ++Phone.PhotoCount;
        Phone.LastEffect = PhoneEffect::CameraShutter;
        break;
    case PhoneAppId::WeatherTime:
        if (Phone.SubListCursor == 0)
        {
            Phone.SelectedTimePreset = (Phone.SelectedTimePreset + 1) % 4;
            Phone.LastEffect = PhoneEffect::TimePresetCycled;
        }
        else
        {
            Phone.RainEnabled = !Phone.RainEnabled;
            Phone.LastEffect = PhoneEffect::WeatherToggled;
        }
        break;
    case PhoneAppId::QuickSave:
        ++Phone.SaveCount;
        Phone.LastEffect = PhoneEffect::QuickSaved;
        break;
    default:
        Phone.LastEffect = PhoneEffect::NavigateApp;
        break;
    }
    return Phone.LastEffect;
}

inline bool BackPhoneMenu(PhoneMenuState& Phone)
{
    if (!Phone.Open)
    {
        return false;
    }
    if (Phone.CurrentApp != PhoneAppId::Home)
    {
        Phone.CurrentApp = PhoneAppId::Home;
        Phone.SubListCursor = 0;
        return true;
    }
    Phone.Open = false;
    return false;
}

struct HudImmersionState
{
    double IdleSeconds = 0.0;
    double AutoFadeDelaySeconds = 5.0;
    double HudOpacity = 1.0;
    bool ForceVisible = false;
};

inline void UpdateHudImmersion(HudImmersionState& State, const bool bHadRecentInput, const bool bCriticalAlert,
                               const double DeltaSeconds)
{
    if (bHadRecentInput || bCriticalAlert || State.ForceVisible)
    {
        State.IdleSeconds = 0.0;
        State.HudOpacity = 1.0;
        return;
    }
    State.IdleSeconds += std::max(0.0, DeltaSeconds);
    if (State.IdleSeconds >= State.AutoFadeDelaySeconds)
    {
        const double FadeProgress = ClampD((State.IdleSeconds - State.AutoFadeDelaySeconds) / 1.2, 0.0, 1.0);
        State.HudOpacity = LerpD(1.0, 0.25, FadeProgress);
    }
}
}
