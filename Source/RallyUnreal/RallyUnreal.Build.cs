using System.IO;
using UnrealBuildTool;

public class RallyUnreal : ModuleRules
{
	public RallyUnreal(ReadOnlyTargetRules Target) : base(Target)
	{
		PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;
		CppStandard = CppStandardVersion.Cpp20;

		// O nucleo e so de cabecalhos: nao vira modulo da Unreal.
		PublicIncludePaths.Add(Path.Combine(ModuleDirectory, "..", "RallyCore"));

		PublicDependencyModuleNames.AddRange(new string[]
		{
			"Core", "CoreUObject", "Engine", "InputCore", "PhysicsCore",
			"ChaosVehicles", "ChaosVehiclesCore", "Slate", "SlateCore"
		});
		PrivateDependencyModuleNames.AddRange(new string[]
		{
			"ApplicationCore", "AudioMixer", "HTTP", "Json", "RHI", "RenderCore"
		});
		SetupModulePhysicsSupport(Target);
	}
}
