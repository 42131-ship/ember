#include "EmberZombie.h"
#include "EmberCharacter.h"
#include "EmberHealthComponent.h"
#include "EmberGameMode.h"
#include "EmberNoiseSubsystem.h"

#include "AIController.h"
#include "Components/CapsuleComponent.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "Kismet/GameplayStatics.h"
#include "Engine/World.h"
#include "Engine/Engine.h"

AEmberZombie::AEmberZombie()
{
	PrimaryActorTick.bCanEverTick = true;

	GetCapsuleComponent()->InitCapsuleSize(34.f, 88.f);

	AIControllerClass = AAIController::StaticClass();
	AutoPossessAI = EAutoPossessAI::PlacedInWorldOrSpawned;

	bUseControllerRotationYaw = false;
	UCharacterMovementComponent* Move = GetCharacterMovement();
	Move->bOrientRotationToMovement = true;
	Move->RotationRate = FRotator(0.f, 420.f, 0.f);
	Move->MaxWalkSpeed = ChaseSpeed;
	// 没有行为树也能动：靠 Tick 里的 AddMovementInput
	Move->bRunPhysicsWithNoController = true;
}

void AEmberZombie::BeginPlay()
{
	Super::BeginPlay();
	HP = MaxHp;
	State = EEmberZombieState::Idle;
	WanderTarget = GetActorLocation();
	AttackTimer = 0.f;
	CooldownLeft = 0.f;
	StaggerLeft = 0.f;
}

AEmberCharacter* AEmberZombie::GetPlayerCharacter() const
{
	return Cast<AEmberCharacter>(UGameplayStatics::GetPlayerPawn(this, 0));
}

bool AEmberZombie::CanSeePlayer() const
{
	const AEmberCharacter* Player = GetPlayerCharacter();
	if (!Player)
	{
		return false;
	}

	if (const UEmberHealthComponent* PlayerHealth = Player->GetHealth())
	{
		if (PlayerHealth->IsDead())
		{
			return false;
		}
	}

	const FVector ToPlayer = Player->GetActorLocation() - GetActorLocation();
	const float Distance = ToPlayer.Size2D();

	float SightRange = SightDistanceDay;
	if (const AEmberGameMode* GM = GetWorld()->GetAuthGameMode<AEmberGameMode>())
	{
		SightRange = GM->IsNight() ? SightDistanceNight : SightDistanceDay;
	}

	if (Distance > SightRange)
	{
		return false;
	}

	// 近距离不判角度，避免贴脸还看不见
	if (Distance > 90.f)
	{
		const FVector Dir = FVector(ToPlayer.X, ToPlayer.Y, 0.f).GetSafeNormal();
		const float CosLimit = FMath::Cos(FMath::DegreesToRadians(FovDegrees * 0.5f));
		if (FVector::DotProduct(Dir, GetActorForwardVector()) < CosLimit)
		{
			return false;
		}
	}

	FHitResult Block;
	FCollisionQueryParams Params(SCENE_QUERY_STAT(EmberZombieSight), false, this);
	Params.AddIgnoredActor(Player);
	return !GetWorld()->LineTraceSingleByChannel(Block, GetActorLocation(), Player->GetActorLocation(), ECC_Visibility, Params);
}

