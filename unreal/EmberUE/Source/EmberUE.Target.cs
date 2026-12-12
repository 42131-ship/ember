using UnrealBuildTool;
using System.Collections.Generic;

public class EmberUETarget : TargetRules
{
	public EmberUETarget(TargetInfo Target) : base(Target)
	{
		Type = TargetType.Game;
		DefaultBuildSettings = BuildSettingsVersion.V5;
		IncludeOrderVersion = EngineIncludeOrderVersion.Latest;
		ExtraModuleNames.Add("EmberUE");
	}
}
