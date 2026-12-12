#pragma once

#include "CoreMinimal.h"
#include "Components/ActorComponent.h"
#include "EmberTypes.h"
#include "EmberMeleeComponent.generated.h"

UENUM(BlueprintType)
enum class EEmberMeleePhase : uint8
{
	Idle,
	Startup,
	Active,
	Recovery
};

DECLARE_DYNAMIC_MULTICAST_DELEGATE_TwoParams(FEmberSwingSignature, int32, ComboIndex, float, Damage);

/**
 * 钢管近战：帧数据驱动（前摇/判定窗/后摇），同时管理耐力与耐久。
 * 手感关键点全部可调，且在编辑器里能直接改，不需要改代码。
 */
UCLASS(ClassGroup = (Ember), meta = (BlueprintSpawnableComponent))
class UEmberMeleeComponent : public UActorComponent
{
	GENERATED_BODY()

public:
	UEmberMeleeComponent();

	virtual void BeginPlay() override;
	virtual void TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction) override;

	/** 返回 true 表示真正起手了（用于播放音效/动画） */
	bool TryStartAttack();

	void ResetCombo();

	UFUNCTION(BlueprintPure)
	EEmberMeleePhase GetPhase() const { return Phase; }

	UFUNCTION(BlueprintPure)
	int32 GetComboIndex() const { return ComboIndex; }

	UFUNCTION(BlueprintPure)
	float GetStamina() const { return Stamina; }

	UFUNCTION(BlueprintPure)
	float GetStaminaRatio() const { return StaminaMax > 0.f ? Stamina / StaminaMax : 0.f; }

	UFUNCTION(BlueprintPure)
	float GetDurability() const { return Durability; }

	UFUNCTION(BlueprintPure)
	bool IsBroken() const { return Durability <= 0.f; }

	/** 翻滚等动作共用同一份耐力池 */
	bool SpendStamina(float Amount);

	UPROPERTY(BlueprintAssignable)
	FEmberSwingSignature OnSwing;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Melee")
	TArray<FEmberComboStep> Combo;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Melee")
	float StaminaMax = 100.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Melee")
	float StaminaRegen = 18.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Melee")
	float StaminaRegenDelay = 0.45f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Melee")
	float MaxDurability = 100.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Melee")
	float DurabilityPerHit = 1.2f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Melee")
	float BaseMoveScaleWhileAttacking = 0.42f;

private:
	void EnterPhase(EEmberMeleePhase NewPhase);
	void PerformSweep(const FEmberComboStep& Step);
	float PhaseDuration(EEmberMeleePhase InPhase) const;

	UPROPERTY()
	EEmberMeleePhase Phase = EEmberMeleePhase::Idle;

	UPROPERTY()
	int32 ComboIndex = 0;

	UPROPERTY()
	float PhaseTime = 0.f;

	UPROPERTY()
	float Stamina = 100.f;

	UPROPERTY()
	float Durability = 100.f;

	UPROPERTY()
	float RegenDelayLeft = 0.f;

	UPROPERTY()
	bool bQueuedNext = false;

	UPROPERTY()
	bool bHitThisSwing = false;
};
