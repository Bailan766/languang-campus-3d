using UnrealBuildTool;

public class LanguangCampusTarget : TargetRules
{
    public LanguangCampusTarget(TargetInfo Target) : base(Target)
    {
        Type = TargetType.Game;
        DefaultBuildSettings = BuildSettingsVersion.V5;
        IncludeOrderVersion = EngineIncludeOrderVersion.Unreal5_5;
        ExtraModuleNames.Add("LanguangCampus");
    }
}
