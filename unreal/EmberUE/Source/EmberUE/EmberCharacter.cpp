#include "EmberCharacter.h"
#include "EmberHealthComponent.h"
#include "EmberMeleeComponent.h"
#include "EmberLootComponent.h"
#include "EmberNoiseSubsystem.h"

#include "Camera/CameraComponent.h"
#include "Components/CapsuleComponent.h"
#include "Components/InputComponent.h"
#include "GameFramework/CharacterMovementComponent.h"
#include "GameFramework/Controller.h"
#include "GameFramework/PlayerController.h"
#include "GameFramework/SpringArmComponent.h"
#include "Engine/World.h"
#include "Engine/Engine.h"

AEmberCharacter::AEmberCharacter()
{
	PrimaryActorTick.bCanEverTick = true;

	GetCapsuleComponent()->InitCapsuleSize(34.f, 88.f);

	bUseControllerRotationPitch = false;
	bUseControllerRotationYaw = true;
	bUseControllerRotationRoll = false;

	UCharacterMovementComponent* Move = GetCharacterMovement();
	Move->bOrientRotationToMovement = false;
	Move->NavAgentProps.bCanCrouch = true;
	Move->MaxWalkSpeed = WalkSpeed;
	Move->MaxWalkSpeedCrouched = CrouchSpeed;
	Move->JumpZVelocity = 0.f;
	Move->AirControl = 0.15f;

	CameraBoom = CreateDefaultSubobject<USpringArmComponent>(TEXT("CameraBoom"));
	CameraBoom->SetupAttachment(RootComponent);
	CameraBoom->TargetArmLength = 280.f;
	CameraBoom->bUsePawnControlRotation = true;
	CameraBoom->SocketOffset = FVector(0.f, 64.f, 74.f);
	CameraBoom->bEnableCameraLag = true;
	CameraBoom->CameraLagSpeed = 12.f;

	FollowCamera = CreateDefaultSubobject<UCameraComponent>(TEXT("FollowCamera"));
	FollowCamera->SetupAttachment(CameraBoom, USpringArmComponent::SocketName);
	FollowCamera->bUsePawnControlRotation = false;
	FollowCamera->FieldOfView = 90.f;

	Health = CreateDefaultSubobject<UEmberHealthComponent>(TEXT("Health"));
	Melee = CreateDefaultSubobject<UEmberMeleeComponent>(TEXT("Melee"));
}

void AEmberCharacter::BeginPlay()
{
	Super::BeginPlay();

	if (Health)
	{
		Health->OnDeath.AddDynamic(this, &AEmberCharacter::HandleDeath);
	}

	if (APlayerController* PC = Cast<APlayerController>(GetController()))
	{
		PC->bShowMouseCursor = false;
		PC->SetInputMode(FInputModeGameOnly());
	}
}

void AEmberCharacter::SetupPlayerInputComponent(UInputComponent* PlayerInputComponent)
{
	Super::SetupPlayerInputComponent(PlayerInputComponent);
	if (!PlayerInputComponent)
	{
		return;
	}

	PlayerInputComponent->BindAxis(TEXT("MoveForward"), this, &AEmberCharacter::MoveForward);
	PlayerInputComponent->BindAxis(TEXT("MoveRight"), this, &AEmberCharacter::MoveRight);
	PlayerInputComponent->BindAxis(TEXT("Turn"), this, &AEmberCharacter::TurnInput);
	PlayerInputComponent->BindAxis(TEXT("LookUp"), this, &AEmberCharacter::LookUpInput);

	PlayerInputComponent->BindAction(TEXT("Attack"), IE_Pressed, this, &AEmberCharacter::OnAttackPressed);
	PlayerInputComponent->BindAction(TEXT("Dodge"), IE_Pressed, this, &AEmberCharacter::OnDodgePressed);
	PlayerInputComponent->BindAction(TEXT("Interact"), IE_Pressed, this, &AEmberCharacter::OnInteractPressed);
	PlayerInputComponent->BindAction(TEXT("Sprint"), IE_Pressed, this, &AEmberCharacter::OnSprintPressed);
	PlayerInputComponent->BindAction(TEXT("Sprint"), IE_Released, this, &AEmberCharacter::OnSprintReleased);
	PlayerInputComponent->BindAction(TEXT("CrouchToggle"), IE_Pressed, this, &AEmberCharacter::OnCrouchToggle);
	PlayerInputComponent->BindAction(TEXT("UseBandage"), IE_Pressed, this, &AEmberCharacter::OnBandage);
	PlayerInputComponent->BindAction(TEXT("UseAntibiotic"), IE_Pressed, this, &AEmberCharacter::OnAntibiotic);
}

