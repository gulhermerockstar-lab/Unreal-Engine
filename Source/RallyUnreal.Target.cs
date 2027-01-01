using UnrealBuildTool;

public class RallyUnrealTarget : TargetRules
{
	public RallyUnrealTarget(TargetInfo Target) : base(Target)
	{
		Type = TargetType.Game;
		DefaultBuildSettings = BuildSettingsVersion.V8;
		IncludeOrderVersion = EngineIncludeOrderVersion.Unreal5_9;
		ExtraModuleNames.AddRange(new string[] { "RallyUnreal" });
	}
}
