#pragma once

#include <algorithm>
#include <cmath>
#include <string>

namespace LanguangCampus::Character
{
enum class ELocomotionStance : int
{
    Idle = 0,
    Walk = 1,
    Sprint = 2,
    Vaulting = 3,
    Airborne = 4,
    Ragdoll = 5,
};

enum class ESkySwitchStage : int
{
    Inactive = 0,
    Ascend = 1,
    Pan = 2,
    Descend = 3,
};

struct CharacterPhysicsState
{
    double PosX = 0.0;
    double PosY = 0.0;
    double PosZ = 0.0; // meters up
    double VelX = 0.0;
    double VelY = 0.0;
    double VelZ = 0.0;
    float Stamina = 100.0f;
    float Health = 100.0f;
    float RagdollTimerSec = 0.0f;
    float VaultTimerSec = 0.0f;
    float VaultStartZ = 0.0f;
    float VaultTargetZ = 0.0f;
    bool bGrounded = true;
    ELocomotionStance Stance = ELocomotionStance::Idle;

    static constexpr double kMaxWalkSpeed = 4.6;
    static constexpr double kMaxSprintSpeed = 8.4;
    static constexpr double kGravity = 19.6;
    static constexpr double kRagdollImpactSpeed = 11.5;

    bool TryVault(double ObstacleHeightM)
    {
        if (!bGrounded || Stance == ELocomotionStance::Ragdoll || Stance == ELocomotionStance::Vaulting)
        {
            return false;
        }
        if (ObstacleHeightM < 0.45 || ObstacleHeightM > 1.35 || Stamina < 12.0f)
        {
            return false;
        }
        Stamina = std::max(0.0f, Stamina - 12.0f);
        Stance = ELocomotionStance::Vaulting;
        VaultTimerSec = 0.42f;
        VaultStartZ = static_cast<float>(PosZ);
        VaultTargetZ = static_cast<float>(PosZ + ObstacleHeightM);
        return true;
    }

