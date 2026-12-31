#include "CampusGtaVStateSubsystem.h"

#include "CampusCoreMath.h"

namespace
{
ECampusWantedPhase ToUnrealWantedPhase(const LanguangCampus::Core::WantedPhase Phase)
{
    switch (Phase)
    {
    case LanguangCampus::Core::WantedPhase::Active:
        return ECampusWantedPhase::Active;
    case LanguangCampus::Core::WantedPhase::Evading:
        return ECampusWantedPhase::Evading;
    case LanguangCampus::Core::WantedPhase::GreyCooldown:
        return ECampusWantedPhase::GreyCooldown;
    default:
        return ECampusWantedPhase::Clear;
    }
}

LanguangCampus::Core::PhoneQuickAction ToCoreQuickAction(const ECampusPhoneQuickAction Action)
{
    switch (Action)
    {
    case ECampusPhoneQuickAction::CallVehicle:
        return LanguangCampus::Core::PhoneQuickAction::CallVehicle;
    case ECampusPhoneQuickAction::CallTaxi:
        return LanguangCampus::Core::PhoneQuickAction::CallTaxi;
    case ECampusPhoneQuickAction::ToggleRadio:
        return LanguangCampus::Core::PhoneQuickAction::ToggleRadio;
    case ECampusPhoneQuickAction::SetWaypoint:
        return LanguangCampus::Core::PhoneQuickAction::SetWaypoint;
    default:
        return LanguangCampus::Core::PhoneQuickAction::None;
    }
}

ECampusPhoneQuickAction ToUnrealQuickAction(const LanguangCampus::Core::PhoneQuickAction Action)
{
    switch (Action)
    {
    case LanguangCampus::Core::PhoneQuickAction::CallVehicle:
        return ECampusPhoneQuickAction::CallVehicle;
    case LanguangCampus::Core::PhoneQuickAction::CallTaxi:
        return ECampusPhoneQuickAction::CallTaxi;
    case LanguangCampus::Core::PhoneQuickAction::ToggleRadio:
        return ECampusPhoneQuickAction::ToggleRadio;
    case LanguangCampus::Core::PhoneQuickAction::SetWaypoint:
        return ECampusPhoneQuickAction::SetWaypoint;
    default:
        return ECampusPhoneQuickAction::None;
    }
}
}

struct UCampusGtaVStateSubsystem::FCoreState
{
    LanguangCampus::Core::VitalsState Vitals;
    LanguangCampus::Core::WantedState Wanted;
    LanguangCampus::Core::CharacterRegistry Characters;
    LanguangCampus::Core::PhoneRadioState PhoneRadio;
};

UCampusGtaVStateSubsystem::UCampusGtaVStateSubsystem()
    : CoreState(MakeUnique<FCoreState>())
{
    ResetState();
}

UCampusGtaVStateSubsystem::~UCampusGtaVStateSubsystem() = default;

void UCampusGtaVStateSubsystem::EnsureCoreState()
{
    if (!CoreState)
    {
        CoreState = MakeUnique<FCoreState>();
    }
}

void UCampusGtaVStateSubsystem::ResetState()
{
    EnsureCoreState();
    *CoreState = FCoreState();
    Vitals = FCampusVitalsState();
    Wanted = FCampusWantedState();
    PhoneRadio = FCampusPhoneRadioState();
    ActiveCharacterSlot = CoreState->Characters.ActiveSlot;
    CharacterSlots.Reset();
    SyncCharacterView();
}

void UCampusGtaVStateSubsystem::TickState(const double DeltaSeconds, const bool bPoliceHasLineOfSight)
{
    EnsureCoreState();
    const LanguangCampus::Core::WantedConfig Config{EvadeAfterSeconds, GreyCooldownSeconds};
    LanguangCampus::Core::TickWanted(CoreState->Wanted, DeltaSeconds, bPoliceHasLineOfSight, Config);
    SyncWantedView();
}

void UCampusGtaVStateSubsystem::SyncWantedView()
{
    EnsureCoreState();
    Wanted.Stars = CoreState->Wanted.Stars;
    Wanted.GreyStars = CoreState->Wanted.GreyStars;
    Wanted.Phase = ToUnrealWantedPhase(CoreState->Wanted.Phase);
    Wanted.bPoliceHasLineOfSight = CoreState->Wanted.PoliceHasLineOfSight;
    Wanted.LostSightSeconds = CoreState->Wanted.LostSightSeconds;
    Wanted.GreyCooldownRemaining = CoreState->Wanted.GreyCooldownRemaining;
}

void UCampusGtaVStateSubsystem::SetWantedStars(const int32 Stars)
{
    EnsureCoreState();
    LanguangCampus::Core::SetWantedStars(CoreState->Wanted, Stars);
    SyncWantedView();
}

void UCampusGtaVStateSubsystem::ReportCrime(const int32 Stars)
{
    EnsureCoreState();
    LanguangCampus::Core::ReportCrime(CoreState->Wanted, Stars);
    SyncWantedView();
}

