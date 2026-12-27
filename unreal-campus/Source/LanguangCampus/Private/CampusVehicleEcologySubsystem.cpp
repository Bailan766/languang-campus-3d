#include "CampusVehicleEcologySubsystem.h"
#include "CampusVehicleCore.h"

struct UCampusVehicleEcologySubsystem::Impl
{
    LanguangCampus::Vehicle::VehicleDynamicsState Vehicle;
    LanguangCampus::Vehicle::PoliceDispatchPlan Dispatch;
    LanguangCampus::Vehicle::MissionSaveState Save;
};

void UCampusVehicleEcologySubsystem::EnsureImpl()
{
    if (!State)
    {
        State = new Impl();
    }
}

void UCampusVehicleEcologySubsystem::Deinitialize()
{
    delete State;
    State = nullptr;
    Super::Deinitialize();
}

void UCampusVehicleEcologySubsystem::SelectVehicle(ECampusVehicleKind Kind)
{
    EnsureImpl();
    State->Vehicle.Kind = static_cast<LanguangCampus::Vehicle::EVehicleKind>(Kind);
}

void UCampusVehicleEcologySubsystem::EnterVehicle()
{
    EnsureImpl();
    State->Vehicle.Enter();
}

FVector UCampusVehicleEcologySubsystem::ExitVehicle()
{
    EnsureImpl();
    double OutX = 0.0, OutY = 0.0;
    State->Vehicle.Exit(OutX, OutY);
    return FVector(static_cast<float>(OutX), static_cast<float>(OutY), static_cast<float>(State->Vehicle.PosZ));
}

void UCampusVehicleEcologySubsystem::TickVehicle(float Throttle, float Brake, float Steer, bool bHandbrake, bool bNitro, float AirPitch, float AirRoll, float DeltaTime)
{
    EnsureImpl();
    State->Vehicle.Tick(Throttle, Brake, Steer, bHandbrake, bNitro, AirPitch, AirRoll, DeltaTime);
    State->Save.PlayerX = State->Vehicle.PosX;
    State->Save.PlayerY = State->Vehicle.PosY;
    State->Save.PlayerZ = State->Vehicle.PosZ;
}

void UCampusVehicleEcologySubsystem::UpdatePoliceDispatch(int32 WantedStars, bool bHasLineOfSight)
{
    EnsureImpl();
    State->Save.Stars = FMath::Clamp(WantedStars, 0, 5);
    State->Dispatch = LanguangCampus::Vehicle::PoliceDispatchPlan::ComputeForWanted(WantedStars, bHasLineOfSight);
}

FString UCampusVehicleEcologySubsystem::ExportCheckpointJson() const
{
    if (!State)
    {
        return TEXT("{}");
    }
    return UTF8_TO_TCHAR(State->Save.SerializeJson().c_str());
}

bool UCampusVehicleEcologySubsystem::RestoreCheckpointJson(const FString& JsonText)
{
    EnsureImpl();
    const std::string Utf8 = TCHAR_TO_UTF8(*JsonText);
    return State->Save.DeserializeJsonWithFallback(Utf8);
}

FCampusVehicleSnapshot UCampusVehicleEcologySubsystem::GetSnapshot() const
{
    FCampusVehicleSnapshot Snap;
    if (!State)
    {
        return Snap;
    }
    Snap.VehicleKind = static_cast<ECampusVehicleKind>(State->Vehicle.Kind);
    Snap.PositionMeters = FVector(
        static_cast<float>(State->Vehicle.PosX),
        static_cast<float>(State->Vehicle.PosY),
        static_cast<float>(State->Vehicle.PosZ));
    Snap.SpeedMs = static_cast<float>(State->Vehicle.SpeedMs);
    Snap.HeadingDeg = static_cast<float>(State->Vehicle.HeadingDeg);
    Snap.BodyRollDeg = State->Vehicle.BodyRollDeg;
    Snap.NitroCharge = State->Vehicle.NitroCharge;
    Snap.bOccupied = State->Vehicle.bOccupied;
    Snap.bHandbraking = State->Vehicle.bHandbraking;
    Snap.bBurnoutActive = State->Vehicle.bBurnoutActive;
    Snap.DispatchedCruisers = State->Dispatch.Cruisers;
    Snap.DispatchedRoadblocks = State->Dispatch.Roadblocks;
    Snap.ActiveRadioStation = State->Save.ActiveRadioStation;
    return Snap;
}
