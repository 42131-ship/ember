#pragma once

#include "CoreMinimal.h"
#include "Components/ActorComponent.h"
#include "EmberHealthComponent.generated.h"

DECLARE_DYNAMIC_MULTICAST_DELEGATE_TwoParams(FEmberDeathSignature, AActor*, DeadActor, bool, bTurned);

/**
 * 生命 / 感染 / 濒死缓冲：被咬掉血，同时累积血疫；感染满即转变。
 * 倒地后有 25 秒救援窗口，没有被拉起才会真正死亡。
 */
UCLASS(ClassGroup = (Ember), meta = (BlueprintSpawnableComponent))
class UEmberHealthComponent : public UActorComponent
{
	GENERATED_BODY()

public:
	UEmberHealthComponent();

	virtual void BeginPlay() override;
	virtual void TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction) override;

	/** 受伤入口，Damage 与 Infection 分开算，避免“被抓一下就转变” */
	void ApplyHit(float Damage, float Infection);

	bool UseBandage();
	bool UseAntibiotic();

	void Revive(float RestoreHp);
	void Kill(bool bByInfection);

	/** 翻滚无敌帧：期间免疫一切伤害 */
	void GrantImmunity(float Seconds);

	UFUNCTION(BlueprintPure)
	float GetHp() const { return HP; }

	UFUNCTION(BlueprintPure)
	float GetHpRatio() const { return MaxHp > 0.f ? HP / MaxHp : 0.f; }

	UFUNCTION(BlueprintPure)
	float GetInfection() const { return Infection; }

	UFUNCTION(BlueprintPure)
	float GetInfectionRatio() const { return MaxInfection > 0.f ? Infection / MaxInfection : 0.f; }

	UFUNCTION(BlueprintPure)
	bool IsDowned() const { return bDowned; }

	UFUNCTION(BlueprintPure)
	bool IsDead() const { return bDead; }

	UFUNCTION(BlueprintPure)
	float GetBleedRemaining() const { return Bleed; }

	UPROPERTY(BlueprintAssignable)
	FEmberDeathSignature OnDeath;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Health")
	float MaxHp = 100.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Health")
	float MaxInfection = 100.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Health")
		float DownedBleedSeconds = 25.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Health")
	float ReviveHp = 40.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Health")
	float BandageHeal = 30.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Health")
	float AntibioticCure = 40.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Health")
	int32 StartingBandages = 2;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Health")
	int32 StartingAntibiotics = 1;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Ember|Health")
	int32 Bandages = 2;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Ember|Health")
	int32 Antibiotics = 1;

private:
	UPROPERTY()
	float HP = 100.f;

	UPROPERTY()
	float Infection = 0.f;

	UPROPERTY()
	bool bDowned = false;

	UPROPERTY()
	bool bDead = false;

	UPROPERTY()
	float Bleed = 0.f;

	UPROPERTY()
	float ImmuneLeft = 0.f;
};
