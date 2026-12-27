using UnrealBuildTool;

public class LanguangCampus : ModuleRules
{
    public LanguangCampus(ReadOnlyTargetRules Target) : base(Target)
    {
        PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;
        PublicDependencyModuleNames.AddRange(new[]
        {
            "Core",
            "CoreUObject",
            "Engine",
            "EnhancedInput",
            "InputCore",
            "Json",
            "JsonUtilities",
            "Niagara",
            "UMG",
            "Slate",
            "SlateCore"
        });
    }
}
