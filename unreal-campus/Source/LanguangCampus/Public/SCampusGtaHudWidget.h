#pragma once

#include "CoreMinimal.h"
#include "Widgets/SCompoundWidget.h"
#include "CampusGtaHudSubsystem.h"
#include "CampusInputAdaptationSubsystem.h"

class LANGUANGCAMPUS_API SCampusGtaHudWidget : public SCompoundWidget
{
public:
    SLATE_BEGIN_ARGS(SCampusGtaHudWidget) {}
        SLATE_ARGUMENT(UCampusGtaHudSubsystem*, HudSubsystem)
        SLATE_ARGUMENT(UCampusInputAdaptationSubsystem*, InputSubsystem)
    SLATE_END_ARGS()

    void Construct(const FArguments& InArgs);

    virtual int32 OnPaint(
        const FPaintArgs& Args,
        const FGeometry& AllottedGeometry,
        const FSlateRect& MyCullingRect,
        FSlateWindowElementList& OutDrawElements,
        int32 LayerId,
        const FWidgetStyle& InWidgetStyle,
        bool bParentEnabled) const override;

private:
    TWeakObjectPtr<UCampusGtaHudSubsystem> HudSubsystem;
    TWeakObjectPtr<UCampusInputAdaptationSubsystem> InputSubsystem;
};
