#include "EmberMeleeComponent.h"
#include "EmberCharacter.h"
#include "EmberZombie.h"
#include "EmberNoiseSubsystem.h"
#include "EngineUtils.h"
#include "Engine/World.h"
#include "Components/CapsuleComponent.h"
#include "GameFramework/Character.h"

UEmberMeleeComponent::UEmberMeleeComponent()
{
	PrimaryComponentTick.bCanEverTick = true;

	// 三段连击：伤害/后摇递增，第三段击退最强 —— 与已验证的数值表一致
	FEmberComboStep Step1;
	Step1.Name = TEXT("横扫");
	Step1.Damage = 20.f;
	Step1.StartupFrames = 8;
	Step1.ActiveFrames = 6;
	Step1.RecoveryFrames = 14;
	Step1.Reach = 86.f;
	Step1.ArcDegrees = 110.f;
	Step1.Knockback = 56.f;
	Step1.Noise = 2.f;
	Step1.StaminaCost = 10.f;

	FEmberComboStep Step2 = Step1;
	Step2.Name = TEXT("回抽");
	Step2.Damage = 24.f;
	Step2.StartupFrames = 7;
	Step2.Reach = 90.f;
	Step2.Knockback = 76.f;
	Step2.Noise = 2.2f;
	Step2.StaminaCost = 11.f;

	FEmberComboStep Step3 = Step1;
	Step3.Name = TEXT("重砸");
	Step3.Damage = 34.f;
	Step3.StartupFrames = 11;
	Step3.ActiveFrames = 7;
	Step3.RecoveryFrames = 22;
	Step3.Reach = 98.f;
	Step3.ArcDegrees = 132.f;
	Step3.Knockback = 180.f;
	Step3.Noise = 3.2f;
	Step3.StaminaCost = 16.f;

	Combo.Add(Step1);
	Combo.Add(Step2);
	Combo.Add(Step3);
}

void UEmberMeleeComponent::BeginPlay()
{
	Super::BeginPlay();
	Stamina = StaminaMax;
	Durability = MaxDurability;

	if (Combo.Num() == 0)
	{
		FEmberComboStep Fallback;
		Combo.Add(Fallback);
	}
}

float UEmberMeleeComponent::PhaseDuration(EEmberMeleePhase InPhase) const
{
	if (Combo.Num() == 0)
	{
		return 0.f;
	}

	const FEmberComboStep& Step = Combo[FMath::Clamp(ComboIndex, 0, Combo.Num() - 1)];
	const float Frames = InPhase == EEmberMeleePhase::Startup ? Step.StartupFrames
		: InPhase == EEmberMeleePhase::Active ? Step.ActiveFrames
		: Step.RecoveryFrames;

	// 帧数据按 60fps 折算成秒
	return FMath::Max(0.01f, Frames / 60.f);
}

void UEmberMeleeComponent::TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction)
{
	Super::TickComponent(DeltaTime, TickType, ThisTickFunction);

	// 耐力回复
	if (RegenDelayLeft > 0.f)
	{
		RegenDelayLeft -= DeltaTime;
	}
	else if (Stamina < StaminaMax)
	{
		Stamina = FMath::Min(StaminaMax, Stamina + StaminaRegen * DeltaTime);
	}

	if (Phase == EEmberMeleePhase::Idle)
	{
		return;
	}

	PhaseTime += DeltaTime;
	const float Duration = PhaseDuration(Phase);

	if (PhaseTime < Duration)
	{
		return;
	}

	if (Phase == EEmberMeleePhase::Startup)
	{
		EnterPhase(EEmberMeleePhase::Active);
		if (Combo.IsValidIndex(ComboIndex))
		{
			PerformSweep(Combo[ComboIndex]);
		}
	}
	else if (Phase == EEmberMeleePhase::Active)
	{
		EnterPhase(EEmberMeleePhase::Recovery);
	}
	else
	{
		// 后摇结束：有预输入就接下一段
		const bool bCanChain = bQueuedNext && ComboIndex + 1 < Combo.Num() && !IsBroken();
		bQueuedNext = false;

		if (bCanChain)
		{
			ComboIndex += 1;
			EnterPhase(EEmberMeleePhase::Startup);
		}
		else
		{
			ComboIndex = 0;
			EnterPhase(EEmberMeleePhase::Idle);
		}
	}
}

