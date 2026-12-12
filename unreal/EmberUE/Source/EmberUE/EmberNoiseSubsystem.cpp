#include "EmberNoiseSubsystem.h"
#include "Engine/World.h"

void UEmberNoiseSubsystem::Initialize(FSubsystemCollectionBase& Collection)
{
	Super::Initialize(Collection);
	Noises.Reserve(64);
}

void UEmberNoiseSubsystem::Deinitialize()
{
	Noises.Empty();
	Super::Deinitialize();
}

float UEmberNoiseSubsystem::Now() const
{
	const UWorld* World = GetWorld();
	return World ? World->GetTimeSeconds() : 0.f;
}

void UEmberNoiseSubsystem::EmitNoise(const FVector& Location, float Loudness, AActor* Source)
{
	if (Loudness <= 0.f)
	{
		return;
	}

	FEmberNoise Noise;
	Noise.Location = Location;
	Noise.Loudness = Loudness;
	Noise.Time = Now();
	Noise.Source = Source;
	Noises.Add(Noise);

	// 只保留近期噪音，避免无限增长
	if (Noises.Num() > 96)
	{
		Noises.RemoveAt(0, Noises.Num() - 96, EAllowShrinking::No);
	}
}

bool UEmberNoiseSubsystem::TryHearNoise(const FVector& ListenerLocation, float HearingScale, float MaxAgeSeconds, float NightMultiplier, FVector& OutLocation) const
{
	const float CurrentTime = Now();
	bool bHeard = false;
	float BestTime = -1.f;

	for (const FEmberNoise& Noise : Noises)
	{
		if (CurrentTime - Noise.Time > MaxAgeSeconds)
		{
			continue;
		}

		const float Radius = Noise.Loudness * HearingScale * FMath::Max(0.1f, NightMultiplier);
		const float Distance = FVector::Dist2D(Noise.Location, ListenerLocation);
		if (Distance > Radius)
		{
			continue;
		}

		// 同一时刻只追最新的一条
		if (Noise.Time > BestTime)
		{
			BestTime = Noise.Time;
			OutLocation = Noise.Location;
			bHeard = true;
		}
	}

	return bHeard;
}

void UEmberNoiseSubsystem::Prune(float MaxAgeSeconds)
{
	const float CurrentTime = Now();
	Noises.RemoveAll([CurrentTime, MaxAgeSeconds](const FEmberNoise& Noise)
	{
		return CurrentTime - Noise.Time > MaxAgeSeconds;
	});
}