void AEmberCharacter::Tick(float DeltaSeconds)
{
	Super::Tick(DeltaSeconds);

	DodgeCooldownLeft = FMath::Max(0.f, DodgeCooldownLeft - DeltaSeconds);
	IframeLeft = FMath::Max(0.f, IframeLeft - DeltaSeconds);

	// 攻击时降速，让“挥空”有代价
	const bool bAttacking = Melee && Melee->GetPhase() != EEmberMeleePhase::Idle;
	GetCharacterMovement()->MaxWalkSpeed = bAttacking
		? WalkSpeed * 0.42f
		: (bSprinting ? SprintSpeed : WalkSpeed);

	if (!bDead)
	{
		UpdateFootsteps(DeltaSeconds);
	}
}

void AEmberCharacter::MoveForward(float Value)
{
	LastMoveInput.Y = Value;
	if (Controller && !FMath::IsNearlyZero(Value))
	{
		const FRotator YawRotation(0.f, Controller->GetControlRotation().Yaw, 0.f);
		AddMovementInput(FRotationMatrix(YawRotation).GetUnitAxis(EAxis::X), Value);
	}
}

void AEmberCharacter::MoveRight(float Value)
{
	LastMoveInput.X = Value;
	if (Controller && !FMath::IsNearlyZero(Value))
	{
		const FRotator YawRotation(0.f, Controller->GetControlRotation().Yaw, 0.f);
		AddMovementInput(FRotationMatrix(YawRotation).GetUnitAxis(EAxis::Y), Value);
	}
}

void AEmberCharacter::TurnInput(float Value)
{
	AddControllerYawInput(Value);
}

void AEmberCharacter::LookUpInput(float Value)
{
	AddControllerPitchInput(Value);
}

void AEmberCharacter::OnAttackPressed()
{
	if (bDead || !Melee)
	{
		return;
	}

	Melee->TryStartAttack();
}

void AEmberCharacter::OnDodgePressed()
{
	if (bDead || !Melee || DodgeCooldownLeft > 0.f)
	{
		return;
	}

	if (!Melee->SpendStamina(DodgeStaminaCost))
	{
		return;
	}

	FVector Direction = GetActorForwardVector();
	if (LastMoveInput.SizeSquared() > 0.05f && Controller)
	{
		const FRotator YawRotation(0.f, Controller->GetControlRotation().Yaw, 0.f);
		const FVector Forward = FRotationMatrix(YawRotation).GetUnitAxis(EAxis::X);
		const FVector Right = FRotationMatrix(YawRotation).GetUnitAxis(EAxis::Y);
		Direction = (Forward * LastMoveInput.Y + Right * LastMoveInput.X).GetSafeNormal();
	}

	LaunchCharacter(Direction * DodgeStrength, true, false);

	if (Health)
	{
		Health->GrantImmunity(DodgeIframeSeconds);
	}

	IframeLeft = DodgeIframeSeconds;
	DodgeCooldownLeft = DodgeCooldownSeconds;

	if (UEmberNoiseSubsystem* Noise = GetWorld() ? GetWorld()->GetSubsystem<UEmberNoiseSubsystem>() : nullptr)
	{
		Noise->EmitNoise(GetActorLocation(), 1.4f, this);
	}
}

