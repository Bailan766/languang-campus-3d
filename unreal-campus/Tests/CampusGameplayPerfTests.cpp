#include "CampusCharacterCore.h"
#include "CampusVehicleCore.h"
#include "CampusPerfCore.h"

#include <cassert>
#include <cmath>
#include <iostream>
#include <vector>

using namespace LanguangCampus::Character;
using namespace LanguangCampus::Vehicle;
using namespace LanguangCampus::Perf;

static void TestCharacterLocomotionAndRagdoll()
{
    CharacterPhysicsState Phys;
    // Sprint drains stamina and accelerates toward max sprint speed
    for (int I = 0; I < 30; ++I)
    {
        Phys.Tick(0.0, 1.0, true, 0.0, 0.05);
    }
    assert(Phys.Stamina < 100.0f);
    assert(Phys.VelY > 6.5);
    assert(Phys.Stance == ELocomotionStance::Sprint);

    // Restoring idle regenerates stamina
    for (int I = 0; I < 60; ++I)
    {
        Phys.Tick(0.0, 0.0, false, 0.0, 0.05);
    }
    assert(Phys.Stamina > 90.0f);
    assert(Phys.Stance == ELocomotionStance::Idle);

    // Vaulting obstacle within [0.45m, 1.35m] succeeds
    assert(Phys.TryVault(0.95));
    assert(Phys.Stance == ELocomotionStance::Vaulting);
    for (int I = 0; I < 10; ++I)
    {
        Phys.Tick(0.0, 0.5, false, 0.95, 0.05);
    }
    assert(Phys.Stance != ELocomotionStance::Vaulting);
    assert(Phys.PosZ >= 0.94);

    // Tall obstacle rejected
    assert(!Phys.TryVault(2.2));

    // High-speed vertical impact triggers ragdoll and fall damage
    Phys.PosZ = 6.0;
    Phys.VelZ = -14.0;
    Phys.bGrounded = false;
    for (int I = 0; I < 20 && Phys.Stance != ELocomotionStance::Ragdoll; ++I)
    {
        Phys.Tick(0.0, 0.0, false, 0.0, 0.05);
    }
    assert(Phys.Stance == ELocomotionStance::Ragdoll);
    assert(Phys.Health < 100.0f);
}

static void TestSkySwitchAndInteriorsAndFocalRig()
{
    SkySwitchCameraState Sky;
    Sky.BeginSwitch(0.0, 0.0, 1.7, 120.0, -80.0, 1.16, 110.0);
    assert(Sky.Stage == ESkySwitchStage::Ascend);

    bool SawPan = false;
    bool SawDescend = false;
    for (int I = 0; I < 80; ++I)
    {
        Sky.Tick(0.04f);
        if (Sky.Stage == ESkySwitchStage::Pan) SawPan = true;
        if (Sky.Stage == ESkySwitchStage::Descend) SawDescend = true;
    }
    assert(SawPan);
    assert(SawDescend);
    assert(Sky.Stage == ESkySwitchStage::Inactive);
    assert(std::abs(Sky.CurrentX - 120.0) < 1e-4);
    assert(std::abs(Sky.CurrentZ - 1.16) < 1e-4);

    // Interior floor heights & door collision exemption boundaries
    assert(std::abs(CampusInteriorRegistry::ResolveFloorHeightMeters(781.5, 650.0, 0.0) - 1.16) < 1e-6);
    assert(std::abs(CampusInteriorRegistry::ResolveFloorHeightMeters(495.0, 774.5, 0.0) - 0.085) < 1e-6);
    assert(std::abs(CampusInteriorRegistry::ResolveFloorHeightMeters(200.0, 200.0, 0.25) - 0.25) < 1e-6);
    assert(CampusInteriorRegistry::ShouldExemptExteriorWallCollision(781.5, 655.7)); // Door_MainLobby
    assert(CampusInteriorRegistry::ShouldExemptExteriorWallCollision(503.0, 786.1)); // Door_Classroom1
    assert(!CampusInteriorRegistry::ShouldExemptExteriorWallCollision(100.0, 100.0));

    FocalLengthCameraRig Rig;
    const float WideFov = Rig.ComputeHorizontalFovDeg(18.0f);
    const float TeleFov = Rig.ComputeHorizontalFovDeg(135.0f);
    assert(WideFov > 85.0f && WideFov < 95.0f);
    assert(TeleFov > 13.0f && TeleFov < 18.0f);
    assert(std::abs(Rig.ComputeHorizontalFovDeg(10.0f) - WideFov) < 1e-4f);
}

