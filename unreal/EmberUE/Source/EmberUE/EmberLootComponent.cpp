#include "EmberLootComponent.h"

namespace
{
	struct FContainerRule
	{
		FName Type;
		FName BaseItem;
		TArray<EEmberLootCategory> Categories;
	};

	const TArray<FContainerRule>& GetRules()
	{
		static const TArray<FContainerRule> Rules = []
		{
			TArray<FContainerRule> Out;

			FContainerRule Shelf;
			Shelf.Type = TEXT("shelf");
			Shelf.BaseItem = TEXT("can");
			Shelf.Categories = { EEmberLootCategory::Food, EEmberLootCategory::Scrap, EEmberLootCategory::Keepsake };
			Out.Add(Shelf);

			FContainerRule Fridge;
			Fridge.Type = TEXT("fridge");
			Fridge.BaseItem = TEXT("water");
			Fridge.Categories = { EEmberLootCategory::Food, EEmberLootCategory::Meds };
			Out.Add(Fridge);

			FContainerRule Kitchen;
			Kitchen.Type = TEXT("kitchen");
			Kitchen.BaseItem = TEXT("can");
			Kitchen.Categories = { EEmberLootCategory::Food, EEmberLootCategory::Meds, EEmberLootCategory::Scrap };
			Out.Add(Kitchen);

			FContainerRule Desk;
			Desk.Type = TEXT("desk");
			Desk.BaseItem = TEXT("note");
			Desk.Categories = { EEmberLootCategory::Intel, EEmberLootCategory::Scrap, EEmberLootCategory::Tools };
			Out.Add(Desk);

			FContainerRule Locker;
			Locker.Type = TEXT("locker");
			Locker.BaseItem = TEXT("cloth");
			Locker.Categories = { EEmberLootCategory::Scrap, EEmberLootCategory::Melee, EEmberLootCategory::Keepsake };
			Out.Add(Locker);

			FContainerRule Trunk;
			Trunk.Type = TEXT("trunk");
			Trunk.BaseItem = TEXT("cloth");
			Trunk.Categories = { EEmberLootCategory::Fuel, EEmberLootCategory::Tools, EEmberLootCategory::Ammo, EEmberLootCategory::Scrap };
			Out.Add(Trunk);

			FContainerRule Medkit;
			Medkit.Type = TEXT("medkit");
			Medkit.BaseItem = TEXT("bandage");
			Medkit.Categories = { EEmberLootCategory::Meds };
			Out.Add(Medkit);

			FContainerRule Pharmacy;
			Pharmacy.Type = TEXT("pharmacy");
			Pharmacy.BaseItem = TEXT("patch");
			Pharmacy.Categories = { EEmberLootCategory::Meds, EEmberLootCategory::Tools };
			Out.Add(Pharmacy);

			FContainerRule Toolbox;
			Toolbox.Type = TEXT("toolbox");
			Toolbox.BaseItem = TEXT("metal");
			Toolbox.Categories = { EEmberLootCategory::Tools, EEmberLootCategory::Scrap, EEmberLootCategory::Melee };
			Out.Add(Toolbox);

			FContainerRule Crate;
			Crate.Type = TEXT("crate");
			Crate.BaseItem = TEXT("metal");
			Crate.Categories = { EEmberLootCategory::Tools, EEmberLootCategory::Meds, EEmberLootCategory::Ammo, EEmberLootCategory::Fuel, EEmberLootCategory::Scrap };
			Out.Add(Crate);

			FContainerRule Dumpster;
			Dumpster.Type = TEXT("dumpster");
			Dumpster.BaseItem = TEXT("cloth");
			Dumpster.Categories = { EEmberLootCategory::Scrap, EEmberLootCategory::Keepsake, EEmberLootCategory::Food };
			Out.Add(Dumpster);

			return Out;
		}();

		return Rules;
	}
}

UEmberLootComponent::UEmberLootComponent()
{
	PrimaryComponentTick.bCanEverTick = false;
	Rng.Initialize(FMath::Rand());
}

void UEmberLootComponent::BeginPlay()
{
	Super::BeginPlay();
	BuildCatalog();
	ResolveRules();
	Rng.Initialize(static_cast<int32>(GetTypeHash(GetOwner() ? GetOwner()->GetFName() : FName(TEXT("loot")))));
}

void UEmberLootComponent::ResolveRules()
{
	BaseItemId = TEXT("cloth");
	AllowedCategories = { EEmberLootCategory::Scrap };

	for (const FContainerRule& Rule : GetRules())
	{
		if (Rule.Type == ContainerType)
		{
			BaseItemId = Rule.BaseItem;
			AllowedCategories = Rule.Categories;
			break;
		}
	}
}

