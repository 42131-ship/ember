#pragma once

#include "CoreMinimal.h"
#include "GameFramework/GameModeBase.h"
#include "EmberTypes.h"
#include "EmberGameMode.generated.h"

class AEmberZombie;

/**
 * 一局游戏 = 一天。
 * GameMode 负责：昼夜四时段、尸潮导演（热度/间隔/上限）、以及把时段信息提供给丧尸感知。
 */
UCLASS()
class AEmberGameMode : public AGameModeBase
{
	GENERATED_BODY()

public:
	AEmberGameMode();

	virtual void StartPlay() override;
	virtual void Tick(float DeltaSeconds) override;

	UFUNCTION(BlueprintPure)
	bool IsNight() const { return CurrentPhaseId == TEXT("night"); }

	UFUNCTION(BlueprintPure)
	float GetHearingMultiplier() const { return IsNight() ? 1.35f : 1.f; }

	UFUNCTION(BlueprintPure)
	float GetLightLevel() const { return CurrentLight; }

	UFUNCTION(BlueprintPure)
	FString GetPhaseLabel() const { return PhaseLabel; }

	UFUNCTION(BlueprintPure)
	float GetDayProgress() const { return DayLengthSeconds > 0.f ? FMath::Frac(Elapsed / DayLengthSeconds) : 0.f; }

	/** 一天结束（回到据点或天亮），供后续接入结算界面 */
	UFUNCTION(BlueprintCallable)
	void EndDay();

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Day")
	float DayLengthSeconds = 720.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Day")
	TArray<FEmberDayPhase> Phases;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Director")
	int32 MaxAliveZombies = 12;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Director")
	int32 InitialZombies = 6;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Director")
	float SpawnIntervalMin = 90.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Director")
	float SpawnIntervalMax = 180.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Director")
	int32 GroupSizeMin = 3;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Director")
	int32 GroupSizeMax = 4;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Director")
	TSubclassOf<AEmberZombie> ZombieClass;

private:
	void UpdateClock();
	void UpdateDirector(float DeltaSeconds);
	void SpawnHorde(int32 Count, float MinRadius, float MaxRadius);
	int32 CountAliveZombies() const;

	float Elapsed = 0.f;
	float SpawnTimer = 60.f;
	float Heat = 0.f;
	float CurrentLight = 1.f;
	float CurrentThreat = 1.f;
	FName CurrentPhaseId = TEXT("dawn");
	FString PhaseLabel = TEXT("拂晓");
	bool bDayEnded = false;
};