    void Tick(double InputRight, double InputForward, bool bWantsSprint, double GroundZ, double DeltaTime)
    {
        const double Dt = std::clamp(DeltaTime, 0.0, 0.1);
        if (Dt <= 0.0)
        {
            return;
        }

        if (Stance == ELocomotionStance::Ragdoll)
        {
            RagdollTimerSec = std::max(0.0f, RagdollTimerSec - static_cast<float>(Dt));
            VelX *= std::max(0.0, 1.0 - 3.5 * Dt);
            VelY *= std::max(0.0, 1.0 - 3.5 * Dt);
            PosX += VelX * Dt;
            PosY += VelY * Dt;
            if (PosZ > GroundZ)
            {
                VelZ -= kGravity * Dt;
                PosZ = std::max(GroundZ, PosZ + VelZ * Dt);
                if (PosZ <= GroundZ)
                {
                    VelZ = 0.0;
                    bGrounded = true;
                }
            }
            if (RagdollTimerSec <= 0.0f && bGrounded && Health > 0.0f)
            {
                Stance = ELocomotionStance::Idle;
            }
            return;
        }

        if (Stance == ELocomotionStance::Vaulting)
        {
            VaultTimerSec = std::max(0.0f, VaultTimerSec - static_cast<float>(Dt));
            const float Alpha = 1.0f - (VaultTimerSec / 0.42f);
            PosZ = VaultStartZ + (VaultTargetZ - VaultStartZ) * std::clamp(Alpha, 0.0f, 1.0f);
            PosX += InputRight * 3.2 * Dt;
            PosY += InputForward * 3.2 * Dt;
            if (VaultTimerSec <= 0.0f)
            {
                Stance = ELocomotionStance::Idle;
                bGrounded = true;
            }
            return;
        }

        const double Mag = std::hypot(InputRight, InputForward);
        const double NormX = Mag > 1e-5 ? InputRight / std::max(1.0, Mag) : 0.0;
        const double NormY = Mag > 1e-5 ? InputForward / std::max(1.0, Mag) : 0.0;

        const bool bCanSprint = bWantsSprint && Mag > 0.15 && Stamina > 2.0f && bGrounded;
        const double TargetSpeed = bCanSprint ? kMaxSprintSpeed : (Mag > 0.05 ? kMaxWalkSpeed * std::min(1.0, Mag) : 0.0);
        const double TargetVx = NormX * TargetSpeed;
        const double TargetVy = NormY * TargetSpeed;

        // Smooth acceleration & momentum decay
        const double Smoothing = (TargetSpeed > 0.1) ? 10.5 : 13.0;
        const double Blend = 1.0 - std::exp(-Smoothing * Dt);
        VelX += (TargetVx - VelX) * Blend;
        VelY += (TargetVy - VelY) * Blend;

        if (bCanSprint)
        {
            Stamina = std::max(0.0f, Stamina - static_cast<float>(18.0 * Dt));
        }
        else if (bGrounded)
        {
            Stamina = std::min(100.0f, Stamina + static_cast<float>(14.0 * Dt));
        }

        PosX += VelX * Dt;
        PosY += VelY * Dt;

        if (PosZ > GroundZ + 0.02 || VelZ > 0.0)
        {
            bGrounded = false;
            VelZ -= kGravity * Dt;
            PosZ += VelZ * Dt;
            if (PosZ <= GroundZ)
            {
                const double ImpactSpeed = -VelZ;
                PosZ = GroundZ;
                VelZ = 0.0;
                bGrounded = true;
                if (ImpactSpeed >= kRagdollImpactSpeed)
                {
                    const float Damage = static_cast<float>((ImpactSpeed - kRagdollImpactSpeed) * 7.5 + 12.0);
                    Health = std::max(0.0f, Health - Damage);
                    Stance = ELocomotionStance::Ragdoll;
                    RagdollTimerSec = 1.35f;
                    return;
                }
            }
        }
        else
        {
            PosZ = GroundZ;
            VelZ = 0.0;
            bGrounded = true;
        }

        if (!bGrounded)
        {
            Stance = ELocomotionStance::Airborne;
        }
        else
        {
            const double HorizSpeed = std::hypot(VelX, VelY);
            if (HorizSpeed > 5.8)
            {
                Stance = ELocomotionStance::Sprint;
            }
            else if (HorizSpeed > 0.35)
            {
                Stance = ELocomotionStance::Walk;
            }
            else
            {
                Stance = ELocomotionStance::Idle;
            }
        }
    }
};

struct SkySwitchCameraState
{
    ESkySwitchStage Stage = ESkySwitchStage::Inactive;
    float ElapsedSec = 0.0f;
    float StageDurationSec = 0.45f;
    double FromX = 0.0;
    double FromY = 0.0;
    double FromZ = 1.7;
    double ToX = 0.0;
    double ToY = 0.0;
    double ToZ = 1.7;
    double PeakHeightM = 110.0;
    double CurrentX = 0.0;
    double CurrentY = 0.0;
    double CurrentZ = 1.7;

    void BeginSwitch(double InFromX, double InFromY, double InFromZ, double InToX, double InToY, double InToZ, double PeakHeight = 110.0)
    {
        FromX = InFromX;
        FromY = InFromY;
        FromZ = InFromZ;
        ToX = InToX;
        ToY = InToY;
        ToZ = InToZ;
        PeakHeightM = std::max(25.0, PeakHeight);
        CurrentX = FromX;
        CurrentY = FromY;
        CurrentZ = FromZ;
        ElapsedSec = 0.0f;
        Stage = ESkySwitchStage::Ascend;
    }

    static double SmoothStep(double T)
    {
        const double C = std::clamp(T, 0.0, 1.0);
        return C * C * (3.0 - 2.0 * C);
    }

