#pragma once

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <string>
#include <vector>

namespace LanguangCampus::Progression
{
struct BadgeSpec
{
    int Index = 0;
    double PxX = 0.0;
    double PxZ = 0.0;
    const char* ZoneTag = "";
};

struct MissionSpec
{
    int Id = 0;
    const char* Title = "";
    int TargetCount = 1;
    int CashReward = 0;
    float TimeLimitSec = 0.0f;
};

struct AerialReplayState
{
    static constexpr int kTotalPoses = 5143;
    static constexpr int kTotalShots = 21;

    int CurrentFrame = 0;
    float AccumSec = 0.0f;
    float PlaybackRate = 1.0f;
    bool bPlaying = false;
    bool bSplitScreenEnabled = false;
    float SplitRatio = 0.5f; // 0..1 screen divider

    void SetPlaying(bool bInPlaying) { bPlaying = bInPlaying; }

    void SetPlaybackRate(float Rate)
    {
        PlaybackRate = std::clamp(Rate, 0.25f, 4.0f);
    }

    void SeekFrame(int FrameIndex)
    {
        CurrentFrame = std::clamp(FrameIndex, 0, kTotalPoses - 1);
        AccumSec = 0.0f;
    }

    void SeekShotStart(int ShotIndex)
    {
        const int Clamped = std::clamp(ShotIndex, 0, kTotalShots - 1);
        const int FramePerShot = kTotalPoses / kTotalShots;
        SeekFrame(Clamped * FramePerShot);
    }

    void SetSplitScreen(bool bEnabled, float Ratio)
    {
        bSplitScreenEnabled = bEnabled;
        SplitRatio = std::clamp(Ratio, 0.05f, 0.95f);
    }

    void Tick(float DeltaTime, float BaseFps = 30.0f)
    {
        if (!bPlaying || DeltaTime <= 0.0f)
        {
            return;
        }
        AccumSec += DeltaTime * PlaybackRate * BaseFps;
        const int StepFrames = static_cast<int>(std::floor(AccumSec));
        if (StepFrames > 0)
        {
            AccumSec -= static_cast<float>(StepFrames);
            CurrentFrame = (CurrentFrame + StepFrames) % kTotalPoses;
        }
    }
};

enum class ENpcScheduleActivity : int
{
    MorningAssembly = 0,
    InClassroom = 1,
    BreakCourtyardStroll = 2,
    PETrackRun = 3,
    EveningStudy = 4,
    NightPatrol = 5,
};

inline ENpcScheduleActivity ComputeNpcScheduleForHour(float HourOfDay)
{
    const float H = std::fmod(std::max(0.0f, HourOfDay), 24.0f);
    if (H >= 6.8f && H < 8.0f) return ENpcScheduleActivity::MorningAssembly;
    if ((H >= 8.0f && H < 10.0f) || (H >= 14.0f && H < 16.5f)) return ENpcScheduleActivity::InClassroom;
    if (H >= 10.0f && H < 12.0f) return ENpcScheduleActivity::PETrackRun;
    if (H >= 12.0f && H < 14.0f) return ENpcScheduleActivity::BreakCourtyardStroll;
    if (H >= 18.5f && H < 22.0f) return ENpcScheduleActivity::EveningStudy;
    return ENpcScheduleActivity::NightPatrol;
}

class CampusWorldProgressionModel
{
public:
    static constexpr int kBadgeCount = 20;
    static constexpr int kMissionCount = 8;

    static constexpr std::array<BadgeSpec, kBadgeCount> kBadges{{
        {0, 781.5, 660.0, "主楼门厅前"},   {1, 781.5, 770.0, "国旗广场中心"},
        {2, 496.0, 774.5, "西翼101教室"},  {3, 455.0, 650.0, "西教学楼连廊"},
        {4, 1112.0, 650.0, "东教学楼天台"}, {5, 506.0, 356.0, "师生食府前"},
        {6, 488.0, 480.0, "北西林荫道"},   {7, 1040.0, 530.0, "自强楼广场"},
        {8, 1365.0, 815.0, "南区篮球场"},  {9, 1285.0, 815.0, "西侧球架"},
        {10, 1445.0, 815.0, "东侧球架"},   {11, 1182.0, 440.0, "田径场西看台"},
        {12, 1353.0, 228.0, "田径场北弯道"}, {13, 1353.0, 652.0, "田径场南直道"},
        {14, 690.0, 200.0, "北苑银杏林"},  {15, 888.0, 200.0, "宿舍北大道"},
        {16, 1505.0, 1106.0, "东南校门"},  {17, 1140.0, 1106.0, "校前大道"},
        {18, 395.0, 845.0, "西区花园"},    {19, 1165.0, 845.0, "乒羽活动区"},
    }};

