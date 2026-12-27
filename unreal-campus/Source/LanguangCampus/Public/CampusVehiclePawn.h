#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Pawn.h"
#include "CampusVehicleEcologySubsystem.h"
#include "CampusVehiclePawn.generated.h"

class UCameraComponent;
class USpringArmComponent;
class UStaticMeshComponent;

UCLASS()
class LANGUANGCAMPUS_API ACampusVehiclePawn : public APawn
{
    GENERATED_BODY()

public:
    ACampusVehiclePawn();

    UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Campus|Vehicle")
    ECampusVehicleKind VehicleKind = ECampusVehicleKind::SuperGT;

    UPROPERTY(BlueprintReadWrite, Category = "Campus|Vehicle")
    bool bSirenEnabled = false;

    UFUNCTION(BlueprintCallable, Category = "Campus|Vehicle")
    void SetDriveInputs(float InThrottle, float InBrake, float InSteer, bool bInHandbrake, bool bInNitro);

    UFUNCTION(BlueprintCallable, Category = "Campus|Vehicle")
    void EnterDriverSeat();

    UFUNCTION(BlueprintCallable, Category = "Campus|Vehicle")
    FVector ExitDriverSeat();

protected:
    virtual void BeginPlay() override;
    virtual void Tick(float DeltaTime) override;

private:
    UPROPERTY(VisibleAnywhere)
    UStaticMeshComponent* ChassisMesh = nullptr;

    UPROPERTY(VisibleAnywhere)
    USpringArmComponent* CameraBoom = nullptr;

    UPROPERTY(VisibleAnywhere)
    UCameraComponent* FollowCamera = nullptr;

    float Throttle = 0.0f;
    float Brake = 0.0f;
    float Steer = 0.0f;
    bool bHandbrake = false;
    bool bNitro = false;
};
