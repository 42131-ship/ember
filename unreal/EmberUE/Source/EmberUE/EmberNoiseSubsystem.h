#pragma once

#include "CoreMinimal.h"
#include "Subsystems/WorldSubsystem.h"
#include "EmberTypes.h"
#include "EmberNoiseSubsystem.generated.h"

/**
 * 声音总线：玩家/门的动作往这里抛噪音事件，丧尸按“响度 × 听觉系数”判断能否听见。
 * 这是“听声辨敌”的代码基础，不是特效层。
 */
UCLASS()
class UEmberNoiseSubsystem : public UWorldSubsystem
{
	GENERATED_BODY()

public:
	virtual void Initialize(FSubsystemCollectionBase& Collection) override;
	virtual void Deinitialize() override;

	void EmitNoise(const FVector& Location, float Loudness, AActor* Source);

	/** 找出最近一次听得见的噪音；HearingScale 相当于“米”，Loudness 越大传得越远 */
	bool TryHearNoise(const FVector& ListenerLocation, float HearingScale, float MaxAgeSeconds, float NightMultiplier, FVector& OutLocation) const;

	const TArray<FEmberNoise>& GetNoises() const { return Noises; }

	void Prune(float MaxAgeSeconds);

	int32 GetNoiseCount() const { return Noises.Num(); }

private:
	float Now() const;

	TArray<FEmberNoise> Noises;
};
