#include "CampusInteractiveDoorActor.h"
#include "Components/SceneComponent.h"
#include "Components/StaticMeshComponent.h"

ACampusInteractiveDoorActor::ACampusInteractiveDoorActor()
{
    PrimaryActorTick.bCanEverTick = true;
    HingeRoot = CreateDefaultSubobject<USceneComponent>(TEXT("HingeRoot"));
    RootComponent = HingeRoot;

    DoorPanelMesh = CreateDefaultSubobject<UStaticMeshComponent>(TEXT("DoorPanelMesh"));
    DoorPanelMesh->SetupAttachment(HingeRoot);
}

void ACampusInteractiveDoorActor::ToggleDoor()
{
    SetDoorOpen(!bIsOpen);
}

void ACampusInteractiveDoorActor::SetDoorOpen(bool bShouldOpen)
{
    bIsOpen = bShouldOpen;
    if (DoorPanelMesh)
    {
        // Keep interior doorway unobstructed while swinging cleanly
        DoorPanelMesh->SetCollisionEnabled(bIsOpen ? ECollisionEnabled::NoCollision : ECollisionEnabled::QueryAndPhysics);
    }
}

void ACampusInteractiveDoorActor::Tick(float DeltaTime)
{
    Super::Tick(DeltaTime);
    const float TargetYaw = bIsOpen ? OpenYawDegrees : 0.0f;
    CurrentYaw = FMath::FInterpTo(CurrentYaw, TargetYaw, DeltaTime, SmoothSpeed);
    if (HingeRoot)
    {
        HingeRoot->SetRelativeRotation(FRotator(0.0f, CurrentYaw, 0.0f));
    }
}
