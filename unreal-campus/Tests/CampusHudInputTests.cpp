#include "CampusHudCore.h"
#include "CampusInputAdaptationCore.h"

#include <cassert>
#include <cmath>
#include <iostream>

using namespace LanguangCampus::Hud;
using namespace LanguangCampus::InputAdaptation;

static void ExpectNear(const double Actual, const double Expected, const double Eps = 1.0e-6)
{
    assert(std::abs(Actual - Expected) <= Eps);
}

int main()
{
    // 1. Minimap zoom cycle & vehicle tilt/lookahead interpolation
    MinimapViewState Map;
    assert(Map.Mode == MinimapZoomMode::Compact && Map.HeadingUp);
    UpdateMinimapView(Map, 20.0, true, 1.0);
    assert(Map.CoverageRadiusMeters > 100.0 && Map.TiltPitchDegrees > 20.0 && Map.LookaheadMeters > 15.0);

    assert(CycleMinimapZoom(Map) == MinimapZoomMode::Expanded);
    assert(CycleMinimapZoom(Map) == MinimapZoomMode::FullCampus);
    assert(!Map.HeadingUp);
    UpdateMinimapView(Map, 0.0, false, 2.0);
    ExpectNear(Map.TiltPitchDegrees, 0.0, 1.0e-3);
    assert(CycleMinimapZoom(Map) == MinimapZoomMode::Compact);

    // 2. Minimap projection & police LoS vision cone
    Map.LookaheadMeters = 0.0;
    Map.CoverageRadiusMeters = 100.0;
    const MinimapPoint2D Ahead = ProjectWorldCmToMinimap(1000.0, 0.0, 0.0, 0.0, 0.0, Map);
    assert(Ahead.InBounds && Ahead.V < 0.5);
    ExpectNear(Ahead.U, 0.5);

    const PoliceVisionCone Cone{0.0, 0.0, 0.0, 0.5, 3000.0};
    assert(IsPointInsidePoliceCone(1500.0, 200.0, Cone));
    assert(!IsPointInsidePoliceCone(-500.0, 0.0, Cone));
    assert(!IsPointInsidePoliceCone(4500.0, 0.0, Cone));

    const GpsRouteSummary Gps = ComputeGpsSummary(true, 0.0, 0.0, 3000.0, 4000.0, 10.0);
    assert(Gps.HasTarget);
    ExpectNear(Gps.DistanceMeters, 50.0);
    ExpectNear(Gps.EtaSeconds, 5.0);

    // 3. Radial wheel: slow-motion 0.25x, deadzone, hysteresis, commit
    RadialWheelState Wheel;
    OpenRadialWheel(Wheel, RadialWheelKind::Character, 4, 0);
    ExpectNear(Wheel.TimeDilation, 0.25);
    assert(UpdateRadialWheelInput(Wheel, 0.1, 0.0) == 0); // inside deadzone
    assert(UpdateRadialWheelInput(Wheel, 1.0, 0.0) == 1); // right = sector 1
    assert(UpdateRadialWheelInput(Wheel, 0.0, 1.0) == 2); // down = sector 2
    assert(CommitAndCloseRadialWheel(Wheel) == 2);
    assert(!Wheel.Open);
    ExpectNear(Wheel.TimeDilation, 1.0);

    // 4. iFruit multi-app smartphone state machine
    PhoneMenuState Phone;
    TogglePhoneMenu(Phone);
    assert(Phone.Open && Phone.CurrentApp == PhoneAppId::Home);
    MovePhoneCursor(Phone, 2, 0); // index 2 = GarageAirdrop
    assert(ConfirmPhoneSelection(Phone) == PhoneEffect::NavigateApp);
    assert(Phone.CurrentApp == PhoneAppId::GarageAirdrop);
    MovePhoneCursor(Phone, 0, 3, 8);
    assert(ConfirmPhoneSelection(Phone) == PhoneEffect::SpawnVehicleRequested);
    assert(Phone.SelectedVehicleIndex == 3);
    assert(BackPhoneMenu(Phone) && Phone.CurrentApp == PhoneAppId::Home);
    assert(!BackPhoneMenu(Phone) && !Phone.Open);

    // 5. Immersion auto-fade
    HudImmersionState Imm;
    UpdateHudImmersion(Imm, false, false, 6.2);
    ExpectNear(Imm.HudOpacity, 0.25, 1.0e-3);
    UpdateHudImmersion(Imm, true, false, 0.016);
    ExpectNear(Imm.HudOpacity, 1.0);

    // 6. Input adaptation: glyphs, deadzone, SafeZone ultrawide, JSON layout + corrupted fallback
    assert(GetActionGlyph(GameActionId::Interact, InputDeviceKind::KeyboardMouse) == "[E]");
    assert(GetActionGlyph(GameActionId::Interact, InputDeviceKind::Gamepad) == "Y / Triangle");
    assert(GetActionGlyph(GameActionId::Interact, InputDeviceKind::Touch) == "TOUCH_INTERACT");

    const StickOutput Dz = ApplyScaledRadialDeadzone(0.10, 0.10, 0.18);
    ExpectNear(Dz.Magnitude, 0.0);
    const StickOutput Active = ApplyScaledRadialDeadzone(1.0, 0.0, 0.20);
    ExpectNear(Active.X, 1.0);

    const SafeZoneLayout Ultra = ComputeSafeZoneLayout(3440, 1440, 0, 0, 0, 0, 1.0);
    assert(Ultra.IsUltrawide && Ultra.LeftPx > 250.0);

    const HudLayoutProfile Custom = BuildPresetLayout(HudLayoutPreset::DualPedalDrive);
    assert(Custom.DualPedalMode);
    const std::string Json = SerializeHudLayoutJson(Custom);
    HudLayoutProfile Loaded;
    assert(DeserializeHudLayoutJson(Json, Loaded));
    assert(Loaded.DualPedalMode && Loaded.Elements.size() == Custom.Elements.size());
    assert(!DeserializeHudLayoutJson("{broken_json", Loaded));
    assert(Loaded.Preset == HudLayoutPreset::DefaultTouch && !Loaded.Elements.empty());
    assert(GetCjkFontFallbackChain()[0] == "Microsoft YaHei UI");

    std::cout << "CampusHudInputTests passed\n";
    return 0;
}