void AEmberZombie::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);

	if (State == EEmberZombieState::Dead)
	{
		return;
	}

	CooldownLeft = FMath::Max(0.f, CooldownLeft - DeltaSeconds);

	// 受击硬直：期间不能行动
	if (State == EEmberZombieState::Stagger)
	{
		StaggerLeft -= DeltaSeconds;
		if (StaggerLeft <= 0.f)
		{
			State = bHasTarget ? EEmberZombieState::Chase : EEmberZombieState::Alert;
		}
		return;
	}

	AEmberCharacter* Player = GetPlayerCharacter();
	const bool bSees = CanSeePlayer();

	float NightMultiplier = 1.f;
	if (const AEmberGameMode* GM = GetWorld()->GetAuthGameMode<AEmberGameMode>())
	{
		NightMultiplier = GM->GetHearingMultiplier();
	}

	if (bSees && Player)
	{
		LastKnownLocation = Player->GetActorLocation();
		bHasTarget = true;
		LostTime = 0.f;
		if (State == EEmberZombieState::Idle || State == EEmberZombieState::Alert)
		{
			State = EEmberZombieState::Chase;
		}
	}
	else
	{
		// 听：噪音响度决定传播距离
		if (UEmberNoiseSubsystem* Noise = GetWorld()->GetSubsystem<UEmberNoiseSubsystem>())
		{
			FVector HeardLocation;
			if (Noise->TryHearNoise(GetActorLocation(), HearingScale, 4.5f, NightMultiplier, HeardLocation))
			{
				if (State == EEmberZombieState::Idle || State == EEmberZombieState::Alert)
				{
					LastKnownLocation = HeardLocation;
					bHasTarget = true;
					State = EEmberZombieState::Alert;
				}
			}
		}

		if (State == EEmberZombieState::Chase)
		{
			LostTime += DeltaSeconds;
			if (LostTime > GiveUpSeconds)
			{
				State = EEmberZombieState::Alert;
				bHasTarget = false;
			}
		}
	}

	if (!Player)
	{
		return;
	}

	const float DistanceToPlayer = FVector::Dist2D(GetActorLocation(), Player->GetActorLocation());

	switch (State)
	{
	case EEmberZombieState::Attack:
	{
		AttackTimer -= DeltaSeconds;
		if (AttackTimer <= 0.f)
		{
			// 前摇结束才判定，玩家有窗口可以躲
			if (DistanceToPlayer <= AttackRange + 20.f && Player->GetHealth())
			{
				Player->GetHealth()->ApplyHit(AttackDamage, InfectionPerBite);
			}
			CooldownLeft = AttackCooldown;
			State = EEmberZombieState::Chase;
		}
		break;
	}

	case EEmberZombieState::Chase:
	{
		if (DistanceToPlayer <= AttackRange && CooldownLeft <= 0.f && bCanAttack)
		{
			State = EEmberZombieState::Attack;
			AttackTimer = WindupSeconds;
		}
		else
		{
			MoveTowards(LastKnownLocation, ChaseSpeed, DeltaSeconds);
		}
		break;
	}

	case EEmberZombieState::Alert:
	{
		MoveTowards(LastKnownLocation, AlertSpeed, DeltaSeconds);
		break;
	}

	default:
	{
		// 游荡：慢慢挪，靠近了换目标
		if (FVector::Dist2D(GetActorLocation(), WanderTarget) < 60.f)
		{
			WanderTarget = GetActorLocation() + FVector(
				FMath::FRandRange(-400.f, 400.f),
				FMath::FRandRange(-400.f, 400.f),
				0.f);
		}
		MoveTowards(WanderTarget, IdleSpeed, DeltaSeconds);
		break;
	}
	}
}

void AEmberZombie::MoveTowards(const FVector& Target, float Speed, float DeltaSeconds)
{
	const FVector Direction = (Target - GetActorLocation()).GetSafeNormal2D();
	if (Direction.IsNearlyZero())
	{
		return;
	}

	GetCharacterMovement()->MaxWalkSpeed = Speed;
	AddMovementInput(Direction, 1.f);
}

void AEmberZombie::ReceiveMeleeHit(float Damage, const FVector& FromLocation, float Knockback)
{
	if (State == EEmberZombieState::Dead)
	{
		return;
	}

	HP -= FMath::Max(0.f, Damage);
	if (HP <= 0.f)
	{
		Die();
		return;
	}

	const FVector KnockDir = (GetActorLocation() - FromLocation).GetSafeNormal2D();
	LaunchCharacter(KnockDir * Knockback * 3.f + FVector(0.f, 0.f, 120.f), true, false);

	// 不是每一刀都能打断，避免“站桩无限连”
	if (FMath::FRand() < 0.65f)
	{
		State = EEmberZombieState::Stagger;
		StaggerLeft = StaggerSeconds;
		bHasTarget = true;
		LastKnownLocation = FromLocation;
	}
	else if (State == EEmberZombieState::Idle)
	{
		State = EEmberZombieState::Alert;
		bHasTarget = true;
		LastKnownLocation = FromLocation;
	}
}

void AEmberZombie::Die()
{
	State = EEmberZombieState::Dead;
	GetCharacterMovement()->DisableMovement();
	GetCapsuleComponent()->SetCollisionEnabled(ECollisionEnabled::NoCollision);
	SetLifeSpan(8.f);
}
