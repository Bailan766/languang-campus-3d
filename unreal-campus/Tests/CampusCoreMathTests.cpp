#include "CampusCoreMath.h"

#include <cassert>
#include <cmath>
#include <iostream>

using namespace LanguangCampus::Core;

static void ExpectNear(const double Actual, const double Expected, const double Epsilon = 1.0e-12)
{
    assert(std::abs(Actual - Expected) <= Epsilon);
}

int main()
{
    VitalsState Vitals;
    Vitals.Armor = 40.0;
    ApplyDamage(Vitals, 55.0);
    ExpectNear(Vitals.Armor, 0.0);
    ExpectNear(Vitals.Health, 85.0);
    RestoreVitals(Vitals, 20.0, 30.0, -4.0);
    ExpectNear(Vitals.Health, 100.0);
    ExpectNear(Vitals.Armor, 30.0);
    ExpectNear(Vitals.SpecialAbility, 100.0);

    WantedState Wanted;
    SetWantedStars(Wanted, 9);
    assert(Wanted.Stars == 5);
    SetWantedStars(Wanted, 3);
    assert(Wanted.Phase == WantedPhase::Active && Wanted.Stars == 3);
    TickWanted(Wanted, 1.0, false);
    assert(Wanted.Phase == WantedPhase::Evading && Wanted.GreyStars == 3);
    TickWanted(Wanted, 2.0, false);
    assert(Wanted.Phase == WantedPhase::GreyCooldown);
    ExpectNear(Wanted.GreyCooldownRemaining, 10.0);
    TickWanted(Wanted, 2.5, false);
    ExpectNear(Wanted.GreyCooldownRemaining, 7.5);
    TickWanted(Wanted, 0.1, true);
    assert(Wanted.Phase == WantedPhase::Active && Wanted.GreyStars == 0);
    TickWanted(Wanted, 3.0, false);
    assert(Wanted.Phase == WantedPhase::GreyCooldown);
    TickWanted(Wanted, 10.0, false);
    assert(Wanted.Phase == WantedPhase::Clear && Wanted.Stars == 0);

    CharacterRegistry Characters;
    assert(Characters.ActiveSlot == 0 && Characters.Slots[0].Unlocked);
    assert(RegisterCharacter(Characters, 1, "student_b", true));
    assert(RegisterCharacter(Characters, 2, "student_c", false));
    assert(!SwitchCharacter(Characters, 2));
    assert(SwitchCharacter(Characters, 1) && Characters.ActiveSlot == 1);
    assert(SetCharacterUnlocked(Characters, 2, true));
    assert(SwitchCharacter(Characters, 2) && Characters.ActiveSlot == 2);
    assert(!SwitchCharacter(Characters, 4));

    PhoneRadioState Phone;
    TogglePhone(Phone);
    assert(Phone.PhoneOpen);
    SetRadio(Phone, true, 4);
    assert(Phone.RadioEnabled && Phone.RadioStation == 4);
    TriggerQuickAction(Phone, PhoneQuickAction::ToggleRadio);
    assert(!Phone.RadioEnabled && Phone.LastQuickAction == PhoneQuickAction::ToggleRadio);
    SetWaypoint(Phone, Vector3{12.0, 34.0, 56.0}, "Lobby");
    assert(Phone.HasWaypoint && Phone.WaypointLabel == "Lobby");
    ClearWaypoint(Phone);
    assert(!Phone.HasWaypoint && Phone.WaypointLabel.empty());

    std::cout << "CampusCoreMathTests passed\n";
    return 0;
}
