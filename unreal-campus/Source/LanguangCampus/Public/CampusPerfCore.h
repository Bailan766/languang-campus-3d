#pragma once

#include <algorithm>
#include <array>
#include <cmath>
#include <vector>

namespace LanguangCampus::Perf
{
enum class EPerfPlatform : int
{
    PcDesktop = 0,
    AndroidMobile = 1,
};

struct PerfMetricsSnapshot
{
    float AvgFps = 60.0f;
    float OnePercentLowFps = 60.0f;
    float AvgFrameTimeMs = 16.666f;
    float ScreenPercentage = 100.0f;
    float TreeCullDistanceM = 450.0f;
    bool bPsoWarmupActive = false;
};

class DynamicPerfScaler
{
public:
    static constexpr size_t kWindowSamples = 84; // ~1.4s at 60Hz

    explicit DynamicPerfScaler(EPerfPlatform InPlatform = EPerfPlatform::PcDesktop)
        : Platform(InPlatform)
    {
        SamplesMs.fill(16.666f);
        CurrentScalePct = (Platform == EPerfPlatform::AndroidMobile) ? 85.0f : 100.0f;
    }

    void SetPlatform(EPerfPlatform InPlatform)
    {
        Platform = InPlatform;
        const float MinPct = GetMinScalePct();
        const float MaxPct = GetMaxScalePct();
        CurrentScalePct = std::clamp(CurrentScalePct, MinPct, MaxPct);
    }

    float GetMinScalePct() const
    {
        return (Platform == EPerfPlatform::AndroidMobile) ? 70.0f : 72.0f;
    }

    float GetMaxScalePct() const
    {
        return (Platform == EPerfPlatform::AndroidMobile) ? 95.0f : 100.0f;
    }

    float GetTargetFps() const
    {
        return (Platform == EPerfPlatform::AndroidMobile) ? 45.0f : 60.0f;
    }

    float GetTreeCullDistanceM() const
    {
        return (Platform == EPerfPlatform::AndroidMobile) ? 275.0f : 450.0f;
    }

    void PushFrameTimeMs(float FrameTimeMs, bool bPsoCompiling = false)
    {
        const float SafeMs = std::clamp(FrameTimeMs, 1.0f, 250.0f);
        SamplesMs[WriteIdx] = SafeMs;
        WriteIdx = (WriteIdx + 1) % kWindowSamples;
        SampleCount = std::min(SampleCount + 1, kWindowSamples);
        bPsoWarmup = bPsoCompiling;

        if (SampleCount >= 20)
        {
            const float AvgMs = ComputeAverageMs();
            const float TargetMs = 1000.0f / GetTargetFps();
            if (AvgMs > TargetMs * 1.08f)
            {
                CurrentScalePct = std::max(GetMinScalePct(), CurrentScalePct - 2.5f);
            }
            else if (AvgMs < TargetMs * 0.88f)
            {
                CurrentScalePct = std::min(GetMaxScalePct(), CurrentScalePct + 1.5f);
            }
        }
    }

    PerfMetricsSnapshot GetSnapshot() const
    {
        PerfMetricsSnapshot Snap{};
        Snap.AvgFrameTimeMs = ComputeAverageMs();
        Snap.AvgFps = Snap.AvgFrameTimeMs > 0.01f ? (1000.0f / Snap.AvgFrameTimeMs) : 0.0f;

        std::vector<float> Sorted;
        const size_t Count = std::max<size_t>(1, SampleCount);
        Sorted.reserve(Count);
        for (size_t I = 0; I < Count; ++I)
        {
            Sorted.push_back(SamplesMs[I]);
        }
        std::sort(Sorted.begin(), Sorted.end()); // ascending ms -> tail is slowest 1%
        const size_t LowIdx = std::min(
            Sorted.size() - 1,
            static_cast<size_t>(std::max(1.0, std::ceil(0.99 * static_cast<double>(Sorted.size())))) - 1);
        const float LowMs = Sorted[LowIdx];
        Snap.OnePercentLowFps = LowMs > 0.01f ? (1000.0f / LowMs) : 0.0f;
        Snap.ScreenPercentage = CurrentScalePct;
        Snap.TreeCullDistanceM = GetTreeCullDistanceM();
        Snap.bPsoWarmupActive = bPsoWarmup;
        return Snap;
    }

private:
    float ComputeAverageMs() const
    {
        const size_t Count = std::max<size_t>(1, SampleCount);
        double Sum = 0.0;
        for (size_t I = 0; I < Count; ++I)
        {
            Sum += SamplesMs[I];
        }
        return static_cast<float>(Sum / static_cast<double>(Count));
    }

    EPerfPlatform Platform = EPerfPlatform::PcDesktop;
    std::array<float, kWindowSamples> SamplesMs{};
    size_t WriteIdx = 0;
    size_t SampleCount = 0;
    float CurrentScalePct = 100.0f;
    bool bPsoWarmup = false;
};

struct TreePoint2D
{
    double WorldX = 0.0;
    double WorldZ = 0.0;
};

inline std::vector<size_t> FilterVisibleTrees(
    const std::vector<TreePoint2D>& Trees,
    double CamX,
    double CamZ,
    double MaxDistM)
{
    const double MaxDistSq = MaxDistM * MaxDistM;
    std::vector<size_t> Indices;
    Indices.reserve(Trees.size() / 2);
    for (size_t I = 0; I < Trees.size(); ++I)
    {
        const double Dx = Trees[I].WorldX - CamX;
        const double Dz = Trees[I].WorldZ - CamZ;
        if (Dx * Dx + Dz * Dz <= MaxDistSq)
        {
            Indices.push_back(I);
        }
    }
    return Indices;
}
} // namespace LanguangCampus::Perf