void UCampusGtaVStateSubsystem::ApplyDamage(const double Damage)
{
    EnsureCoreState();
    LanguangCampus::Core::ApplyDamage(CoreState->Vitals, Damage);
    Vitals.Health = CoreState->Vitals.Health;
    Vitals.Armor = CoreState->Vitals.Armor;
    Vitals.SpecialAbility = CoreState->Vitals.SpecialAbility;
}

void UCampusGtaVStateSubsystem::RestoreVitals(const double Health, const double Armor, const double SpecialAbility)
{
    EnsureCoreState();
    LanguangCampus::Core::RestoreVitals(CoreState->Vitals, Health, Armor, SpecialAbility);
    Vitals.Health = CoreState->Vitals.Health;
    Vitals.Armor = CoreState->Vitals.Armor;
    Vitals.SpecialAbility = CoreState->Vitals.SpecialAbility;
}

bool UCampusGtaVStateSubsystem::RegisterCharacter(const int32 Slot, const FString& Id, const bool bUnlocked)
{
    EnsureCoreState();
    const std::string Utf8Id(TCHAR_TO_UTF8(*Id));
    const bool bResult = LanguangCampus::Core::RegisterCharacter(CoreState->Characters, Slot, Utf8Id, bUnlocked);
    SyncCharacterView();
    return bResult;
}

bool UCampusGtaVStateSubsystem::SetCharacterUnlocked(const int32 Slot, const bool bUnlocked)
{
    EnsureCoreState();
    const bool bResult = LanguangCampus::Core::SetCharacterUnlocked(CoreState->Characters, Slot, bUnlocked);
    SyncCharacterView();
    return bResult;
}

bool UCampusGtaVStateSubsystem::SwitchCharacter(const int32 Slot)
{
    EnsureCoreState();
    const bool bResult = LanguangCampus::Core::SwitchCharacter(CoreState->Characters, Slot);
    SyncCharacterView();
    return bResult;
}

void UCampusGtaVStateSubsystem::TogglePhone()
{
    EnsureCoreState();
    LanguangCampus::Core::TogglePhone(CoreState->PhoneRadio);
    SyncCharacterView();
}

void UCampusGtaVStateSubsystem::SetRadio(const bool bEnabled, const int32 Station)
{
    EnsureCoreState();
    LanguangCampus::Core::SetRadio(CoreState->PhoneRadio, bEnabled, Station);
    SyncCharacterView();
}

void UCampusGtaVStateSubsystem::TriggerQuickAction(const ECampusPhoneQuickAction Action)
{
    EnsureCoreState();
    LanguangCampus::Core::TriggerQuickAction(CoreState->PhoneRadio, ToCoreQuickAction(Action));
    SyncCharacterView();
}

void UCampusGtaVStateSubsystem::SetGpsWaypoint(const FVector& WorldCentimeters, const FString& Label)
{
    EnsureCoreState();
    LanguangCampus::Core::SetWaypoint(
        CoreState->PhoneRadio,
        LanguangCampus::Core::Vector3{WorldCentimeters.X, WorldCentimeters.Y, WorldCentimeters.Z},
        std::string(TCHAR_TO_UTF8(*Label)));
    SyncCharacterView();
}

void UCampusGtaVStateSubsystem::ClearGpsWaypoint()
{
    EnsureCoreState();
    LanguangCampus::Core::ClearWaypoint(CoreState->PhoneRadio);
    SyncCharacterView();
}

void UCampusGtaVStateSubsystem::SyncCharacterView()
{
    EnsureCoreState();
    ActiveCharacterSlot = CoreState->Characters.ActiveSlot;
    CharacterSlots.SetNum(static_cast<int32>(LanguangCampus::Core::CharacterRegistry::SlotCount));
    for (int32 Index = 0; Index < CharacterSlots.Num(); ++Index)
    {
        const auto& CoreSlot = CoreState->Characters.Slots[static_cast<std::size_t>(Index)];
        CharacterSlots[Index].Id = UTF8_TO_TCHAR(CoreSlot.Id.c_str());
        CharacterSlots[Index].bUnlocked = CoreSlot.Unlocked;
        CharacterSlots[Index].bActive = (Index == ActiveCharacterSlot);
    }

    PhoneRadio.bPhoneOpen = CoreState->PhoneRadio.PhoneOpen;
    PhoneRadio.bRadioEnabled = CoreState->PhoneRadio.RadioEnabled;
    PhoneRadio.RadioStation = CoreState->PhoneRadio.RadioStation;
    PhoneRadio.LastQuickAction = ToUnrealQuickAction(CoreState->PhoneRadio.LastQuickAction);
    PhoneRadio.bHasWaypoint = CoreState->PhoneRadio.HasWaypoint;
    PhoneRadio.Waypoint = FVector(CoreState->PhoneRadio.Waypoint.X,
                                  CoreState->PhoneRadio.Waypoint.Y,
                                  CoreState->PhoneRadio.Waypoint.Z);
    PhoneRadio.WaypointLabel = UTF8_TO_TCHAR(CoreState->PhoneRadio.WaypointLabel.c_str());
}
