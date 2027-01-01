using UnrealBuildTool;

public class RallyUnrealEditorTarget : TargetRules
{
	public RallyUnrealEditorTarget(TargetInfo Target) : base(Target)
	{
		Type = TargetType.Editor;
		DefaultBuildSettings = BuildSettingsVersion.V8;
		IncludeOrderVersion = EngineIncludeOrderVersion.Unreal5_9;
		ExtraModuleNames.AddRange(new string[] { "RallyUnreal", "RallyEditor" });
	}
}
