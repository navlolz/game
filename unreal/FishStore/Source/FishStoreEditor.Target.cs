using UnrealBuildTool;
using System.Collections.Generic;

public class FishStoreEditorTarget : TargetRules
{
	public FishStoreEditorTarget(TargetInfo Target) : base(Target)
	{
		Type = TargetType.Editor;
		DefaultBuildSettings = BuildSettingsVersion.Latest;
		IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
		ExtraModuleNames.Add("FishStore");
	}
}
