#include "CampusWorldProgressionCore.h"
#include "CampusHudRenderCore.h"

#include <cassert>
#include <cmath>
#include <iostream>

using namespace LanguangCampus::Progression;
using namespace LanguangCampus::HudRender;

static void TestBadgesMissionsAndAerialReplay()
{
    CampusWorldProgressionModel World;
    assert(World.GetCollectedBadgeCount() == 0);
    assert(!World.bInfiniteNitroUnlocked);

    // Collect all 20 golden campus badges (including duplicate rejection)
    assert(World.TryCollectBadge(0));
    assert(!World.TryCollectBadge(0));
    for (int I = 1; I < CampusWorldProgressionModel::kBadgeCount; ++I)
    {
        assert(World.TryCollectBadge(I));
    }
    assert(World.GetCollectedBadgeCount() == 20);
    assert(World.bInfiniteNitroUnlocked);
    assert(World.Cash >= 1500 + 20 * 100 + 3000);

    // Mission lifecycle + timer timeout
    World.StartMission(1); // 校园极速大奖赛 (8 checkpoints)
    for (int I = 0; I < 7; ++I)
    {
        assert(!World.AdvanceMissionProgress(1));
    }
    assert(World.AdvanceMissionProgress(1)); // completes on 8th
    assert(World.ActiveMissionId == 0);

    World.StartMission(2); // 60s countdown
    assert(!World.TickMissionTimer(30.0f));
    assert(World.TickMissionTimer(35.0f)); // timed out -> resets safely
    assert(World.ActiveMissionId == 0);

    // 5143-frame aerial replay & split-screen divider
    AerialReplayState Replay;
    Replay.SeekShotStart(10);
    assert(Replay.CurrentFrame > 2000 && Replay.CurrentFrame < 3000);
    Replay.SetPlaying(true);
    Replay.SetPlaybackRate(2.0f);
    Replay.Tick(1.0f, 30.0f);
    assert(Replay.CurrentFrame > 2060);
    Replay.SetSplitScreen(true, 0.72f);
    assert(Replay.bSplitScreenEnabled && std::abs(Replay.SplitRatio - 0.72f) < 1e-4f);

    // Hourly NPC schedules
    assert(ComputeNpcScheduleForHour(7.2f) == ENpcScheduleActivity::MorningAssembly);
    assert(ComputeNpcScheduleForHour(9.0f) == ENpcScheduleActivity::InClassroom);
    assert(ComputeNpcScheduleForHour(13.0f) == ENpcScheduleActivity::BreakCourtyardStroll);
    assert(ComputeNpcScheduleForHour(23.5f) == ENpcScheduleActivity::NightPatrol);
}

static void TestHudRenderMath()
{
    RectBounds MapRect{24.0f, 500.0f, 236.0f, 148.0f};
    const ScreenPoint2D Center = ProjectToMinimapRect(0.0, 0.0, 0.0, 72.0, MapRect);
    assert(std::abs(Center.X - (24.0f + 118.0f)) < 1e-3f);
    assert(std::abs(Center.Y - (500.0f + 74.0f)) < 1e-3f);

    const ScreenPoint2D Clamped = ProjectToMinimapRect(500.0, 500.0, 0.0, 72.0, MapRect);
    assert(Clamped.X <= MapRect.X + MapRect.W + 1e-3f);
    assert(Clamped.Y >= MapRect.Y - 1e-3f);

    // Wanted star colors
    const RgbaColor RedStar = EvaluateWantedStarColor(0, 3, true, 0.0);
    const RgbaColor BlueStar = EvaluateWantedStarColor(0, 3, true, 0.25);
    const RgbaColor GreyStar = EvaluateWantedStarColor(0, 3, false, 0.0);
    assert(RedStar.R > 0.8f && BlueStar.B > 0.8f);
    assert(std::abs(GreyStar.R - GreyStar.B) < 0.1f);

    const auto Cone = BuildPoliceConeVertices(Center, 0.0f, 0.5f, 40.0f, 6);
    assert(Cone.size() == 8);

    const auto Sectors = ComputeRadialSectorCenters({640.0f, 360.0f}, 110.0f, 4);
    assert(Sectors.size() == 4);
    assert(Sectors[0].Y < 360.0f); // North top sector

    RectBounds MinimapOut{}, PhoneOut{};
    ComputeHudPanelRects(1920.0f, 1080.0f, 48.0f, 48.0f, 20.0f, 24.0f, 1.0f, true, MinimapOut, PhoneOut);
    assert(MinimapOut.X >= 48.0f);
    assert(MinimapOut.W > 300.0f);
    assert(PhoneOut.X + PhoneOut.W <= 1920.0f - 48.0f + 1.0f);
}

int main()
{
    TestBadgesMissionsAndAerialReplay();
    TestHudRenderMath();
    std::cout << "CampusWorldAndRenderTests passed" << std::endl;
    return 0;
}