void UEmberLootComponent::BuildCatalog()
{
	auto Add = [this](const TCHAR* Id, const TCHAR* Name, EEmberLootCategory Cat, EEmberRarity Rarity, int32 Value)
	{
		FEmberItem Item;
		Item.Id = FName(Id);
		Item.DisplayName = Name;
		Item.Category = Cat;
		Item.Rarity = Rarity;
		Item.Value = Value;
		Catalog.Add(Item);
	};

	Add(TEXT("can"), TEXT("罐头"), EEmberLootCategory::Food, EEmberRarity::L1, 1);
	Add(TEXT("water"), TEXT("瓶装水"), EEmberLootCategory::Food, EEmberRarity::L1, 1);
	Add(TEXT("biscuit"), TEXT("压缩饼干"), EEmberLootCategory::Food, EEmberRarity::L2, 2);
	Add(TEXT("nutri"), TEXT("医用营养液"), EEmberLootCategory::Food, EEmberRarity::L3, 5);

	Add(TEXT("patch"), TEXT("创可贴"), EEmberLootCategory::Meds, EEmberRarity::L1, 1);
	Add(TEXT("bandage"), TEXT("绷带"), EEmberLootCategory::Meds, EEmberRarity::L2, 2);
	Add(TEXT("painkiller"), TEXT("止痛药"), EEmberLootCategory::Meds, EEmberRarity::L2, 2);
	Add(TEXT("antibiotic"), TEXT("抗生素"), EEmberLootCategory::Meds, EEmberRarity::L3, 5);
	Add(TEXT("serum"), TEXT("血清"), EEmberLootCategory::Meds, EEmberRarity::L4, 12);
	Add(TEXT("vaccine"), TEXT("疫苗样本"), EEmberLootCategory::Meds, EEmberRarity::L5, 30);

	Add(TEXT("cloth"), TEXT("破布"), EEmberLootCategory::Scrap, EEmberRarity::L1, 1);
	Add(TEXT("metal"), TEXT("废金属"), EEmberLootCategory::Scrap, EEmberRarity::L1, 1);
	Add(TEXT("battery"), TEXT("电池"), EEmberLootCategory::Scrap, EEmberRarity::L2, 2);
	Add(TEXT("circuit"), TEXT("电路板"), EEmberLootCategory::Scrap, EEmberRarity::L2, 2);
	Add(TEXT("powder"), TEXT("火药"), EEmberLootCategory::Scrap, EEmberRarity::L3, 5);

	Add(TEXT("tape"), TEXT("胶带"), EEmberLootCategory::Tools, EEmberRarity::L2, 2);
	Add(TEXT("torch"), TEXT("手电"), EEmberLootCategory::Tools, EEmberRarity::L2, 2);
	Add(TEXT("crowbar"), TEXT("撬棍"), EEmberLootCategory::Tools, EEmberRarity::L3, 5);
	Add(TEXT("hazmat"), TEXT("防化服"), EEmberLootCategory::Tools, EEmberRarity::L4, 12);

	Add(TEXT("pipe"), TEXT("钢管"), EEmberLootCategory::Melee, EEmberRarity::L1, 1);
	Add(TEXT("axe"), TEXT("消防斧"), EEmberLootCategory::Melee, EEmberRarity::L2, 2);
	Add(TEXT("hero_melee"), TEXT("退役撬棍"), EEmberLootCategory::Melee, EEmberRarity::L4, 12);

	Add(TEXT("pistol_ammo"), TEXT("手枪弹"), EEmberLootCategory::Ammo, EEmberRarity::L2, 2);
	Add(TEXT("rifle_ammo"), TEXT("步枪弹"), EEmberLootCategory::Ammo, EEmberRarity::L3, 5);
	Add(TEXT("sniper_ammo"), TEXT("重狙弹"), EEmberLootCategory::Ammo, EEmberRarity::L4, 12);

	Add(TEXT("photo"), TEXT("旧照片"), EEmberLootCategory::Keepsake, EEmberRarity::L1, 1);
	Add(TEXT("doll"), TEXT("玩偶"), EEmberLootCategory::Keepsake, EEmberRarity::L2, 2);
	Add(TEXT("ring"), TEXT("婚戒"), EEmberLootCategory::Keepsake, EEmberRarity::L3, 5);

	Add(TEXT("note"), TEXT("便签"), EEmberLootCategory::Intel, EEmberRarity::L2, 2);
	Add(TEXT("diary"), TEXT("日记"), EEmberLootCategory::Intel, EEmberRarity::L3, 5);
	Add(TEXT("military_file"), TEXT("军方文件"), EEmberLootCategory::Intel, EEmberRarity::L4, 12);
	Add(TEXT("truth_file"), TEXT("真相文件"), EEmberLootCategory::Intel, EEmberRarity::L5, 30);

	Add(TEXT("fuel_can"), TEXT("燃料罐"), EEmberLootCategory::Fuel, EEmberRarity::L2, 2);
	Add(TEXT("gasoline"), TEXT("汽油"), EEmberLootCategory::Fuel, EEmberRarity::L3, 5);
	Add(TEXT("vehicle_blueprint"), TEXT("载具蓝图"), EEmberLootCategory::Fuel, EEmberRarity::L4, 12);
}

