#pragma once

#include "CoreMinimal.h"
#include "GameFramework/Character.h"
#include "EmberCharacter.generated.h"

class USpringArmComponent;
class UCameraComponent;
class UEmberHealthComponent;
class UEmberMeleeComponent;

/**
 * 主角：越肩视角。走/跑/蹲三档速度，翻滚带无敌帧，攻击交给 MeleeComponent。
 * 所有动作都会制造噪音——这是“听声辨敌”的另一半。
 */
UCLASS()
class AEmberCharacter : public ACharacter
{
	GENERATED_BODY()

public:
	AEmberCharacter();

	virtual void BeginPlay() override;
	virtual void Tick(float DeltaSeconds) override;
	virtual void SetupPlayerInputComponent(UInputComponent* PlayerInputComponent) override;

	UFUNCTION(BlueprintPure)
	UEmberHealthComponent* GetHealth() const { return Health; }

	UFUNCTION(BlueprintPure)
	UEmberMeleeComponent* GetMelee() const { return Melee; }

	UFUNCTION(BlueprintPure)
	bool IsSprintingNow() const { return bSprinting; }

	UFUNCTION(BlueprintPure)
	bool IsInvulnerable() const { return IframeLeft > 0.f; }

protected:
	void MoveForward(float Value);
	void MoveRight(float Value);
	void TurnInput(float Value);
	void LookUpInput(float Value);

	void OnAttackPressed();
	void OnDodgePressed();
	void OnInteractPressed();
	void OnSprintPressed();
	void OnSprintReleased();
	void OnCrouchToggle();
	void OnBandage();
	void OnAntibiotic();

	UFUNCTION()
	void HandleDeath(AActor* DeadActor, bool bTurned);
	void UpdateFootsteps(float DeltaSeconds);

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Ember|Camera")
	USpringArmComponent* CameraBoom;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Ember|Camera")
	UCameraComponent* FollowCamera;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Ember|Components")
	UEmberHealthComponent* Health;

	UPROPERTY(VisibleAnywhere, BlueprintReadOnly, Category = "Ember|Components")
	UEmberMeleeComponent* Melee;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Move")
	float WalkSpeed = 160.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Move")
	float SprintSpeed = 272.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Move")
	float CrouchSpeed = 76.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Dodge")
	float DodgeStrength = 1400.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Dodge")
	float DodgeIframeSeconds = 0.2f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Dodge")
	float DodgeCooldownSeconds = 0.6f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Dodge")
	float DodgeStaminaCost = 22.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Noise")
	float WalkLoudness = 1.f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Noise")
	float SprintLoudness = 3.2f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Noise")
	float CrouchLoudness = 0.2f;

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Interact")
	float InteractDistance = 260.f;

private:
	FVector2D LastMoveInput = FVector2D::ZeroVector;
	bool bSprinting = false;
	float DodgeCooldownLeft = 0.f;
	float IframeLeft = 0.f;
	float StepTimer = 0.f;
	bool bDead = false;
};
