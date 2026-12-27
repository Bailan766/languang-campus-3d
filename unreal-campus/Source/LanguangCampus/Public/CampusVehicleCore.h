#pragma once

#include <algorithm>
#include <array>
#include <cmath>
#include <sstream>
#include <string>

namespace LanguangCampus::Vehicle
{
enum class EVehicleKind : int
{
    SuperGT = 0,
    MuscleCar = 1,
    PoliceCruiser = 2,
    SchoolBus = 3,
    EScooter = 4,
    RoadRacer = 5,
    Infernus = 6,
    Cheetah = 7,
};

struct VehicleTuning
{
    EVehicleKind Kind = EVehicleKind::SuperGT;
    const char* DisplayName = "";
    float MaxSpeedMs = 36.0f;
    float AccelMs2 = 13.0f;
    float DriftLateralGrip = 0.42f;
    float NormalLateralGrip = 0.88f;
    float SuspensionStiffness = 1.0f;
    float MassKg = 1480.0f;
    bool bHasNitro = true;
};

struct VehicleDynamicsState
{
    EVehicleKind Kind = EVehicleKind::SuperGT;
    double PosX = 0.0;
    double PosY = 0.0;
    double PosZ = 0.0;
    double HeadingDeg = 0.0;
    double SpeedMs = 0.0;
    double LateralSlipMs = 0.0;
    float BodyRollDeg = 0.0f;
    float BodyPitchDeg = 0.0f;
    float AirbornePitchDeg = 0.0f;
    float AirborneRollDeg = 0.0f;
    float NitroCharge = 1.0f;
    bool bOccupied = false;
    bool bHandbraking = false;
    bool bBurnoutActive = false;
    bool bNitroActive = false;
    bool bGrounded = true;

    static constexpr std::array<VehicleTuning, 8> kCatalog{{
        {EVehicleKind::SuperGT, "SuperGT", 44.0f, 15.5f, 0.40f, 0.90f, 1.15f, 1380.0f, true},
        {EVehicleKind::MuscleCar, "MuscleCar", 39.0f, 14.5f, 0.34f, 0.84f, 0.92f, 1620.0f, true},
        {EVehicleKind::PoliceCruiser, "PoliceCruiser", 40.0f, 13.8f, 0.45f, 0.91f, 1.08f, 1740.0f, false},
        {EVehicleKind::SchoolBus, "SchoolBus", 25.0f, 6.2f, 0.62f, 0.86f, 0.78f, 8400.0f, false},
        {EVehicleKind::EScooter, "EScooter", 16.0f, 8.8f, 0.55f, 0.94f, 1.25f, 75.0f, false},
        {EVehicleKind::RoadRacer, "RoadRacer", 38.0f, 12.2f, 0.48f, 0.93f, 1.20f, 190.0f, false},
        {EVehicleKind::Infernus, "Infernus", 48.0f, 17.5f, 0.38f, 0.89f, 1.22f, 1320.0f, true},
        {EVehicleKind::Cheetah, "Cheetah", 46.5f, 16.8f, 0.41f, 0.92f, 1.18f, 1350.0f, true},
    }};

    static const VehicleTuning& GetTuning(EVehicleKind Kind)
    {
        const int Idx = std::clamp(static_cast<int>(Kind), 0, 7);
        return kCatalog[static_cast<size_t>(Idx)];
    }

    void Enter() { bOccupied = true; }

    void Exit(double& OutPlayerX, double& OutPlayerY)
    {
        bOccupied = false;
        bHandbraking = false;
        bBurnoutActive = false;
        bNitroActive = false;
        const double Rad = (HeadingDeg - 90.0) * 3.14159265358979323846 / 180.0;
        OutPlayerX = PosX + std::cos(Rad) * 2.1;
        OutPlayerY = PosY + std::sin(Rad) * 2.1;
    }