static void TestVehiclesPoliceAndMissionSave()
{
    VehicleDynamicsState Veh;
    Veh.Kind = EVehicleKind::SuperGT;
    Veh.Enter();
    assert(Veh.bOccupied);

    // Burnout check
    Veh.Tick(1.0f, 1.0f, 0.5f, false, false, 0.0f, 0.0f, 0.05f);
    assert(Veh.bBurnoutActive);

    // Nitro acceleration check
    const float NitroBefore = Veh.NitroCharge;
    for (int I = 0; I < 20; ++I)
    {
        Veh.Tick(1.0f, 0.0f, 0.4f, false, true, 0.0f, 0.0f, 0.05f);
    }
    assert(Veh.NitroCharge < NitroBefore);
    assert(Veh.SpeedMs > 12.0);
    assert(std::abs(Veh.BodyRollDeg) > 0.1f);

    // Handbrake drift check
    Veh.Tick(0.4f, 0.0f, 1.0f, true, false, 0.0f, 0.0f, 0.05f);
    assert(Veh.bHandbraking);

    // Mid-air pitch/roll control
    Veh.bGrounded = false;
    Veh.Tick(0.0f, 0.0f, 0.0f, false, false, 1.0f, -1.0f, 0.1f);
    assert(Veh.AirbornePitchDeg > 0.0f && Veh.AirborneRollDeg < 0.0f);
    Veh.bGrounded = true;

    double ExitX = 0.0, ExitY = 0.0;
    Veh.Exit(ExitX, ExitY);
    assert(!Veh.bOccupied);
    assert(std::hypot(ExitX - Veh.PosX, ExitY - Veh.PosY) > 1.5);

    // Police dispatch scaling
    const PoliceDispatchPlan P3LoS = PoliceDispatchPlan::ComputeForWanted(3, true);
    const PoliceDispatchPlan P3Lost = PoliceDispatchPlan::ComputeForWanted(3, false);
    assert(P3LoS.Cruisers == 3 && P3LoS.Roadblocks == 1 && !P3LoS.bSearchConeActive);
    assert(P3Lost.bSearchConeActive);

    // Mission save & corruption fallback
    MissionSaveState Save;
    Save.ActiveMission = EMissionKind::CampusPhotography;
    Save.StageIndex = 2;
    Save.Stars = 3;
    Save.Cash = 2750;
    Save.ActiveRadioStation = 4;
    const std::string Json = Save.SerializeJson();

    MissionSaveState Restored;
    assert(Restored.DeserializeJsonWithFallback(Json));
    assert(Restored.ActiveMission == EMissionKind::CampusPhotography);
    assert(Restored.StageIndex == 2 && Restored.Cash == 2750 && Restored.ActiveRadioStation == 4);

    assert(!Restored.DeserializeJsonWithFallback("{broken_json"));
    assert(Restored.ActiveMission == EMissionKind::DormToClassroom);
}

static void TestPerfScalerAndTreeCulling()
{
    DynamicPerfScaler PcScaler(EPerfPlatform::PcDesktop);
    for (int I = 0; I < 84; ++I)
    {
        PcScaler.PushFrameTimeMs(I == 40 ? 28.0f : 12.0f, false);
    }
    const PerfMetricsSnapshot PcSnap = PcScaler.GetSnapshot();
    assert(PcSnap.AvgFps >= 60.0f);
    assert(PcSnap.OnePercentLowFps < PcSnap.AvgFps);
    assert(PcSnap.ScreenPercentage >= 72.0f && PcSnap.ScreenPercentage <= 100.0f);

    DynamicPerfScaler MobileScaler(EPerfPlatform::AndroidMobile);
    for (int I = 0; I < 60; ++I)
    {
        MobileScaler.PushFrameTimeMs(32.0f, true);
    }
    const PerfMetricsSnapshot MobSnap = MobileScaler.GetSnapshot();
    assert(MobSnap.ScreenPercentage >= 70.0f && MobSnap.ScreenPercentage <= 95.0f);
    assert(std::abs(MobSnap.TreeCullDistanceM - 275.0f) < 1e-4f);
    assert(MobSnap.bPsoWarmupActive);

    std::vector<TreePoint2D> Trees{
        {10.0, 0.0},
        {274.0, 0.0},
        {276.0, 0.0},
        {-200.0, 150.0}, // dist = 250 <= 275
    };
    const std::vector<size_t> Visible = FilterVisibleTrees(Trees, 0.0, 0.0, 275.0);
    assert(Visible.size() == 3);
    assert(Visible[0] == 0 && Visible[1] == 1 && Visible[2] == 3);
}

int main()
{
    TestCharacterLocomotionAndRagdoll();
    TestSkySwitchAndInteriorsAndFocalRig();
    TestVehiclesPoliceAndMissionSave();
    TestPerfScalerAndTreeCulling();
    std::cout << "CampusGameplayPerfTests passed" << std::endl;
    return 0;
}
