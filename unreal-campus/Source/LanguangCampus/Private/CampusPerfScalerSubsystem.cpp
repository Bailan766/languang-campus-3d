#include "CampusPerfScalerSubsystem.h"
#include "CampusPerfCore.h"

struct UCampusPerfScalerSubsystem::Impl
{
    LanguangCampus::Perf::DynamicPerfScaler Scaler;
};

void UCampusPerfScalerSubsystem::EnsureImpl()
{
    if (!State)
    {
        State = new Impl();
    }
}

void UCampusPerfScalerSubsystem::Deinitialize()
{
    delete State;
    State = nullptr;
    Super::Deinitialize();
}

void UCampusPerfScalerSubsystem::SetPlatformProfile(ECampusPerfPlatform Platform)
{
    EnsureImpl();
    State->Scaler.SetPlatform(static_cast<LanguangCampus::Perf::EPerfPlatform>(Platform));
}

void UCampusPerfScalerSubsystem::RecordFrameTimeMs(float FrameTimeMs, bool bPsoCompiling)
{
    EnsureImpl();
    State->Scaler.PushFrameTimeMs(FrameTimeMs, bPsoCompiling);
}

FCampusPerfSnapshot UCampusPerfScalerSubsystem::GetSnapshot() const
{
    FCampusPerfSnapshot Out;
    if (!State)
    {
        return Out;
    }
    const auto Snap = State->Scaler.GetSnapshot();
    Out.AvgFps = Snap.AvgFps;
    Out.OnePercentLowFps = Snap.OnePercentLowFps;
    Out.AvgFrameTimeMs = Snap.AvgFrameTimeMs;
    Out.ScreenPercentage = Snap.ScreenPercentage;
    Out.TreeCullDistanceM = Snap.TreeCullDistanceM;
    Out.bPsoWarmupActive = Snap.bPsoWarmupActive;
    return Out;
}
