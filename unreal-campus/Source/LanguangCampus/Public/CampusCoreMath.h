#pragma once

// This header deliberately has no Unreal dependency.  The Unreal subsystem
// and the standalone C++20 tests both call these exact state transitions.
#include <algorithm>
#include <array>
#include <cmath>
#include <cstddef>
#include <cstdint>
#include <string>

namespace LanguangCampus::Core
{
inline double Clamp(const double Value, const double Minimum, const double Maximum)
{
    return std::max(Minimum, std::min(Maximum, Value));
}

struct VitalsState
{
    double Health = 100.0;
    double Armor = 0.0;
    double SpecialAbility = 100.0;
};

inline void NormalizeVitals(VitalsState& State)
{
    State.Health = Clamp(State.Health, 0.0, 100.0);
    State.Armor = Clamp(State.Armor, 0.0, 100.0);
    State.SpecialAbility = Clamp(State.SpecialAbility, 0.0, 100.0);
}

inline void ApplyDamage(VitalsState& State, double Damage)
{
    Damage = std::max(0.0, Damage);
    const double Absorbed = std::min(State.Armor, Damage);
    State.Armor -= Absorbed;
    State.Health -= Damage - Absorbed;
    NormalizeVitals(State);
}

inline void RestoreVitals(VitalsState& State, double Health, double Armor, double SpecialAbility)
{
    State.Health += std::max(0.0, Health);
    State.Armor += std::max(0.0, Armor);
    State.SpecialAbility += std::max(0.0, SpecialAbility);
    NormalizeVitals(State);
}

enum class WantedPhase : std::uint8_t
{
    Clear,
    Active,
    Evading,
    GreyCooldown,
};

struct WantedConfig
{
    double EvadeAfterSeconds = 3.0;
    double GreyCooldownSeconds = 10.0;
};

struct WantedState
{
    int Stars = 0;
    int GreyStars = 0;
    WantedPhase Phase = WantedPhase::Clear;
    bool PoliceHasLineOfSight = false;
    double LostSightSeconds = 0.0;
    double GreyCooldownRemaining = 0.0;
};

inline void SetWantedStars(WantedState& State, int Stars)
{
    State.Stars = static_cast<int>(Clamp(static_cast<double>(Stars), 0.0, 5.0));
    State.GreyStars = 0;
    State.LostSightSeconds = 0.0;
    State.GreyCooldownRemaining = 0.0;
    State.Phase = State.Stars == 0 ? WantedPhase::Clear : WantedPhase::Active;
    if (State.Stars == 0)
    {
        State.PoliceHasLineOfSight = false;
    }
}

inline void ReportCrime(WantedState& State, int AdditionalStars)
{
    const int NewStars = std::max(State.Stars, static_cast<int>(Clamp(static_cast<double>(AdditionalStars), 0.0, 5.0)));
    SetWantedStars(State, NewStars);
}

inline void TickWanted(WantedState& State, double DeltaSeconds, const bool PoliceHasLineOfSight,
                       const WantedConfig& Config = WantedConfig{})
{
    const double Delta = std::max(0.0, DeltaSeconds);
    State.PoliceHasLineOfSight = PoliceHasLineOfSight;
    if (State.Stars <= 0)
    {
        State = WantedState{};
        return;
    }

    if (PoliceHasLineOfSight)
    {
        State.Phase = WantedPhase::Active;
        State.GreyStars = 0;
        State.LostSightSeconds = 0.0;
        State.GreyCooldownRemaining = 0.0;
        return;
    }

    if (State.Phase == WantedPhase::GreyCooldown)
    {
        State.GreyStars = State.Stars;
        State.GreyCooldownRemaining = std::max(0.0, State.GreyCooldownRemaining - Delta);
        if (State.GreyCooldownRemaining <= 0.0)
        {
            State = WantedState{};
        }
        return;
    }

    State.Phase = WantedPhase::Evading;
    State.GreyStars = State.Stars;
    State.LostSightSeconds += Delta;
    if (State.LostSightSeconds >= std::max(0.0, Config.EvadeAfterSeconds))
    {
        State.Phase = WantedPhase::GreyCooldown;
        State.GreyCooldownRemaining = std::max(0.0, Config.GreyCooldownSeconds);
    }
}

struct CharacterSlot
{
    std::string Id;
    bool Unlocked = false;
};

struct CharacterRegistry
{
    static constexpr std::size_t SlotCount = 4;
    std::array<CharacterSlot, SlotCount> Slots{};
    int ActiveSlot = 0;

