#pragma once

#include <algorithm>
#include <array>
#include <cmath>
#include <cstdint>
#include <vector>

namespace LanguangCampus::HudRender
{
struct RgbaColor
{
    float R = 1.0f;
    float G = 1.0f;
    float B = 1.0f;
    float A = 1.0f;
};

struct ScreenPoint2D
{
    float X = 0.0f;
    float Y = 0.0f;
};

struct RectBounds
{
    float X = 0.0f;
    float Y = 0.0f;
    float W = 0.0f;
    float H = 0.0f;
};

// Rotated radar transform & rectangle clip test matching GTA V bottom-left minimap
inline ScreenPoint2D ProjectToMinimapRect(
    double WorldDeltaEastM,
    double WorldDeltaNorthM,
    double PlayerHeadingRad,
    double CoverageRadiusM,
    const RectBounds& Box)
{
    const double CosH = std::cos(PlayerHeadingRad);
    const double SinH = std::sin(PlayerHeadingRad);
    const double LocalX = WorldDeltaEastM * CosH - WorldDeltaNorthM * SinH;
    const double LocalY = WorldDeltaEastM * SinH + WorldDeltaNorthM * CosH;
    const double SafeR = std::max(10.0, CoverageRadiusM);

    const float Nx = std::clamp(static_cast<float>(LocalX / SafeR), -1.0f, 1.0f);
    const float Ny = std::clamp(static_cast<float>(LocalY / SafeR), -1.0f, 1.0f);
    return {
        Box.X + (Nx * 0.5f + 0.5f) * Box.W,
        Box.Y + (0.5f - Ny * 0.5f) * Box.H,
    };
}

// Wanted star alternation color: active LoS -> red/blue siren flash; lost LoS -> dim grey/white flash
inline RgbaColor EvaluateWantedStarColor(int StarIndex, int WantedStars, bool bHasLineOfSight, double TimeSec)
{
    if (StarIndex >= WantedStars)
    {
        return {0.25f, 0.28f, 0.34f, 0.45f};
    }
    const bool bPhaseA = (static_cast<int>(std::floor(TimeSec * 4.0)) % 2) == 0;
    if (bHasLineOfSight)
    {
        return bPhaseA ? RgbaColor{0.96f, 0.24f, 0.26f, 1.0f} : RgbaColor{0.24f, 0.56f, 0.98f, 1.0f};
    }
    return bPhaseA ? RgbaColor{0.78f, 0.80f, 0.84f, 0.92f} : RgbaColor{0.42f, 0.45f, 0.50f, 0.55f};
}

// Generate 2D triangle fan vertices for police Line-of-Sight vision cone inside minimap
inline std::vector<ScreenPoint2D> BuildPoliceConeVertices(
    const ScreenPoint2D& OriginPx,
    float ConeHeadingRad,
    float HalfAngleRad,
    float RadiusPx,
    int Segments = 6)
{
    const int Count = std::max(2, Segments);
    std::vector<ScreenPoint2D> Pts;
    Pts.reserve(static_cast<size_t>(Count) + 2);
    Pts.push_back(OriginPx);
    for (int I = 0; I <= Count; ++I)
    {
        const float T = static_cast<float>(I) / static_cast<float>(Count);
        const float Ang = ConeHeadingRad - HalfAngleRad + (2.0f * HalfAngleRad * T);
        Pts.push_back({
            OriginPx.X + std::sin(Ang) * RadiusPx,
            OriginPx.Y - std::cos(Ang) * RadiusPx,
        });
    }
    return Pts;
}

// Compute radial wheel sector label centers for 4-slot / 8-slot wheels
inline std::vector<ScreenPoint2D> ComputeRadialSectorCenters(
    const ScreenPoint2D& CenterPx,
    float RingRadiusPx,
    int SectorCount)
{
    const int N = std::max(1, SectorCount);
    std::vector<ScreenPoint2D> Out;
    Out.reserve(static_cast<size_t>(N));
    constexpr double TwoPi = 6.28318530717958647692;
    for (int I = 0; I < N; ++I)
    {
        const double Ang = (TwoPi * static_cast<double>(I)) / static_cast<double>(N);
        Out.push_back({
            CenterPx.X + static_cast<float>(std::sin(Ang)) * RingRadiusPx,
            CenterPx.Y - static_cast<float>(std::cos(Ang)) * RingRadiusPx,
        });
    }
    return Out;
}

// Compute SafeZone-constrained bottom-left minimap & bottom-right phone panel rectangles
inline void ComputeHudPanelRects(
    float ViewportW,
    float ViewportH,
    float SafeInsetLeft,
    float SafeInsetRight,
    float SafeInsetTop,
    float SafeInsetBottom,
    float HudScale,
    bool bExpandedMinimap,
    RectBounds& OutMinimapRect,
    RectBounds& OutPhoneRect)
{
    const float Scale = std::clamp(HudScale, 0.75f, 1.50f);
    const float MapW = (bExpandedMinimap ? 360.0f : 236.0f) * Scale;
    const float MapH = (bExpandedMinimap ? 226.0f : 148.0f) * Scale;
    OutMinimapRect = {
        SafeInsetLeft + 18.0f,
        std::max(SafeInsetTop + 20.0f, ViewportH - SafeInsetBottom - MapH - 36.0f),
        MapW,
        MapH,
    };

    const float PhoneW = 248.0f * Scale;
    const float PhoneH = 420.0f * Scale;
    OutPhoneRect = {
        std::max(SafeInsetLeft + 20.0f, ViewportW - SafeInsetRight - PhoneW - 22.0f),
        std::max(SafeInsetTop + 40.0f, ViewportH - SafeInsetBottom - PhoneH - 22.0f),
        PhoneW,
        PhoneH,
    };
}
} // namespace LanguangCampus::HudRender
