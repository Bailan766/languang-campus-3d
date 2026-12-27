#include "CampusWorldProgressionSubsystem.h"
#include "CampusWorldProgressionCore.h"

struct UCampusWorldProgressionSubsystem::Impl
{
    LanguangCampus::Progression::CampusWorldProgressionModel World;
    LanguangCampus::Progression::AerialReplayState Replay;
};

void UCampusWorldProgressionSubsystem::EnsureImpl()
{
    if (!State)
    {
        State = new Impl();
    }
}

void UCampusWorldProgressionSubsystem::Deinitialize()
{
    delete State;
    State = nullptr;
    Super::Deinitialize();
}

bool UCampusWorldProgressionSubsystem::TryCollectBadge(int32 BadgeIndex)
{
    EnsureImpl();
    return State->World.TryCollectBadge(BadgeIndex);
}

void UCampusWorldProgressionSubsystem::StartMission(int32 MissionId)
{
    EnsureImpl();
    State->World.StartMission(MissionId);
}

bool UCampusWorldProgressionSubsystem::AdvanceMissionProgress(int32 Delta)
{
    EnsureImpl();
    return State->World.AdvanceMissionProgress(Delta);
}

void UCampusWorldProgressionSubsystem::SetAerialReplayPlaying(bool bPlaying, float Rate)
{
    EnsureImpl();
    State->Replay.SetPlaybackRate(Rate);
    State->Replay.SetPlaying(bPlaying);
}

void UCampusWorldProgressionSubsystem::SeekAerialShot(int32 ShotIndex)
{
    EnsureImpl();
    State->Replay.SeekShotStart(ShotIndex);
}

void UCampusWorldProgressionSubsystem::SetSplitScreenCompare(bool bEnabled, float SplitRatio)
{
    EnsureImpl();
    State->Replay.SetSplitScreen(bEnabled, SplitRatio);
}

void UCampusWorldProgressionSubsystem::TickProgression(float DeltaTime)
{
    EnsureImpl();
    State->World.TickMissionTimer(DeltaTime);
    State->Replay.Tick(DeltaTime);
}

ECampusNpcScheduleActivity UCampusWorldProgressionSubsystem::GetNpcScheduleForHour(float HourOfDay) const
{
    return static_cast<ECampusNpcScheduleActivity>(LanguangCampus::Progression::ComputeNpcScheduleForHour(HourOfDay));
}

FCampusProgressionSnapshot UCampusWorldProgressionSubsystem::GetSnapshot() const
{
    FCampusProgressionSnapshot Snap;
    if (!State)
    {
        return Snap;
    }
    Snap.CollectedBadges = State->World.GetCollectedBadgeCount();
    Snap.bInfiniteNitroUnlocked = State->World.bInfiniteNitroUnlocked;
    Snap.ActiveMissionId = State->World.ActiveMissionId;
    Snap.ActiveMissionProgress = State->World.ActiveMissionProgress;
    Snap.ActiveMissionTimerSec = State->World.ActiveMissionTimerSec;
    Snap.Cash = State->World.Cash;
    Snap.Respect = State->World.Respect;
    Snap.AerialReplayFrame = State->Replay.CurrentFrame;
    Snap.bSplitScreenEnabled = State->Replay.bSplitScreenEnabled;
    Snap.SplitRatio = State->Replay.SplitRatio;
    return Snap;
}
