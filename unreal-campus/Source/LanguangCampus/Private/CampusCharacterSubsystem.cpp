#include "CampusCharacterSubsystem.h"
#include "CampusCharacterCore.h"

struct UCampusCharacterSubsystem::Impl
{
    LanguangCampus::Character::CharacterPhysicsState Physics;
    LanguangCampus::Character::SkySwitchCameraState SkySwitch;
    LanguangCampus::Character::FocalLengthCameraRig FocalRig;
    bool bInInteriorExemption = false;
};

void UCampusCharacterSubsystem::EnsureImpl()
{
    if (!State)
    {
        State = new Impl();
    }
}

void UCampusCharacterSubsystem::Deinitialize()
{
    delete State;
    State = nullptr;
    Super::Deinitialize();
}

void UCampusCharacterSubsystem::TickCharacter(float InputRight, float InputForward, bool bSprint, float ExteriorGroundM, float PixelX, float PixelZ, float DeltaTime)
{
    EnsureImpl();
    const double FloorM = LanguangCampus::Character::CampusInteriorRegistry::ResolveFloorHeightMeters(
        static_cast<double>(PixelX),
        static_cast<double>(PixelZ),
        static_cast<double>(ExteriorGroundM));
    State->bInInteriorExemption = LanguangCampus::Character::CampusInteriorRegistry::ShouldExemptExteriorWallCollision(
        static_cast<double>(PixelX),
        static_cast<double>(PixelZ));
    State->Physics.Tick(static_cast<double>(InputRight), static_cast<double>(InputForward), bSprint, FloorM, static_cast<double>(DeltaTime));
    State->SkySwitch.Tick(DeltaTime);
}

bool UCampusCharacterSubsystem::TryVault(float ObstacleHeightM)
{
    EnsureImpl();
    return State->Physics.TryVault(static_cast<double>(ObstacleHeightM));
}

void UCampusCharacterSubsystem::TriggerSkySwitch(FVector TargetPosMeters, float PeakHeightM)
{
    EnsureImpl();
    State->SkySwitch.BeginSwitch(
        State->Physics.PosX,
        State->Physics.PosY,
        State->Physics.PosZ + 1.7,
        static_cast<double>(TargetPosMeters.X),
        static_cast<double>(TargetPosMeters.Y),
        static_cast<double>(TargetPosMeters.Z) + 1.7,
        static_cast<double>(PeakHeightM));
}

float UCampusCharacterSubsystem::ComputeHorizontalFovDeg(float FocalLengthMm) const
{
    const LanguangCampus::Character::FocalLengthCameraRig Rig;
    return Rig.ComputeHorizontalFovDeg(FocalLengthMm);
}

bool UCampusCharacterSubsystem::IsInteriorCollisionExempt(float PixelX, float PixelZ) const
{
    return LanguangCampus::Character::CampusInteriorRegistry::ShouldExemptExteriorWallCollision(
        static_cast<double>(PixelX),
        static_cast<double>(PixelZ));
}

FCampusCharacterSnapshot UCampusCharacterSubsystem::GetSnapshot() const
{
    FCampusCharacterSnapshot Snap;
    if (!State)
    {
        return Snap;
    }
    Snap.PositionMeters = FVector(
        static_cast<float>(State->Physics.PosX),
        static_cast<float>(State->Physics.PosY),
        static_cast<float>(State->Physics.PosZ));
    Snap.Stamina = State->Physics.Stamina;
    Snap.Health = State->Physics.Health;
    Snap.Stance = static_cast<ECampusLocomotionStance>(State->Physics.Stance);
    Snap.SkySwitchStage = static_cast<ECampusSkySwitchStage>(State->SkySwitch.Stage);
    Snap.SkyCameraPositionMeters = FVector(
        static_cast<float>(State->SkySwitch.CurrentX),
        static_cast<float>(State->SkySwitch.CurrentY),
        static_cast<float>(State->SkySwitch.CurrentZ));
    Snap.bInInteriorExemptionZone = State->bInInteriorExemption;
    return Snap;
}
