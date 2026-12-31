#pragma once

#include "CoreMinimal.h"
#include "Blueprint/UserWidget.h"
#include "CampusGtaHudUserWidget.generated.h"

class SCampusGtaHudWidget;

UCLASS()
class LANGUANGCAMPUS_API UCampusGtaHudUserWidget : public UUserWidget
{
    GENERATED_BODY()

protected:
    virtual TSharedRef<SWidget> RebuildWidget() override;
    virtual void ReleaseSlateResources(bool bReleaseChildren) override;

private:
    TSharedPtr<SCampusGtaHudWidget> SlateHudWidget;
};
