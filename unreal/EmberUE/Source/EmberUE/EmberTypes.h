#pragma once

#include "CoreMinimal.h"
#include "EmberTypes.generated.h"

/** 丧尸五态（外加死亡），与原型验证过的状态机一一对应 */
UENUM(BlueprintType)
enum class EEmberZombieState : uint8
{
	Idle,
	Alert,
	Chase,
	Attack,
	Stagger,
	Dead
};

UENUM(BlueprintType)
enum class EEmberRarity : uint8
{
	L1,
	L2,
	L3,
	L4,
	L5
};

UENUM(BlueprintType)
enum class EEmberLootCategory : uint8
{
	Food,
	Meds,
	Tools,
	Melee,
	Ammo,
	Scrap,
	Keepsake,
	Intel,
	Fuel
};

USTRUCT(BlueprintType)
struct FEmberItem
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	FName Id;

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	FString DisplayName;

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	EEmberLootCategory Category = EEmberLootCategory::Scrap;

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	EEmberRarity Rarity = EEmberRarity::L1;

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	int32 Value = 1;
};

/** 一段攻击的帧数据：前摇 / 判定窗 / 后摇，均以 60fps 帧数为单位 */
USTRUCT(BlueprintType)
struct FEmberComboStep
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	FString Name = TEXT("横扫");

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	float Damage = 20.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	int32 StartupFrames = 8;

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	int32 ActiveFrames = 6;

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	int32 RecoveryFrames = 14;

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	float Reach = 86.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	float ArcDegrees = 110.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	float Knockback = 56.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	float Noise = 2.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	float StaminaCost = 10.f;
};

/** 一次噪音事件：丧尸靠它“听”到玩家 */
USTRUCT()
struct FEmberNoise
{
	GENERATED_BODY()

	UPROPERTY()
	FVector Location = FVector::ZeroVector;

	UPROPERTY()
	float Loudness = 1.f;

	UPROPERTY()
	float Time = 0.f;

	UPROPERTY()
	TWeakObjectPtr<AActor> Source;
};

USTRUCT(BlueprintType)
struct FEmberDayPhase
{
	GENERATED_BODY()

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	FName Id = TEXT("dawn");

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	FString Label = TEXT("拂晓");

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	float EndAt = 0.08f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	float Light = 0.55f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite)
	float Threat = 0.9f;
};
