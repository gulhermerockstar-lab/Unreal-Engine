using UnrealBuildTool;

public class RallyEditor : ModuleRules
{
	public RallyEditor(ReadOnlyTargetRules Target) : base(Target)
	{
		PCHUsage = PCHUsageMode.UseExplicitOrSharedPCHs;
		CppStandard = CppStandardVersion.Cpp20;
		bUseUnity = false; // cada arquivo tem os seus ajudantes locais

		// RallyUnreal traz junto o caminho de Source/RallyCore.
		PrivateDependencyModuleNames.AddRange(new string[]
		{
			"Core", "CoreUObject", "Engine", "PhysicsCore", "RenderCore", "RHI", "ImageCore",
			"UnrealEd", "AssetRegistry", "MaterialEditor", "MeshDescription", "StaticMeshDescription",
			"RallyUnreal"
		});
	}
}
