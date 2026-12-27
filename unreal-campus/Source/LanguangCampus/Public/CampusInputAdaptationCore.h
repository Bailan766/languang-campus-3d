#pragma once

// UE-independent core for multi-platform input hot-swap (Keyboard+Mouse / Gamepad / Touch),
// SafeZone + ultrawide + DPI adaptation, CJK font fallback chain, and 4-preset drag-and-drop HUD layout persistence.

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <sstream>
#include <string>
#include <vector>

namespace LanguangCampus::InputAdaptation
{
enum class InputDeviceKind : std::uint8_t
{
    KeyboardMouse = 0,
    Gamepad = 1,
    Touch = 2,
};

enum class GameActionId : std::uint8_t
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

inline std::string GetActionGlyph(const GameActionId Action, const InputDeviceKind Device)
{
    switch (Device)
    {
    case InputDeviceKind::Gamepad:
        switch (Action)
        {
        case GameActionId::Interact: return "Y / Triangle";
        case GameActionId::SwitchCharacterWheel: return "D-Pad Down";
        case GameActionId::RadioWheel: return "D-Pad Left";
        case GameActionId::OpenPhone: return "D-Pad Up";
        case GameActionId::ZoomMinimap: return "D-Pad Down x2";
        case GameActionId::Handbrake: return "RB / R1";
        case GameActionId::Nitro: return "A / Cross";
        case GameActionId::Sprint: return "A / Cross";
        case GameActionId::PhotoMode: return "View / Touchpad";
        case GameActionId::PauseMenu: return "Menu / Options";
        }
        break;
    case InputDeviceKind::Touch:
        switch (Action)
        {
        case GameActionId::Interact: return "TOUCH_INTERACT";
        case GameActionId::SwitchCharacterWheel: return "TOUCH_CHAR_WHEEL";
        case GameActionId::RadioWheel: return "TOUCH_RADIO";
        case GameActionId::OpenPhone: return "TOUCH_PHONE";
        case GameActionId::ZoomMinimap: return "TAP_MINIMAP";
        case GameActionId::Handbrake: return "TOUCH_DRIFT";
        case GameActionId::Nitro: return "TOUCH_NITRO";
        case GameActionId::Sprint: return "STICK_OUTER";
        case GameActionId::PhotoMode: return "TOUCH_CAMERA";
        case GameActionId::PauseMenu: return "TOUCH_MENU";
        }
        break;
    case InputDeviceKind::KeyboardMouse:
    default:
        switch (Action)
        {
        case GameActionId::Interact: return "[E]";
        case GameActionId::SwitchCharacterWheel: return "[Alt]";
        case GameActionId::RadioWheel: return "[Q]";
        case GameActionId::OpenPhone: return "[ArrowUp]";
        case GameActionId::ZoomMinimap: return "[Z]";
        case GameActionId::Handbrake: return "[Space]";
        case GameActionId::Nitro: return "[Shift]";
        case GameActionId::Sprint: return "[Shift]";
        case GameActionId::PhotoMode: return "[P]";
        case GameActionId::PauseMenu: return "[Esc]";
        }
        break;
    }
    return "";
}

struct StickOutput
{
    double X = 0.0;
    double Y = 0.0;
    double Magnitude = 0.0;
};

inline StickOutput ApplyScaledRadialDeadzone(const double RawX, const double RawY, const double Deadzone = 0.18)
{
    const double Dz = std::max(0.0, std::min(0.95, Deadzone));
    const double Len = std::hypot(RawX, RawY);
    if (Len <= Dz || Len <= 1.0e-8)
    {
        return {0.0, 0.0, 0.0};
    }
    const double ClampedLen = std::min(1.0, Len);
    const double Scaled = (ClampedLen - Dz) / (1.0 - Dz);
    const double Nx = RawX / Len;
    const double Ny = RawY / Len;
    return {Nx * Scaled, Ny * Scaled, Scaled};
}

struct SafeZoneLayout
{
    double LeftPx = 16.0;
    double RightPx = 16.0;
    double TopPx = 14.0;
    double BottomPx = 14.0;
    double DpiScale = 1.0;
    bool IsUltrawide = false;
};

inline SafeZoneLayout ComputeSafeZoneLayout(const int ViewportWidth, const int ViewportHeight,
                                            const double HardwareLeftInset, const double HardwareRightInset,
                                            const double HardwareTopInset, const double HardwareBottomInset,
                                            const double UserUiScale = 1.0)
{
    const double W = std::max(320, ViewportWidth);
    const double H = std::max(240, ViewportHeight);
    const double Aspect = W / H;
    const bool Ultrawide = Aspect > 2.05;

    // On ultrawide displays (e.g. 21:9, 32:9), anchor core HUD within comfortable central 16:9/18:9 reach
    const double UltrawidePad = Ultrawide ? std::max(0.0, (W - H * 1.95) * 0.5) : 0.0;
    const double BaseScale = std::max(0.75, std::min(1.50, (H / 1080.0) * UserUiScale));

    SafeZoneLayout Result;
    Result.LeftPx = std::max(16.0, std::max(HardwareLeftInset, UltrawidePad));
    Result.RightPx = std::max(16.0, std::max(HardwareRightInset, UltrawidePad));
    Result.TopPx = std::max(12.0, HardwareTopInset);
    Result.BottomPx = std::max(14.0, HardwareBottomInset);
    Result.DpiScale = BaseScale;
    Result.IsUltrawide = Ultrawide;
    return Result;
}

inline std::array<std::string, 4> GetCjkFontFallbackChain()
{
    return {
        "Microsoft YaHei UI",
        "PingFang SC",
        "Noto Sans CJK SC",
        "SimHei",
    };
}

enum class HudLayoutPreset : std::uint8_t
{
    DefaultTouch = 0,
    DualPedalDrive = 1,
    LeftHanded = 2,
    MinimalImmersive = 3,
};

struct HudElementPlacement
{
    std::string Id;
    double NormX = 0.0;
    double NormY = 0.0;
    double Scale = 1.0;
    double Opacity = 0.92;
};

struct HudLayoutProfile
{
    int SchemaVersion = 1;
    HudLayoutPreset Preset = HudLayoutPreset::DefaultTouch;
    bool DualPedalMode = false;
    std::vector<HudElementPlacement> Elements;
};

inline void ClampElementPlacement(HudElementPlacement& El)
{
    El.NormX = std::max(0.0, std::min(1.0, El.NormX));
    El.NormY = std::max(0.0, std::min(1.0, El.NormY));
    El.Scale = std::max(0.70, std::min(1.80, El.Scale));
    El.Opacity = std::max(0.25, std::min(1.00, El.Opacity));
}

inline HudLayoutProfile BuildPresetLayout(const HudLayoutPreset Preset)
{
    HudLayoutProfile Profile;
    Profile.Preset = Preset;
    Profile.DualPedalMode = (Preset == HudLayoutPreset::DualPedalDrive);

    const double Alpha = (Preset == HudLayoutPreset::MinimalImmersive) ? 0.55 : 0.92;
    const bool LeftSwap = (Preset == HudLayoutPreset::LeftHanded);

    Profile.Elements = {
        {"minimap", LeftSwap ? 0.80 : 0.02, 0.72, 1.0, Alpha},
        {"vitals", LeftSwap ? 0.80 : 0.02, 0.94, 1.0, Alpha},
        {"wanted", LeftSwap ? 0.02 : 0.84, 0.03, 1.0, Alpha},
        {"joystick", LeftSwap ? 0.78 : 0.05, 0.62, 1.05, Alpha},
        {"actions", LeftSwap ? 0.05 : 0.78, 0.64, 1.05, Alpha},
        {"phone", LeftSwap ? 0.03 : 0.81, 0.45, 1.0, 0.96},
        {"fps_pill", 0.46, 0.02, 0.95, Alpha},
    };
    return Profile;
}

inline std::string SerializeHudLayoutJson(const HudLayoutProfile& Profile)
{
    std::ostringstream Out;
    Out << "{\"schemaVersion\":" << Profile.SchemaVersion
        << ",\"preset\":" << static_cast<int>(Profile.Preset)
        << ",\"dualPedalMode\":" << (Profile.DualPedalMode ? "true" : "false")
        << ",\"elements\":[";
    for (std::size_t I = 0; I < Profile.Elements.size(); ++I)
    {
        HudElementPlacement El = Profile.Elements[I];
        ClampElementPlacement(El);
        if (I > 0) Out << ",";
        Out << "{\"id\":\"" << El.Id << "\""
            << ",\"x\":" << El.NormX
            << ",\"y\":" << El.NormY
            << ",\"scale\":" << El.Scale
            << ",\"opacity\":" << El.Opacity << "}";
    }
    Out << "]}";
    return Out.str();
}

inline bool TryParseNumberField(const std::string& Chunk, const std::string& Key, double& OutValue)
{
    const std::string Pattern = "\"" + Key + "\":";
    const std::size_t Pos = Chunk.find(Pattern);
    if (Pos == std::string::npos) return false;
    const char* Start = Chunk.c_str() + Pos + Pattern.size();
    char* End = nullptr;
    const double Parsed = std::strtod(Start, &End);
    if (End == Start || !std::isfinite(Parsed)) return false;
    OutValue = Parsed;
    return true;
}

inline bool DeserializeHudLayoutJson(const std::string& Json, HudLayoutProfile& OutProfile)
{
    double Schema = 0.0;
    double PresetNum = 0.0;
    if (!TryParseNumberField(Json, "schemaVersion", Schema) ||
        !TryParseNumberField(Json, "preset", PresetNum) ||
        Schema < 1.0 || PresetNum < 0.0 || PresetNum > 3.0)
    {
        OutProfile = BuildPresetLayout(HudLayoutPreset::DefaultTouch);
        return false;
    }

    const std::size_t ElPos = Json.find("\"elements\":[");
    if (ElPos == std::string::npos)
    {
        OutProfile = BuildPresetLayout(HudLayoutPreset::DefaultTouch);
        return false;
    }

    HudLayoutProfile Parsed;
    Parsed.SchemaVersion = static_cast<int>(Schema);
    Parsed.Preset = static_cast<HudLayoutPreset>(static_cast<int>(PresetNum));
    Parsed.DualPedalMode = Json.find("\"dualPedalMode\":true") != std::string::npos;

    std::size_t Cursor = ElPos;
    while (true)
    {
        const std::size_t ObjStart = Json.find('{', Cursor);
        if (ObjStart == std::string::npos) break;
        const std::size_t ObjEnd = Json.find('}', ObjStart);
        if (ObjEnd == std::string::npos)
        {
            OutProfile = BuildPresetLayout(HudLayoutPreset::DefaultTouch);
            return false;
        }

        const std::string Chunk = Json.substr(ObjStart, ObjEnd - ObjStart + 1);
        const std::size_t IdKey = Chunk.find("\"id\":\"");
        if (IdKey == std::string::npos)
        {
            OutProfile = BuildPresetLayout(HudLayoutPreset::DefaultTouch);
            return false;
        }
        const std::size_t IdStart = IdKey + 6;
        const std::size_t IdEnd = Chunk.find('"', IdStart);
        if (IdEnd == std::string::npos || IdEnd == IdStart)
        {
            OutProfile = BuildPresetLayout(HudLayoutPreset::DefaultTouch);
            return false;
        }

        HudElementPlacement El;
        El.Id = Chunk.substr(IdStart, IdEnd - IdStart);
        if (!TryParseNumberField(Chunk, "x", El.NormX) ||
            !TryParseNumberField(Chunk, "y", El.NormY) ||
            !TryParseNumberField(Chunk, "scale", El.Scale) ||
            !TryParseNumberField(Chunk, "opacity", El.Opacity))
        {
            OutProfile = BuildPresetLayout(HudLayoutPreset::DefaultTouch);
            return false;
        }
        ClampElementPlacement(El);
        Parsed.Elements.push_back(El);
        Cursor = ObjEnd + 1;
    }

    if (Parsed.Elements.empty())
    {
        OutProfile = BuildPresetLayout(HudLayoutPreset::DefaultTouch);
        return false;
    }
    OutProfile = Parsed;
    return true;
}
}