    CharacterRegistry()
    {
        for (std::size_t Index = 0; Index < SlotCount; ++Index)
        {
            Slots[Index].Id = "character_" + std::to_string(Index);
        }
        Slots[0].Unlocked = true;
    }
};

inline bool RegisterCharacter(CharacterRegistry& Registry, int Slot, const std::string& Id, bool Unlocked)
{
    if (Slot < 0 || Slot >= static_cast<int>(CharacterRegistry::SlotCount) || Id.empty())
    {
        return false;
    }
    Registry.Slots[static_cast<std::size_t>(Slot)] = CharacterSlot{Id, Unlocked};
    if (Registry.ActiveSlot == Slot && !Unlocked)
    {
        Registry.ActiveSlot = -1;
        for (std::size_t Index = 0; Index < CharacterRegistry::SlotCount; ++Index)
        {
            if (Registry.Slots[Index].Unlocked)
            {
                Registry.ActiveSlot = static_cast<int>(Index);
                break;
            }
        }
    }
    return true;
}

inline bool SetCharacterUnlocked(CharacterRegistry& Registry, int Slot, bool Unlocked)
{
    if (Slot < 0 || Slot >= static_cast<int>(CharacterRegistry::SlotCount))
    {
        return false;
    }
    Registry.Slots[static_cast<std::size_t>(Slot)].Unlocked = Unlocked;
    if (!Unlocked && Registry.ActiveSlot == Slot)
    {
        Registry.ActiveSlot = -1;
        for (std::size_t Index = 0; Index < CharacterRegistry::SlotCount; ++Index)
        {
            if (Registry.Slots[Index].Unlocked)
            {
                Registry.ActiveSlot = static_cast<int>(Index);
                break;
            }
        }
    }
    return true;
}

inline bool SwitchCharacter(CharacterRegistry& Registry, int Slot)
{
    if (Slot < 0 || Slot >= static_cast<int>(CharacterRegistry::SlotCount) ||
        !Registry.Slots[static_cast<std::size_t>(Slot)].Unlocked)
    {
        return false;
    }
    Registry.ActiveSlot = Slot;
    return true;
}

struct Vector3
{
    double X = 0.0;
    double Y = 0.0;
    double Z = 0.0;
};

enum class PhoneQuickAction : std::uint8_t
{
    None,
    CallVehicle,
    CallTaxi,
    ToggleRadio,
    SetWaypoint,
};

struct PhoneRadioState
{
    bool PhoneOpen = false;
    bool RadioEnabled = false;
    int RadioStation = 0;
    PhoneQuickAction LastQuickAction = PhoneQuickAction::None;
    bool HasWaypoint = false;
    Vector3 Waypoint{};
    std::string WaypointLabel;
};

inline void TogglePhone(PhoneRadioState& State)
{
    State.PhoneOpen = !State.PhoneOpen;
}

inline void SetRadio(PhoneRadioState& State, bool Enabled, int Station)
{
    State.RadioEnabled = Enabled;
    State.RadioStation = std::max(0, Station);
}

inline void TriggerQuickAction(PhoneRadioState& State, PhoneQuickAction Action)
{
    State.LastQuickAction = Action;
    if (Action == PhoneQuickAction::ToggleRadio)
    {
        State.RadioEnabled = !State.RadioEnabled;
    }
}

inline void SetWaypoint(PhoneRadioState& State, Vector3 Position, const std::string& Label)
{
    State.HasWaypoint = true;
    State.Waypoint = Position;
    State.WaypointLabel = Label;
    State.LastQuickAction = PhoneQuickAction::SetWaypoint;
}

inline void ClearWaypoint(PhoneRadioState& State)
{
    State.HasWaypoint = false;
    State.Waypoint = Vector3{};
    State.WaypointLabel.clear();
}
}
