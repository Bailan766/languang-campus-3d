#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Actor.h"
#include "CampusInteractiveDoorActor.generated.h"

class UStaticMeshComponent;

UCLASS()
class LANGUANGCAMPUS_API ACampusInteractiveDoorActor : public AActor
{
    GENERATED_BODY()

public:
    ACampusInteractiveDoorActor();

    UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Campus|Interior")
    FName DoorId = TEXT("Door_MainLobby");

    UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Campus|Interior")
    float OpenYawDegrees = 92.0f;

    UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Campus|Interior")
    float SmoothSpeed = 6.5f;

    UPROPERTY(BlueprintReadOnly, Category = "Campus|Interior")
    bool bIsOpen = false;

    UFUNCTION(BlueprintCallable, Category = "Campus|Interior")
    void ToggleDoor();

    UFUNCTION(BlueprintCallable, Category = "Campus|Interior")
    void SetDoorOpen(bool bShouldOpen);

protected:
    virtual void Tick(float DeltaTime) override;

private:
    UPROPERTY(VisibleAnywhere)
    USceneComponent* HingeRoot = nullptr;

    UPROPERTY(VisibleAnywhere)
    UStaticMeshComponent* DoorPanelMesh = nullptr;

    float CurrentYaw = 0.0f;
};