void UEmberMeleeComponent::EnterPhase(EEmberMeleePhase NewPhase)
{
	Phase = NewPhase;
	PhaseTime = 0.f;
	bHitThisSwing = false;
}

bool UEmberMeleeComponent::TryStartAttack()
{
	if (Combo.Num() == 0 || IsBroken())
	{
		return false;
	}

	if (Phase == EEmberMeleePhase::Idle)
	{
		const float Cost = Combo[FMath::Clamp(ComboIndex, 0, Combo.Num() - 1)].StaminaCost;
		if (!SpendStamina(Cost))
		{
			return false;
		}

		EnterPhase(EEmberMeleePhase::Startup);
		return true;
	}

	if (Phase == EEmberMeleePhase::Recovery && ComboIndex + 1 < Combo.Num())
	{
		// 预输入：后摇里点一下就能接上，但不消耗当前段的耐力
		bQueuedNext = true;
	}

	return false;
}

void UEmberMeleeComponent::ResetCombo()
{
	bQueuedNext = false;
	ComboIndex = 0;
	EnterPhase(EEmberMeleePhase::Idle);
}

bool UEmberMeleeComponent::SpendStamina(float Amount)
{
	if (Stamina < Amount)
	{
		return false;
	}

	Stamina = FMath::Max(0.f, Stamina - Amount);
	RegenDelayLeft = StaminaRegenDelay;
	return true;
}

void UEmberMeleeComponent::PerformSweep(const FEmberComboStep& Step)
{
	AActor* OwnerActor = GetOwner();
	UWorld* World = GetWorld();
	if (!OwnerActor || !World)
	{
		return;
	}

	const FVector Origin = OwnerActor->GetActorLocation();
	const FVector Forward = OwnerActor->GetActorForwardVector();
	const float HalfArcCos = FMath::Cos(FMath::DegreesToRadians(Step.ArcDegrees * 0.5f));

	int32 HitCount = 0;

	for (TActorIterator<AEmberZombie> It(World); It; ++It)
	{
		AEmberZombie* Zombie = *It;
		if (!IsValid(Zombie) || Zombie->IsDead())
		{
			continue;
		}

		const FVector ToTarget = Zombie->GetActorLocation() - Origin;
		const float Distance2D = ToTarget.Size2D();
		if (Distance2D > Step.Reach + Zombie->GetCapsuleComponent()->GetScaledCapsuleRadius())
		{
			continue;
		}

		// 角度判定：必须在扇形内，否则背身也能打到，手感会变“无脑”
		const FVector Dir2D = FVector(ToTarget.X, ToTarget.Y, 0.f).GetSafeNormal();
		if (FVector::DotProduct(Dir2D, Forward) < HalfArcCos)
		{
			continue;
		}

		// 墙体阻挡：隔着墙不该打到
		FHitResult Block;
		FCollisionQueryParams Params(SCENE_QUERY_STAT(EmberMeleeLOS), false, OwnerActor);
		Params.AddIgnoredActor(Zombie);
		if (World->LineTraceSingleByChannel(Block, Origin, Zombie->GetActorLocation(), ECC_Visibility, Params))
		{
			continue;
		}

		Zombie->ReceiveMeleeHit(Step.Damage, Origin, Step.Knockback);
		HitCount += 1;
	}

	if (HitCount > 0)
	{
		Durability = FMath::Max(0.f, Durability - DurabilityPerHit * HitCount);
		OnSwing.Broadcast(ComboIndex, Step.Damage);
	}

	// 挥击本身很吵：这是“打得爽”与“引来更多”之间的代价
	if (UEmberNoiseSubsystem* Noise = World->GetSubsystem<UEmberNoiseSubsystem>())
	{
		Noise->EmitNoise(Origin, HitCount > 0 ? Step.Noise * 2.f : Step.Noise, OwnerActor);
	}
}