    void Tick(float Throttle, float Brake, float Steer, bool bHandbrake, bool bWantsNitro, float AirPitchCmd, float AirRollCmd, float DeltaTime)
    {
        const float Dt = std::clamp(DeltaTime, 0.0f, 0.1f);
        if (Dt <= 0.0f)
        {
            return;
        }
        const VehicleTuning& Tuning = GetTuning(Kind);

        bHandbraking = bOccupied && bHandbrake;
        bBurnoutActive = bOccupied && bGrounded && Throttle > 0.7f && (Brake > 0.6f || bHandbrake) && std::abs(SpeedMs) < 2.2;
        bNitroActive = bOccupied && Tuning.bHasNitro && bWantsNitro && NitroCharge > 0.02f && Throttle > 0.2f;

        if (bNitroActive)
        {
            NitroCharge = std::max(0.0f, NitroCharge - 0.28f * Dt);
        }
        else
        {
            NitroCharge = std::min(1.0f, NitroCharge + 0.06f * Dt);
        }

        if (!bGrounded)
        {
            AirbornePitchDeg = std::clamp(AirbornePitchDeg + AirPitchCmd * 65.0f * Dt, -45.0f, 45.0f);
            AirborneRollDeg = std::clamp(AirborneRollDeg + AirRollCmd * 85.0f * Dt, -60.0f, 60.0f);
            PosX += std::cos(HeadingDeg * 3.14159265358979323846 / 180.0) * SpeedMs * Dt;
            PosY += std::sin(HeadingDeg * 3.14159265358979323846 / 180.0) * SpeedMs * Dt;
            return;
        }

        AirbornePitchDeg *= std::max(0.0f, 1.0f - 8.0f * Dt);
        AirborneRollDeg *= std::max(0.0f, 1.0f - 8.0f * Dt);

        const float EffectiveAccel = bOccupied ? (Throttle * Tuning.AccelMs2 * (bNitroActive ? 1.48f : 1.0f)) : 0.0f;
        const float EffectiveMax = Tuning.MaxSpeedMs * (bNitroActive ? 1.22f : 1.0f);

        if (bBurnoutActive)
        {
            SpeedMs *= std::max(0.0, 1.0 - 5.0 * Dt);
            LateralSlipMs = std::sin(Steer * 0.7) * 3.2;
        }
        else
        {
            const float NetAccel = EffectiveAccel - (bOccupied ? Brake * Tuning.AccelMs2 * 1.15f : 0.0f);
            SpeedMs += static_cast<double>(NetAccel) * Dt;
            if (bHandbraking)
            {
                SpeedMs *= std::max(0.0, 1.0 - 1.65 * Dt);
            }
            else if (std::abs(Throttle) < 0.05f && std::abs(Brake) < 0.05f)
            {
                SpeedMs *= std::max(0.0, 1.0 - 0.55 * Dt);
            }
            SpeedMs = std::clamp(SpeedMs, -static_cast<double>(EffectiveMax) * 0.35, static_cast<double>(EffectiveMax));

            const float TurnScale = std::clamp(static_cast<float>(std::abs(SpeedMs) / 7.5), 0.0f, 1.0f);
            const float DriftTurnBonus = bHandbraking ? 1.45f : 1.0f;
            HeadingDeg += static_cast<double>(Steer * 72.0f * TurnScale * DriftTurnBonus * Dt);

            const float Grip = bHandbraking ? Tuning.DriftLateralGrip : Tuning.NormalLateralGrip;
            const double TargetSlip = static_cast<double>(Steer) * SpeedMs * (1.0 - Grip);
            LateralSlipMs += (TargetSlip - LateralSlipMs) * std::min(1.0, 7.0 * Dt);
        }

        const double Rad = HeadingDeg * 3.14159265358979323846 / 180.0;
        PosX += (std::cos(Rad) * SpeedMs - std::sin(Rad) * LateralSlipMs * 0.35) * Dt;
        PosY += (std::sin(Rad) * SpeedMs + std::cos(Rad) * LateralSlipMs * 0.35) * Dt;

        const float TargetRoll = std::clamp(Steer * static_cast<float>(SpeedMs / 12.0) * 5.2f / Tuning.SuspensionStiffness, -8.5f, 8.5f);
        const float TargetPitch = std::clamp((EffectiveAccel - (Brake * 12.0f)) * 0.18f / Tuning.SuspensionStiffness, -4.5f, 4.5f);
        BodyRollDeg += (TargetRoll - BodyRollDeg) * std::min(1.0f, 10.0f * Dt);
        BodyPitchDeg += (TargetPitch - BodyPitchDeg) * std::min(1.0f, 10.0f * Dt);
    }
};

enum class ENpcBehaviorState : int
{
    Patrol = 0,
    Study = 1,
    PanicFlee = 2,
    ReportAlarm = 3,
    PolicePursuit = 4,
};

struct PoliceDispatchPlan
{
    int Cruisers = 0;
    int FootOfficers = 0;
    int Roadblocks = 0;
    bool bSearchConeActive = false;