EEmberRarity UEmberLootComponent::RollRarity(bool bAtNight)
{
	// 硬保底：连续 45 个容器不出 L4+ 就强制给一个
	if (L4Gap >= 45)
	{
		return EEmberRarity::L4;
	}

	float Weights[5] = { 40.f, 30.f, 18.f, 9.f, 3.f };

	// 个人运势（PRD）：越垫越高
	const float PityBoost = 1.f + 0.15f * Pity;
	Weights[2] *= PityBoost;
	Weights[3] *= PityBoost;

	if (bAtNight)
	{
		Weights[2] *= 1.15f;
		Weights[3] *= 1.2f;
		Weights[4] *= 1.25f;
	}

	// 阶段上限：每阶段最多 2 件 L5
	if (L5Used >= 2)
	{
		Weights[4] = 0.f;
	}

	float Total = 0.f;
	for (float W : Weights)
	{
		Total += W;
	}

	float Roll = Rng.FRandRange(0.f, Total);
	int32 Index = 0;
	for (int32 i = 0; i < 5; ++i)
	{
		Roll -= Weights[i];
		if (Roll <= 0.f)
		{
			Index = i;
			break;
		}
		Index = i;
	}

	return static_cast<EEmberRarity>(Index);
}

FEmberItem UEmberLootComponent::PickItem(EEmberRarity Rarity)
{
	TArray<const FEmberItem*> Exact;
	TArray<const FEmberItem*> Fallback;

	for (const FEmberItem& Item : Catalog)
	{
		if (!AllowedCategories.Contains(Item.Category))
		{
			continue;
		}

		if (Item.Rarity == Rarity)
		{
			Exact.Add(&Item);
		}
		else if (static_cast<uint8>(Item.Rarity) < static_cast<uint8>(Rarity))
		{
			Fallback.Add(&Item);
		}
	}

	const TArray<const FEmberItem*>& Pool = Exact.Num() > 0 ? Exact : Fallback;
	if (Pool.Num() > 0)
	{
		return *Pool[Rng.RandRange(0, Pool.Num() - 1)];
	}

	// 极端情况：类别下没有任何物品，退化为保底物
	for (const FEmberItem& Item : Catalog)
	{
		if (Item.Id == BaseItemId)
		{
			return Item;
		}
	}

	FEmberItem Empty;
	return Empty;
}

bool UEmberLootComponent::Search(bool bAtNight, TArray<FEmberItem>& OutItems)
{
	if (bSearched)
	{
		return false;
	}

	bSearched = true;

	// 保底槽：永远不空手
	for (const FEmberItem& Item : Catalog)
	{
		if (Item.Id == BaseItemId)
		{
			OutItems.Add(Item);
			break;
		}
	}

	// 随机槽数量：0/1/2
	const float SlotRoll = Rng.FRand();
	int32 SlotCount = SlotRoll < 0.25f ? 0 : SlotRoll < 0.75f ? 1 : 2;
	if (L4Gap >= 45 && SlotCount < 1)
	{
		SlotCount = 1;
	}

	EEmberRarity BestRarity = EEmberRarity::L1;
	for (int32 i = 0; i < SlotCount; ++i)
	{
		const EEmberRarity Rarity = RollRarity(bAtNight);
		if (static_cast<uint8>(Rarity) > static_cast<uint8>(BestRarity))
		{
			BestRarity = Rarity;
		}

		FEmberItem Item = PickItem(Rarity);
		if (!Item.Id.IsNone())
		{
			OutItems.Add(Item);
		}
	}

	// 运势与硬保底账本
	if (static_cast<uint8>(BestRarity) >= static_cast<uint8>(EEmberRarity::L3))
	{
		Pity = 0;
	}
	else
	{
		Pity = FMath::Min(Pity + 1, 6);
	}

	L4Gap = (BestRarity == EEmberRarity::L4 || BestRarity == EEmberRarity::L5) ? 0 : L4Gap + 1;
	if (BestRarity == EEmberRarity::L5)
	{
		L5Used += 1;
	}

	return true;
}