    static constexpr std::array<MissionSpec, kMissionCount> kMissions{{
        {0, "自由开放世界", 1, 0, 0.0f},
        {1, "校园极速大奖赛", 8, 1200, 120.0f},
        {2, "南区三分球挑战", 5, 800, 60.0f},
        {3, "全校12地标巡礼", 12, 1500, 0.0f},
        {4, "校园漂移大师", 800, 1000, 90.0f},
        {5, "校园快车快递员", 4, 900, 110.0f},
        {6, "教导主任三星逃脱", 25, 1600, 45.0f},
        {7, "20枚黄金校徽全收集", 20, 3000, 0.0f},
    }};

    static constexpr std::array<std::pair<double, double>, 8> kRaceCheckpointsPx{{
        {781.5, 920.0}, {1060.0, 1085.0}, {1470.0, 1095.0}, {1380.0, 860.0},
        {1360.0, 480.0}, {1050.0, 220.0}, {620.0, 220.0}, {781.5, 845.0},
    }};

    uint32_t CollectedBadgeMask = 0;
    uint32_t CompletedMissionMask = 0;
    int ActiveMissionId = 0;
    int ActiveMissionProgress = 0;
    float ActiveMissionTimerSec = 0.0f;
    bool bInfiniteNitroUnlocked = false;
    int Cash = 1500;
    int Respect = 10;

    bool TryCollectBadge(int BadgeIdx)
    {
        if (BadgeIdx < 0 || BadgeIdx >= kBadgeCount)
        {
            return false;
        }
        const uint32_t Bit = (1u << static_cast<uint32_t>(BadgeIdx));
        if ((CollectedBadgeMask & Bit) != 0)
        {
            return false;
        }
        CollectedBadgeMask |= Bit;
        Cash += 100;
        Respect += 5;
        if (GetCollectedBadgeCount() == kBadgeCount)
        {
            bInfiniteNitroUnlocked = true;
            Cash += kMissions[7].CashReward;
            CompletedMissionMask |= (1u << 7u);
        }
        return true;
    }

    int GetCollectedBadgeCount() const
    {
        int Count = 0;
        for (int I = 0; I < kBadgeCount; ++I)
        {
            if ((CollectedBadgeMask & (1u << static_cast<uint32_t>(I))) != 0)
            {
                ++Count;
            }
        }
        return Count;
    }

    void StartMission(int MissionId)
    {
        ActiveMissionId = std::clamp(MissionId, 0, kMissionCount - 1);
        ActiveMissionProgress = (ActiveMissionId == 7) ? GetCollectedBadgeCount() : 0;
        ActiveMissionTimerSec = kMissions[static_cast<size_t>(ActiveMissionId)].TimeLimitSec;
    }

    bool AdvanceMissionProgress(int Delta = 1)
    {
        if (ActiveMissionId <= 0 || ActiveMissionId >= kMissionCount)
        {
            return false;
        }
        const MissionSpec& Spec = kMissions[static_cast<size_t>(ActiveMissionId)];
        ActiveMissionProgress += std::max(0, Delta);
        if (ActiveMissionProgress >= Spec.TargetCount)
        {
            ActiveMissionProgress = Spec.TargetCount;
            CompletedMissionMask |= (1u << static_cast<uint32_t>(ActiveMissionId));
            Cash += Spec.CashReward;
            Respect += 25;
            ActiveMissionId = 0;
            return true;
        }
        return false;
    }

    bool TickMissionTimer(float DeltaTime)
    {
        if (ActiveMissionId <= 0 || ActiveMissionId >= kMissionCount)
        {
            return false;
        }
        const MissionSpec& Spec = kMissions[static_cast<size_t>(ActiveMissionId)];
        if (Spec.TimeLimitSec <= 0.0f)
        {
            return false;
        }
        ActiveMissionTimerSec = std::max(0.0f, ActiveMissionTimerSec - std::max(0.0f, DeltaTime));
        if (ActiveMissionTimerSec <= 0.0f)
        {
            // Timed out -> reset active mission safely
            ActiveMissionId = 0;
            ActiveMissionProgress = 0;
            return true; // timed out
        }
        return false;
    }
};
} // namespace LanguangCampus::Progression