void AEmberCharacter::OnInteractPressed()
{
	if (bDead || !FollowCamera)
	{
		return;
	}

	const FVector Start = FollowCamera->GetComponentLocation();
	const FVector End = Start + FollowCamera->GetForwardVector() * InteractDistance;

	FHitResult Hit;
	FCollisionQueryParams Params(SCENE_QUERY_STAT(EmberInteract), false, this);
	if (!GetWorld()->LineTraceSingleByChannel(Hit, Start, End, ECC_Visibility, Params))
	{
		return;
	}

	AActor* HitActor = Hit.GetActor();
	if (!HitActor)
	{
		return;
	}

	if (UEmberLootComponent* Loot = HitActor->FindComponentByClass<UEmberLootComponent>())
	{
		TArray<FEmberItem> Items;
		const bool bAtNight = false; // 由 GameMode 在真实版本里提供当前时段；此处先用白昼权重
		if (Loot->Search(bAtNight, Items))
		{
			FString Text = FString::Printf(TEXT("翻出 %d 件："), Items.Num());
			for (const FEmberItem& Item : Items)
			{
				Text += TEXT(" ") + Item.DisplayName;
			}
			if (GEngine)
			{
				GEngine->AddOnScreenDebugMessage(-1, 4.f, FColor::Yellow, Text);
			}

			if (UEmberNoiseSubsystem* Noise = GetWorld()->GetSubsystem<UEmberNoiseSubsystem>())
			{
				Noise->EmitNoise(HitActor->GetActorLocation(), 3.f, this);
			}
		}
		else if (GEngine)
		{
			GEngine->AddOnScreenDebugMessage(-1, 2.f, FColor::Silver, TEXT("这个容器已经翻过了。"));
		}
	}
}

void AEmberCharacter::OnSprintPressed()
{
	if (bDead)
	{
		return;
	}

	bSprinting = true;
	if (bIsCrouched)
	{
		UnCrouch();
	}
}

void AEmberCharacter::OnSprintReleased()
{
	bSprinting = false;
}

void AEmberCharacter::OnCrouchToggle()
{
	if (bDead)
	{
		return;
	}

	if (bIsCrouched)
	{
		UnCrouch();
	}
	else
	{
		Crouch();
	}
}

void AEmberCharacter::OnBandage()
{
	if (bDead || !Health)
	{
		return;
	}

	const bool bOk = Health->UseBandage();
	if (GEngine)
	{
		GEngine->AddOnScreenDebugMessage(-1, 2.f, bOk ? FColor::Green : FColor::Silver,
			bOk ? TEXT("缠上绷带") : TEXT("没有绷带，或血是满的"));
	}
}

void AEmberCharacter::OnAntibiotic()
{
	if (bDead || !Health)
	{
		return;
	}

	const bool bOk = Health->UseAntibiotic();
	if (GEngine)
	{
		GEngine->AddOnScreenDebugMessage(-1, 2.f, bOk ? FColor::Green : FColor::Silver,
			bOk ? TEXT("抗生素压住了感染") : TEXT("没有抗生素"));
	}
}

void AEmberCharacter::HandleDeath(AActor* DeadActor, bool bTurned)
{
	bDead = true;
	bSprinting = false;

	GetCharacterMovement()->DisableMovement();
	GetCapsuleComponent()->SetCollisionEnabled(ECollisionEnabled::NoCollision);

	if (GEngine)
	{
		GEngine->AddOnScreenDebugMessage(-1, 8.f, FColor::Red,
			bTurned ? TEXT("感染到了尽头。你不再是你。") : TEXT("你倒下了。"));
	}
}

void AEmberCharacter::UpdateFootsteps(float DeltaSeconds)
{
	const float Speed2D = GetVelocity().Size2D();
	if (Speed2D < 12.f)
	{
		StepTimer = 0.f;
		return;
	}

	StepTimer -= DeltaSeconds;
	if (StepTimer > 0.f)
	{
		return;
	}

	const bool bCrouched = bIsCrouched;
	StepTimer = bCrouched ? 0.86f : (bSprinting ? 0.32f : 0.52f);

	const float Loudness = bCrouched ? CrouchLoudness : (bSprinting ? SprintLoudness : WalkLoudness);
	if (UEmberNoiseSubsystem* Noise = GetWorld() ? GetWorld()->GetSubsystem<UEmberNoiseSubsystem>() : nullptr)
	{
		Noise->EmitNoise(GetActorLocation(), Loudness, this);
	}
}
