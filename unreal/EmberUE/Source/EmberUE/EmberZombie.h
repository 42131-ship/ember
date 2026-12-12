#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "EmberTypes.h"
#include "EmberZombie.generated.h"

class AEmberCharacter;
class UEmberNoiseSubsystem;

/**
 * 丧尸：单只蠢、群体聪明。
 * 感知 = 视线锥 + 听觉半径（由噪音响度决定）；找不到人就会退回游荡。
 */
UCLASS()
class AEmberZombie : public ACharacter
{
	GENERATED_BODY()

public:
	AEmberZombie();

	virtual void BeginPlay() override;
	virtual void Tick(float DeltaSeconds) override;

	void ReceiveMeleeHit(float Damage, const FVector& FromLocation, float Knockback);

	UFUNCTION(BlueprintPure)
	bool IsDead() const { return State == EEmberZombieState::Dead; }

	UFUNCTION(BlueprintPure)
	EEmberZombieState GetState() const { return State; }

	UFUNCTION(BlueprintPure)
	float GetHp() const { return HP; }

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Zombie")
	float MaxHp = 60.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Zombie")
	float IdleSpeed = 26.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Zombie")
	float AlertSpeed = 74.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Zombie")
	float ChaseSpeed = 122.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Zombie")
	float AttackRange = 46.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Zombie")
	float AttackDamage = 12.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Zombie")
	float InfectionPerBite = 16.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Zombie")
	float WindupSeconds = 0.55f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Zombie")
	float AttackCooldown = 1.4f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Zombie")
	float StaggerSeconds = 0.45f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Zombie")
	float SightDistanceDay = 330.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Zombie")
	float SightDistanceNight = 230.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Zombie")
	float FovDegrees = 110.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Zombie")
	float HearingScale = 160.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Zombie")
	float GiveUpSeconds = 7.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Zombie")
	bool bCanAttack = true;

private:
	AEmberCharacter* GetPlayerCharacter() const;
	bool CanSeePlayer() const;
	void MoveTowards(const FVector& Target, float Speed, float DeltaSeconds);
	void Die();

	UPROPERTY()
	EEmberZombieState State = EEmberZombieState::Idle;

	UPROPERTY()
	float HP = 60.f;

	UPROPERTY()
	float AttackTimer = 0.f;

	UPROPERTY()
	float CooldownLeft = 0.f;

	UPROPERTY()
	float StaggerLeft = 0.f;

	UPROPERTY()
	float LostTime = 0.f;

	UPROPERTY()
	FVector LastKnownLocation = FVector::ZeroVector;

	UPROPERTY()
	bool bHasTarget = false;

	UPROPERTY()
	FVector WanderTarget = FVector::ZeroVector;
};