    bool Tick(float DeltaTime)
    {
        if (Stage == ESkySwitchStage::Inactive)
        {
            return false;
        }
        ElapsedSec += std::max(0.0f, DeltaTime);
        const float PanDur = StageDurationSec * 1.2f;
        if (Stage == ESkySwitchStage::Ascend)
        {
            const double A = SmoothStep(ElapsedSec / StageDurationSec);
            CurrentX = FromX;
            CurrentY = FromY;
            CurrentZ = FromZ + (PeakHeightM - FromZ) * A;
            if (ElapsedSec >= StageDurationSec)
            {
                ElapsedSec = 0.0f;
                Stage = ESkySwitchStage::Pan;
            }
        }
        else if (Stage == ESkySwitchStage::Pan)
        {
            const double A = SmoothStep(ElapsedSec / PanDur);
            CurrentX = FromX + (ToX - FromX) * A;
            CurrentY = FromY + (ToY - FromY) * A;
            CurrentZ = PeakHeightM + std::sin(A * 3.14159265358979323846) * 8.0;
            if (ElapsedSec >= PanDur)
            {
                ElapsedSec = 0.0f;
                Stage = ESkySwitchStage::Descend;
            }
        }
        else if (Stage == ESkySwitchStage::Descend)
        {
            const double A = SmoothStep(ElapsedSec / StageDurationSec);
            CurrentX = ToX;
            CurrentY = ToY;
            CurrentZ = PeakHeightM + (ToZ - PeakHeightM) * A;
            if (ElapsedSec >= StageDurationSec)
            {
                ElapsedSec = 0.0f;
                Stage = ESkySwitchStage::Inactive;
                CurrentX = ToX;
                CurrentY = ToY;
                CurrentZ = ToZ;
                return false;
            }
        }
        return true;
    }
};

struct InteriorZoneSpec
{
    const char* Name = "";
    double MinPxX = 0.0;
    double MaxPxX = 0.0;
    double MinPxZ = 0.0;
    double MaxPxZ = 0.0;
    double FloorHeightM = 0.0;
    double DoorPxX = 0.0;
    double DoorPxZ = 0.0;
    double DoorTriggerRadiusPx = 8.0;
};

class CampusInteriorRegistry
{
public:
    static constexpr InteriorZoneSpec kMainLobby{
        "MainLobby", 763.5, 799.5, 637.5, 661.5, 1.16, 781.5, 655.7, 9.0
    };
    static constexpr InteriorZoneSpec kClassroom101{
        "Classroom101", 479.5, 512.5, 759.5, 790.0, 0.085, 503.0, 786.1, 8.5
    };

    static bool IsInsideZone(const InteriorZoneSpec& Zone, double PxX, double PxZ)
    {
        return PxX >= Zone.MinPxX && PxX <= Zone.MaxPxX && PxZ >= Zone.MinPxZ && PxZ <= Zone.MaxPxZ;
    }

    static bool IsNearDoorExemption(const InteriorZoneSpec& Zone, double PxX, double PxZ)
    {
        return std::hypot(PxX - Zone.DoorPxX, PxZ - Zone.DoorPxZ) <= Zone.DoorTriggerRadiusPx;
    }

    static bool ShouldExemptExteriorWallCollision(double PxX, double PxZ)
    {
        return IsInsideZone(kMainLobby, PxX, PxZ) ||
               IsInsideZone(kClassroom101, PxX, PxZ) ||
               IsNearDoorExemption(kMainLobby, PxX, PxZ) ||
               IsNearDoorExemption(kClassroom101, PxX, PxZ);
    }

    static double ResolveFloorHeightMeters(double PxX, double PxZ, double ExteriorGroundM)
    {
        if (IsInsideZone(kMainLobby, PxX, PxZ))
        {
            return kMainLobby.FloorHeightM;
        }
        if (IsInsideZone(kClassroom101, PxX, PxZ))
        {
            return kClassroom101.FloorHeightM;
        }
        return ExteriorGroundM;
    }
};

class FocalLengthCameraRig
{
public:
    // Full-frame 36mm x 24mm sensor standard focal length bounds
    static constexpr float kMinFocalMm = 18.0f;
    static constexpr float kMaxFocalMm = 135.0f;

    float ClampFocalMm(float FocalMm) const
    {
        return std::clamp(FocalMm, kMinFocalMm, kMaxFocalMm);
    }

    float ComputeHorizontalFovDeg(float FocalMm) const
    {
        const float Clamped = ClampFocalMm(FocalMm);
        const double Rad = 2.0 * std::atan(36.0 / (2.0 * static_cast<double>(Clamped)));
        return static_cast<float>(Rad * 180.0 / 3.14159265358979323846);
    }

    float ComputeVerticalFovDeg(float FocalMm) const
    {
        const float Clamped = ClampFocalMm(FocalMm);
        const double Rad = 2.0 * std::atan(24.0 / (2.0 * static_cast<double>(Clamped)));
        return static_cast<float>(Rad * 180.0 / 3.14159265358979323846);
    }
};
} // namespace LanguangCampus::Character
