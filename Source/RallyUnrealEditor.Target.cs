using UnrealBuildTool;

public class RallyUnrealEditorTarget : TargetRules
{
	public RallyUnrealEditorTarget(TargetInfo Target) : base(Target)
	{
		Type = TargetType.Editor;
		DefaultBuildSettings = BuildSettingsVersion.V6;
		IncludeOrderVersion = EngineIncludeOrderVersion.Unreal5_7;
		ExtraModuleNames.AddRange(new string[] { "RallyUnreal", "RallyEditor" });
	}
}