    static PoliceDispatchPlan ComputeForWanted(int WantedStars, bool bHasLineOfSight)
    {
        const int Stars = std::clamp(WantedStars, 0, 5);
        PoliceDispatchPlan Plan{};
        if (Stars == 0)
        {
            return Plan;
        }
        Plan.FootOfficers = Stars * 2;
        Plan.Cruisers = std::max(1, Stars);
        Plan.Roadblocks = (Stars >= 3) ? (Stars - 2) : 0;
        Plan.bSearchConeActive = !bHasLineOfSight;
        return Plan;
    }
};

enum class EMissionKind : int
{
    None = 0,
    DormToClassroom = 1,
    CampusPhotography = 2,
    PolicePursuitEscape = 3,
    SpeedTrial = 4,
};

struct MissionSaveState
{
    EMissionKind ActiveMission = EMissionKind::DormToClassroom;
    int StageIndex = 0;
    int Stars = 0;
    int Cash = 1500;
    int ActiveRadioStation = 1; // 0=Off, 1..4=FM
    double PlayerX = 0.0;
    double PlayerY = 0.0;
    double PlayerZ = 1.16;

    std::string SerializeJson() const
    {
        std::ostringstream Out;
        Out << "{\"mission\":" << static_cast<int>(ActiveMission)
            << ",\"stage\":" << StageIndex
            << ",\"stars\":" << Stars
            << ",\"cash\":" << Cash
            << ",\"radio\":" << ActiveRadioStation
            << ",\"px\":" << PlayerX
            << ",\"py\":" << PlayerY
            << ",\"pz\":" << PlayerZ << "}";
        return Out.str();
    }

    static bool TryExtractInt(const std::string& Json, const char* Key, int& OutVal)
    {
        const std::string Needle = std::string("\"") + Key + "\":";
        const size_t Pos = Json.find(Needle);
        if (Pos == std::string::npos)
        {
            return false;
        }
        try
        {
            OutVal = std::stoi(Json.substr(Pos + Needle.size()));
            return true;
        }
        catch (...)
        {
            return false;
        }
    }

    static bool TryExtractDouble(const std::string& Json, const char* Key, double& OutVal)
    {
        const std::string Needle = std::string("\"") + Key + "\":";
        const size_t Pos = Json.find(Needle);
        if (Pos == std::string::npos)
        {
            return false;
        }
        try
        {
            OutVal = std::stod(Json.substr(Pos + Needle.size()));
            return true;
        }
        catch (...)
        {
            return false;
        }
    }

    bool DeserializeJsonWithFallback(const std::string& Json)
    {
        int MissionVal = 0;
        int StageVal = 0;
        int StarsVal = 0;
        int CashVal = 0;
        int RadioVal = 1;
        double X = 0.0;
        double Y = 0.0;
        double Z = 1.16;
        if (!TryExtractInt(Json, "mission", MissionVal) ||
            !TryExtractInt(Json, "stage", StageVal) ||
            !TryExtractInt(Json, "stars", StarsVal) ||
            !TryExtractInt(Json, "cash", CashVal) ||
            !TryExtractInt(Json, "radio", RadioVal) ||
            !TryExtractDouble(Json, "px", X) ||
            !TryExtractDouble(Json, "py", Y) ||
            !TryExtractDouble(Json, "pz", Z))
        {
            *this = MissionSaveState{};
            return false;
        }
        ActiveMission = static_cast<EMissionKind>(std::clamp(MissionVal, 0, 4));
        StageIndex = std::max(0, StageVal);
        Stars = std::clamp(StarsVal, 0, 5);
        Cash = std::max(0, CashVal);
        ActiveRadioStation = std::clamp(RadioVal, 0, 4);
        PlayerX = X;
        PlayerY = Y;
        PlayerZ = Z;
        return true;
    }
};
} // namespace LanguangCampus::Vehicle
