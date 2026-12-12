#pragma once

#include "CoreMinimal.h"
#include "Components/ActorComponent.h"
#include "EmberTypes.h"
#include "EmberLootComponent.generated.h"

/**
 * 容器掉落：六层判定（保底槽 → 区域类别 → 稀缺度PRD → 个人运势 → 世界状态 → 硬保底）。
 * 一次性：搜过即永久为空，不因读档/过天刷新。
 */
UCLASS(ClassGroup = (Ember), meta = (BlueprintSpawnableComponent))
class UEmberLootComponent : public UActorComponent
{
	GENERATED_BODY()

public:
	UEmberLootComponent();

	virtual void BeginPlay() override;

	/** 搜刮。返回 false 表示已经搜过了 */
	bool Search(bool bAtNight, TArray<FEmberItem>& OutItems);

	UFUNCTION(BlueprintPure)
	bool IsSearched() const { return bSearched; }

	UFUNCTION(BlueprintPure)
	FString GetContainerLabel() const { return ContainerLabel; }

	void MarkSearchedBySave() { bSearched = true; }

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Loot")
	FName ContainerType = TEXT("shelf");

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Loot")
	FString ContainerLabel = TEXT("便利店货架");

	UPROPERTY(EditAnywhere, BlueprintReadWrite, Category = "Ember|Loot")
	bool bSecureContainer = false;

private:
	void BuildCatalog();
	void ResolveRules();
	EEmberRarity RollRarity(bool bAtNight);
	FEmberItem PickItem(EEmberRarity Rarity);

	UPROPERTY()
	TArray<FEmberItem> Catalog;

	UPROPERTY()
	TArray<EEmberLootCategory> AllowedCategories;

	UPROPERTY()
	FName BaseItemId;

	UPROPERTY()
	bool bSearched = false;

	UPROPERTY()
	int32 Pity = 0;

	UPROPERTY()
	int32 L4Gap = 0;

	UPROPERTY()
	int32 L5Used = 0;

	FRandomStream Rng;
};
