#include "EmberGameMode.h"
#include "EmberCharacter.h"
#include "EmberZombie.h"
#include "EmberNoiseSubsystem.h"

#include "EngineUtils.h"
#include "Engine/World.h"
#include "Engine/Engine.h"
#include "Kismet/GameplayStatics.h"

AEmberGameMode::AEmberGameMode()
{
	PrimaryActorTick.bCanEverTick = true;

	DefaultPawnClass = AEmberCharacter::StaticClass();

	// 四时段：与浏览器原型验证过的曲线一致
	FEmberDayPhase Dawn;
	Dawn.Id = TEXT("dawn");
	Dawn.Label = TEXT("拂晓");
	Dawn.EndAt = 0.08f;
	Dawn.Light = 0.55f;
	Dawn.Threat = 0.9f;

	FEmberDayPhase Day;
	Day.Id = TEXT("day");
	Day.Label = TEXT("白昼");
	Day.EndAt = 0.55f;
	Day.Light = 1.f;
	Day.Threat = 1.f;

	FEmberDayPhase Dusk;
	Dusk.Id = TEXT("dusk");
	Dusk.Label = TEXT("黄昏");
	Dusk.EndAt = 0.72f;
	Dusk.Light = 0.5f;
	Dusk.Threat = 1.2f;

	FEmberDayPhase Night;
	Night.Id = TEXT("night");
	Night.Label = TEXT("夜晚");
	Night.EndAt = 1.f;
	Night.Light = 0.18f;
	Night.Threat = 1.6f;

	Phases.Add(Dawn);
	Phases.Add(Day);
	Phases.Add(Dusk);
	Phases.Add(Night);
}

void AEmberGameMode::StartPlay()
{
	Super::StartPlay();

	Elapsed = 0.f;
	SpawnTimer = 45.f;
	Heat = 0.f;
	bDayEnded = false;
	CurrentPhaseId = TEXT("dawn");
	PhaseLabel = TEXT("拂晓");

	// 开局尸群：放在视线外，不让玩家一睁眼就被围
	SpawnHorde(InitialZombies, 1100.f, 1700.f);
}

void AEmberGameMode::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);

	if (bDayEnded)
	{
		return;
	}

	Elapsed += DeltaSeconds;
	UpdateClock();
	UpdateDirector(DeltaSeconds);

	if (GEngine)
	{
		const float T01 = GetDayProgress();
		const int32 TotalMinutes = FMath::RoundToInt(T01 * 24.f * 60.f + 6.f * 60.f) % (24 * 60);
		const FString Clock = FString::Printf(TEXT("%02d:%02d"), TotalMinutes / 60, TotalMinutes % 60);
		const float Remaining = DayLengthSeconds - FMath::Fmod(Elapsed, DayLengthSeconds);

		GEngine->AddOnScreenDebugMessage(0, 0.f, FColor::White,
			FString::Printf(TEXT("%s  %s   本日剩余 %.0fs   尸潮热度 %.2f   存活 %d"),
				*PhaseLabel, *Clock, Remaining, Heat, CountAliveZombies()));
	}
}

void AEmberGameMode::UpdateClock()
{
	const float T01 = GetDayProgress();

	FName NewPhaseId = TEXT("night");
	FString NewLabel = TEXT("夜晚");
	float NewLight = 0.18f;
	float NewThreat = 1.6f;

	for (const FEmberDayPhase& Phase : Phases)
	{
		if (T01 <= Phase.EndAt)
		{
			NewPhaseId = Phase.Id;
			NewLabel = Phase.Label;
			NewLight = Phase.Light;
			NewThreat = Phase.Threat;
			break;
		}
	}

	if (NewPhaseId != CurrentPhaseId)
	{
		CurrentPhaseId = NewPhaseId;

		if (GEngine)
		{
			if (CurrentPhaseId == TEXT("dusk"))
			{
				GEngine->AddOnScreenDebugMessage(-1, 5.f, FColor::Orange, TEXT("光线在退。该往回走了。"));
			}
			else if (CurrentPhaseId == TEXT("night"))
			{
				GEngine->AddOnScreenDebugMessage(-1, 5.f, FColor::Red, TEXT("天黑了。它们开始动了。"));
			}
		}
	}

	PhaseLabel = NewLabel;
	CurrentLight = NewLight;
	CurrentThreat = NewThreat;
}

