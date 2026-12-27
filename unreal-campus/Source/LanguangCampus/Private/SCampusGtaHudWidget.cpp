#include "SCampusGtaHudWidget.h"
#include "CampusHudRenderCore.h"
#include "Rendering/DrawElements.h"
#include "Styling/CoreStyle.h"

void SCampusGtaHudWidget::Construct(const FArguments& InArgs)
{
    HudSubsystem = InArgs._HudSubsystem;
    InputSubsystem = InArgs._InputSubsystem;
}

int32 SCampusGtaHudWidget::OnPaint(
    const FPaintArgs& Args,
    const FGeometry& AllottedGeometry,
    const FSlateRect& MyCullingRect,
    FSlateWindowElementList& OutDrawElements,
    int32 LayerId,
    const FWidgetStyle& InWidgetStyle,
    bool bParentEnabled) const
{
    const FVector2D Size = AllottedGeometry.GetLocalSize();
    const FSlateBrush* WhiteBrush = FCoreStyle::Get().GetBrush("WhiteBrush");

    FCampusMinimapSnapshot MapSnap;
    FCampusRadialWheelSnapshot WheelSnap;
    FCampusPhoneSnapshot PhoneSnap;
    FCampusSafeZoneLayout SafeLayout;
    float HudScale = 1.0f;

    if (HudSubsystem.IsValid())
    {
        MapSnap = HudSubsystem->GetMinimapSnapshot();
        WheelSnap = HudSubsystem->GetWheelSnapshot();
        PhoneSnap = HudSubsystem->GetPhoneSnapshot();
    }
    if (InputSubsystem.IsValid())
    {
        SafeLayout = InputSubsystem->GetSafeZoneLayout();
    }

    LanguangCampus::HudRender::RectBounds MinimapRect{};
    LanguangCampus::HudRender::RectBounds PhoneRect{};
    LanguangCampus::HudRender::ComputeHudPanelRects(
        Size.X,
        Size.Y,
        SafeLayout.MarginLeftPx,
        SafeLayout.MarginRightPx,
        SafeLayout.MarginTopPx,
        SafeLayout.MarginBottomPx,
        HudScale,
        MapSnap.ZoomMode != ECampusMinimapZoomMode::Compact,
        MinimapRect,
        PhoneRect);

    // 1. Bottom-left GTA V Radar Frame + Vitals Bars
    const float Alpha = static_cast<float>(MapSnap.HudOpacity);
    FSlateDrawElement::MakeBox(
        OutDrawElements,
        LayerId++,
        AllottedGeometry.ToPaintGeometry(FVector2D(MinimapRect.W, MinimapRect.H), FSlateLayoutTransform(FVector2D(MinimapRect.X, MinimapRect.Y))),
        WhiteBrush,
        ESlateDrawEffect::None,
        FLinearColor(0.04f, 0.06f, 0.10f, 0.84f * Alpha));

    // Three vitals strips under radar
    const float StripW = (MinimapRect.W - 8.0f) / 3.0f;
    const FLinearColor VitalColors[3] = {
        FLinearColor(0.29f, 0.87f, 0.50f, Alpha),
        FLinearColor(0.22f, 0.74f, 0.97f, Alpha),
        FLinearColor(0.98f, 0.80f, 0.08f, Alpha),
    };
    for (int32 I = 0; I < 3; ++I)
    {
        FSlateDrawElement::MakeBox(
            OutDrawElements,
            LayerId++,
            AllottedGeometry.ToPaintGeometry(
                FVector2D(StripW, 7.0f),
                FSlateLayoutTransform(FVector2D(MinimapRect.X + I * (StripW + 4.0f), MinimapRect.Y + MinimapRect.H + 5.0f))),
            WhiteBrush,
            ESlateDrawEffect::None,
            VitalColors[I]);
    }

    // 2. Radial wheel sectors when active
    if (WheelSnap.ActiveWheel != ECampusRadialWheelKind::None)
    {
        const auto Sectors = LanguangCampus::HudRender::ComputeRadialSectorCenters(
            {Size.X * 0.5f, Size.Y * 0.5f},
            110.0f,
            FMath::Max(1, WheelSnap.SlotCount));
        for (size_t I = 0; I < Sectors.size(); ++I)
        {
            const bool bSelected = static_cast<int32>(I) == WheelSnap.HighlightedIndex;
            FSlateDrawElement::MakeBox(
                OutDrawElements,
                LayerId++,
                AllottedGeometry.ToPaintGeometry(
                    FVector2D(92.0f, 44.0f),
                    FSlateLayoutTransform(FVector2D(Sectors[I].X - 46.0f, Sectors[I].Y - 22.0f))),
                WhiteBrush,
                ESlateDrawEffect::None,
                bSelected ? FLinearColor(0.38f, 0.52f, 0.95f, 0.92f) : FLinearColor(0.06f, 0.09f, 0.14f, 0.86f));
        }
    }

    // 3. Slide-up iFruit Smartphone frame when open
    if (PhoneSnap.bPhoneOpen)
    {
        FSlateDrawElement::MakeBox(
            OutDrawElements,
            LayerId++,
            AllottedGeometry.ToPaintGeometry(
                FVector2D(PhoneRect.W, PhoneRect.H),
                FSlateLayoutTransform(FVector2D(PhoneRect.X, PhoneRect.Y))),
            WhiteBrush,
            ESlateDrawEffect::None,
            FLinearColor(0.05f, 0.08f, 0.14f, 0.96f));
    }

    return LayerId;
}
