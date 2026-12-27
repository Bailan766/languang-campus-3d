using UnrealBuildTool;

public class LanguangCampusEditorTarget : TargetRules
{
    public LanguangCampusEditorTarget(TargetInfo Target) : base(Target)
    {
        Type = TargetType.Editor;
        DefaultBuildSettings = BuildSettingsVersion.V5;
        IncludeOrderVersion = EngineIncludeOrderVersion.Unreal5_5;
        ExtraModuleNames.Add("LanguangCampus");
    }
}