int32 AEmberGameMode::CountAliveZombies() const
{
	int32 Count = 0;
	for (TActorIterator<AEmberZombie> It(GetWorld()); It; ++It)
	{
		if (IsValid(*It) && !It->IsDead())
		{
			++Count;
		}
	}
	return Count;
}

void AEmberGameMode::UpdateDirector(float DeltaSeconds)
{
	// 热度：夜晚自然升高，白天回落；噪音会额外加压
	const bool bNight = IsNight();
	Heat += (bNight ? 0.28f : -0.055f) * DeltaSeconds;

	if (UEmberNoiseSubsystem* Noise = GetWorld()->GetSubsystem<UEmberNoiseSubsystem>())
	{
		Heat += FMath::Min(0.05f, Noise->GetNoiseCount() * 0.002f) * DeltaSeconds;
	}

	Heat = FMath::Clamp(Heat, 0.f, 1.f);

	SpawnTimer -= DeltaSeconds;
	if (SpawnTimer > 0.f)
	{
		return;
	}

	const int32 AliveCap = MaxAliveZombies + (bNight ? 3 : 0);
	if (CountAliveZombies() < AliveCap)
	{
		const int32 Count = FMath::RandRange(GroupSizeMin, GroupSizeMax);
		SpawnHorde(Count, 1200.f, 1800.f);

		if (Heat >= 0.7f && GEngine)
		{
			GEngine->AddOnScreenDebugMessage(-1, 4.f, FColor::Red, TEXT("尸潮开始聚集——找地方守，或者跑。"));
		}
	}

	// 夜晚刷新更密集
	const float Multiplier = (bNight ? 0.55f : 1.f) * (1.f - 0.4f * Heat);
	SpawnTimer = FMath::FRandRange(SpawnIntervalMin, SpawnIntervalMax) * FMath::Max(0.2f, Multiplier);
}

void AEmberGameMode::SpawnHorde(int32 Count, float MinRadius, float MaxRadius)
{
	UWorld* World = GetWorld();
	APawn* PlayerPawn = UGameplayStatics::GetPlayerPawn(this, 0);
	if (!World || !PlayerPawn)
	{
		return;
	}

	TSubclassOf<AEmberZombie> ClassToSpawn = ZombieClass ? ZombieClass : AEmberZombie::StaticClass();
	const FVector Base = PlayerPawn->GetActorLocation();

	for (int32 i = 0; i < Count; ++i)
	{
		const float Angle = FMath::FRandRange(0.f, 2.f * PI);
		const float Radius = FMath::FRandRange(MinRadius, MaxRadius);
		FVector Location = Base + FVector(FMath::Cos(Angle) * Radius, FMath::Sin(Angle) * Radius, 0.f);

		// 贴地：从上方打一条射线，避免半空生成
		FHitResult Ground;
		FCollisionQueryParams Params(SCENE_QUERY_STAT(EmberSpawnGround), false, PlayerPawn);
		const FVector TraceStart = Location + FVector(0.f, 0.f, 600.f);
		const FVector TraceEnd = Location - FVector(0.f, 0.f, 2000.f);
		if (World->LineTraceSingleByChannel(Ground, TraceStart, TraceEnd, ECC_Visibility, Params))
		{
			Location.Z = Ground.ImpactPoint.Z + 92.f;
		}
		else
		{
			Location.Z = Base.Z;
		}

		FActorSpawnParameters SpawnParams;
		SpawnParams.SpawnCollisionHandlingOverride = ESpawnActorCollisionHandlingMethod::AdjustIfPossibleButAlwaysSpawn;
		World->SpawnActor<AEmberZombie>(ClassToSpawn, Location, FRotator::ZeroRotator, SpawnParams);
	}
}

void AEmberGameMode::EndDay()
{
	if (bDayEnded)
	{
		return;
	}

	bDayEnded = true;

	if (GEngine)
	{
		GEngine->AddOnScreenDebugMessage(-1, 12.f, FColor::Cyan, TEXT("这一天结束了。"));
	}
}
