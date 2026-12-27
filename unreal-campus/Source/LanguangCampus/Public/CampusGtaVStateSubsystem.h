#pragma once

#include "CoreMinimal.h"
#include "Subsystems/WorldSubsystem.h"
#include "CampusGtaVStateSubsystem.generated.h"

UENUM(BlueprintType)
enum class ECampusWantedPhase : uint8
{
    Clear,
    Active,
    Evading,
    GreyCooldown,
};

UENUM(BlueprintType)
enum class ECampusPhoneQuickAction : uint8
{
    None,
    CallVehicle,
    CallTaxi,
    ToggleRadio,
    SetWaypoint,
};

USTRUCT(BlueprintType)
struct LANGUANGCAMPUS_API FCampusVitalsState
{
    GENERATED_BODY()

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Vitals")
    double Health = 100.0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Vitals")
    double Armor = 0.0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Vitals")
    double SpecialAbility = 100.0;
};

USTRUCT(BlueprintType)
struct LANGUANGCAMPUS_API FCampusWantedState
{
    GENERATED_BODY()

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Wanted")
    int32 Stars = 0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Wanted")
    int32 GreyStars = 0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Wanted")
    ECampusWantedPhase Phase = ECampusWantedPhase::Clear;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Wanted")
    bool bPoliceHasLineOfSight = false;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Wanted")
    double LostSightSeconds = 0.0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Wanted")
    double GreyCooldownRemaining = 0.0;
};

USTRUCT(BlueprintType)
struct LANGUANGCAMPUS_API FCampusCharacterSlot
{
    GENERATED_BODY()

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Characters")
    FString Id;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Characters")
    bool bUnlocked = false;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Characters")
    bool bActive = false;
};

USTRUCT(BlueprintType)
struct LANGUANGCAMPUS_API FCampusPhoneRadioState
{
    GENERATED_BODY()

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Phone")
    bool bPhoneOpen = false;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Radio")
    bool bRadioEnabled = false;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Radio")
    int32 RadioStation = 0;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|Phone")
    ECampusPhoneQuickAction LastQuickAction = ECampusPhoneQuickAction::None;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|GPS")
    bool bHasWaypoint = false;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|GPS")
    FVector Waypoint = FVector::ZeroVector;

    UPROPERTY(BlueprintReadOnly, Category = "GTA|GPS")
    FString WaypointLabel;
};

UCLASS()
class LANGUANGCAMPUS_API UCampusGtaVStateSubsystem final : public UWorldSubsystem
{
    GENERATED_BODY()

public:
    UCampusGtaVStateSubsystem();
    virtual ~UCampusGtaVStateSubsystem();

    UFUNCTION(BlueprintCallable, Category = "GTA|State")
    void ResetState();

    /** Advances wanted-state timers using the same pure core logic as tests. */
    UFUNCTION(BlueprintCallable, Category = "GTA|Wanted")
    void TickState(double DeltaSeconds, bool bPoliceHasLineOfSight);

    UFUNCTION(BlueprintCallable, Category = "GTA|Wanted")
    void SetWantedStars(int32 Stars);

    UFUNCTION(BlueprintCallable, Category = "GTA|Wanted")
    void ReportCrime(int32 Stars);

    UFUNCTION(BlueprintCallable, Category = "GTA|Vitals")
    void ApplyDamage(double Damage);

    UFUNCTION(BlueprintCallable, Category = "GTA|Vitals")
    void RestoreVitals(double Health, double Armor, double SpecialAbility);

    UFUNCTION(BlueprintCallable, Category = "GTA|Characters")
    bool RegisterCharacter(int32 Slot, const FString& Id, bool bUnlocked);

    UFUNCTION(BlueprintCallable, Category = "GTA|Characters")
    bool SetCharacterUnlocked(int32 Slot, bool bUnlocked);

    UFUNCTION(BlueprintCallable, Category = "GTA|Characters")
    bool SwitchCharacter(int32 Slot);

    UFUNCTION(BlueprintCallable, Category = "GTA|Phone")
    void TogglePhone();

    UFUNCTION(BlueprintCallable, Category = "GTA|Radio")
    void SetRadio(bool bEnabled, int32 Station);

    UFUNCTION(BlueprintCallable, Category = "GTA|Phone")
    void TriggerQuickAction(ECampusPhoneQuickAction Action);

    UFUNCTION(BlueprintCallable, Category = "GTA|GPS")
    void SetGpsWaypoint(const FVector& WorldCentimeters, const FString& Label);

    UFUNCTION(BlueprintCallable, Category = "GTA|GPS")
    void ClearGpsWaypoint();

    UFUNCTION(BlueprintPure, Category = "GTA|Vitals")
    FCampusVitalsState GetVitals() const { return Vitals; }

    UFUNCTION(BlueprintPure, Category = "GTA|Wanted")
    FCampusWantedState GetWanted() const { return Wanted; }

    UFUNCTION(BlueprintPure, Category = "GTA|Characters")
    TArray<FCampusCharacterSlot> GetCharacterSlots() const { return CharacterSlots; }

    UFUNCTION(BlueprintPure, Category = "GTA|Characters")
    int32 GetActiveCharacterSlot() const { return ActiveCharacterSlot; }

    UFUNCTION(BlueprintPure, Category = "GTA|Phone")
    FCampusPhoneRadioState GetPhoneRadio() const { return PhoneRadio; }

private:
    void EnsureCoreState();
    void SyncWantedView();
    void SyncCharacterView();

    FCampusVitalsState Vitals;
    FCampusWantedState Wanted;
    TArray<FCampusCharacterSlot> CharacterSlots;
    FCampusPhoneRadioState PhoneRadio;
    int32 ActiveCharacterSlot = 0;
    double EvadeAfterSeconds = 3.0;
    double GreyCooldownSeconds = 10.0;

    struct FCoreState;
    TUniquePtr<FCoreState> CoreState;
};
