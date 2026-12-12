#include "EmberHealthComponent.h"

UEmberHealthComponent::UEmberHealthComponent()
{
	PrimaryComponentTick.bCanEverTick = true;
	PrimaryComponentTick.TickInterval = 0.f;
}

void UEmberHealthComponent::BeginPlay()
{
	Super::BeginPlay();
	HP = MaxHp;
	Infection = 0.f;
	bDowned = false;
	bDead = false;
	Bleed = 0.f;
	Bandages = StartingBandages;
	Antibiotics = StartingAntibiotics;
}

void UEmberHealthComponent::TickComponent(float DeltaTime, ELevelTick TickType, FActorComponentTickFunction* ThisTickFunction)
{
	Super::TickComponent(DeltaTime, TickType, ThisTickFunction);

	ImmuneLeft = FMath::Max(0.f, ImmuneLeft - DeltaTime);

	if (bDead || !bDowned)
	{
		return;
	}

	// 濒死倒计时：这是“永久死亡”之前唯一的缓冲
	Bleed -= DeltaTime;
	if (Bleed <= 0.f)
	{
		Kill(false);
	}
}

void UEmberHealthComponent::ApplyHit(float Damage, float Infection)
{
	if (bDead)
	{
		return;
	}

	// 翻滚无敌帧
	if (ImmuneLeft > 0.f)
	{
		return;
	}

	if (bDowned)
	{
		// 倒地状态下再被咬只会加速流血
		Bleed = FMath::Max(1.f, Bleed - 1.f);
		return;
	}

	HP = FMath::Max(0.f, HP - FMath::Max(0.f, Damage));
	Infection = FMath::Min(MaxInfection, Infection + FMath::Max(0.f, Infection));

	if (Infection >= MaxInfection)
	{
		Kill(true);
		return;
	}

	if (HP <= 0.f)
	{
		bDowned = true;
		Bleed = DownedBleedSeconds;
	}
}

bool UEmberHealthComponent::UseBandage()
{
	if (bDead || Bandages <= 0 || HP >= MaxHp)
	{
		return false;
	}

	Bandages -= 1;
	HP = FMath::Min(MaxHp, HP + BandageHeal);
	return true;
}

bool UEmberHealthComponent::UseAntibiotic()
{
	if (bDead || Antibiotics <= 0 || Infection <= 0.f)
	{
		return false;
	}

	Antibiotics -= 1;
	Infection = FMath::Max(0.f, Infection - AntibioticCure);
	return true;
}

void UEmberHealthComponent::Revive(float RestoreHp)
{
	if (bDead || !bDowned)
	{
		return;
	}

	bDowned = false;
	Bleed = 0.f;
	HP = FMath::Clamp(RestoreHp > 0.f ? RestoreHp : ReviveHp, 1.f, MaxHp);
	Infection = FMath::Min(MaxInfection - 1.f, Infection);
}

void UEmberHealthComponent::GrantImmunity(float Seconds)
{
	ImmuneLeft = FMath::Max(ImmuneLeft, Seconds);
}

void UEmberHealthComponent::Kill(bool bByInfection)
{
	if (bDead)
	{
		return;
	}

	bDead = true;
	bDowned = false;
	HP = 0.f;
	OnDeath.Broadcast(GetOwner(), bByInfection);
}
