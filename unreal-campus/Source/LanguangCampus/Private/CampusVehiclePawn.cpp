#include "CampusVehiclePawn.h"
#include "Camera/CameraComponent.h"
#include "Components/StaticMeshComponent.h"
#include "Engine/World.h"
#include "GameFramework/SpringArmComponent.h"

ACampusVehiclePawn::ACampusVehiclePawn()
{
    PrimaryActorTick.bCanEverTick = true;

    ChassisMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("ChassisMesh"));
    RootComponent = ChassisMesh;

    CameraBoom = CreateDefaultSubobject<USpringArmComponent>(TEXT("CameraBoom"));
    CameraBoom->SetupAttachment(ChassisMesh);
    CameraBoom->TargetArmLength = 520.0f;
    CameraBoom->bDoCollisionTest = true;

    FollowCamera = CreateDefaultSubobject<UCameraComponent>(TEXT("FollowCamera"));
    FollowCamera->SetupAttachment(CameraBoom);
}

void ACampusVehiclePawn::BeginPlay()
{
    Super::BeginPlay();
    if (UWorld* World = GetWorld())
    {
        if (UCampusVehicleEcologySubsystem* Sub = World->GetSubsystem<UCampusVehicleEcologySubsystem>())
        {
            Sub->SelectVehicle(VehicleKind);
        }
    }
}

void ACampusVehiclePawn::SetDriveInputs(float InThrottle, float InBrake, float InSteer, bool bInHandbrake, bool bInNitro)
{
    Throttle = InThrottle;
    Brake = InBrake;
    Steer = InSteer;
    bHandbrake = bInHandbrake;
    bNitro = bInNitro;
}

void ACampusVehiclePawn::EnterDriverSeat()
{
    if (UWorld* World = GetWorld())
    {
        if (UCampusVehicleEcologySubsystem* Sub = World->GetSubsystem<UCampusVehicleEcologySubsystem>())
        {
            Sub->SelectVehicle(VehicleKind);
            Sub->EnterVehicle();
        }
    }
}

FVector ACampusVehiclePawn::ExitDriverSeat()
{
    if (UWorld* World = GetWorld())
    {
        if (UCampusVehicleEcologySubsystem* Sub = World->GetSubsystem<UCampusVehicleEcologySubsystem>())
        {
            return Sub->ExitVehicle() * 100.0;
        }
    }
    return GetActorLocation();
}

void ACampusVehiclePawn::Tick(float DeltaTime)
{
    Super::Tick(DeltaTime);
    if (UWorld* World = GetWorld())
    {
        if (UCampusVehicleEcologySubsystem* Sub = World->GetSubsystem<UCampusVehicleEcologySubsystem>())
        {
            Sub->TickVehicle(Throttle, Brake, Steer, bHandbrake, bNitro, 0.0f, 0.0f, DeltaTime);
            const FCampusVehicleSnapshot Snap = Sub->GetSnapshot();
            SetActorLocation(Snap.PositionMeters * 100.0);
            SetActorRotation(FRotator(0.0f, Snap.HeadingDeg, Snap.BodyRollDeg));
            if (FollowCamera)
            {
                const float SpeedFov = FMath::Clamp(76.0f + FMath::Abs(Snap.SpeedMs) * 0.48f, 76.0f, 98.0f);
                FollowCamera->SetFieldOfView(SpeedFov);
            }
        }
    }
}
