#include "CampusGtaHudUserWidget.h"
#include "SCampusGtaHudWidget.h"
#include "CampusGtaHudSubsystem.h"
#include "CampusInputAdaptationSubsystem.h"
#include "Engine/GameInstance.h"
#include "Engine/World.h"

TSharedRef<SWidget> UCampusGtaHudUserWidget::RebuildWidget()
{
    UWorld* World = GetWorld();
    UCampusGtaHudSubsystem* HudSub = World ? World->GetSubsystem<UCampusGtaHudSubsystem>() : nullptr;
    UGameInstance* GI = GetGameInstance();
    UCampusInputAdaptationSubsystem* InputSub = GI ? GI->GetSubsystem<UCampusInputAdaptationSubsystem>() : nullptr;

    SlateHudWidget = SNew(SCampusGtaHudWidget)
        .HudSubsystem(HudSub)
        .InputSubsystem(InputSub);
    return SlateHudWidget.ToSharedRef();
}

void UCampusGtaHudUserWidget::ReleaseSlateResources(bool bReleaseChildren)
{
    Super::ReleaseSlateResources(bReleaseChildren);
    SlateHudWidget.Reset();
}
