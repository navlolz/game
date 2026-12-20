using UnrealBuildTool;
using System.Collections.Generic;

public class FishStoreTarget : TargetRules
{
	public FishStoreTarget(TargetInfo Target) : base(Target)
	{
		Type = TargetType.Game;
		DefaultBuildSettings = BuildSettingsVersion.Latest;
		IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
		ExtraModuleNames.Add("FishStore");
	}
}
