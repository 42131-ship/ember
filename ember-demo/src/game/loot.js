import { Rng, weightedPick } from '../core/rng.js';

// 容器类型 → 保底物 + 允许类别（硬约束：动态爆率只在类别内部调权重）
export const CONTAINER_TYPES = {
  kitchen: { label: '厨房橱柜', base: 'can', cats: ['food', 'meds', 'scrap'], secure: false },
  fridge: { label: '冰箱', base: 'water', cats: ['food', 'meds'], secure: false },
  shelf: { label: '便利店货架', base: 'can', cats: ['food', 'scrap', 'keepsake'], secure: false },
  desk: { label: '办公桌抽屉', base: 'note', cats: ['intel', 'scrap', 'tools'], secure: false },
  locker: { label: '更衣柜', base: 'cloth', cats: ['scrap', 'melee', 'keepsake'], secure: false },
  trunk: { label: '后备箱', base: 'cloth', cats: ['fuel', 'tools', 'ammo', 'scrap'], secure: false },
  medkit: { label: '急救箱', base: 'bandage', cats: ['meds'], secure: true },
  pharmacy: { label: '药房货架', base: 'patch', cats: ['meds', 'tools'], secure: false },
  toolbox: { label: '工具柜', base: 'metal', cats: ['tools', 'scrap', 'melee'], secure: true },
  crate: { label: '军用板条箱', base: 'metal', cats: ['tools', 'meds', 'ammo', 'fuel', 'scrap'], secure: true },
  dumpster: { label: '垃圾桶', base: 'cloth', cats: ['scrap', 'keepsake', 'food'], secure: false }
};

const RARITY_ORDER = ['L1', 'L2', 'L3', 'L4', 'L5'];

export function createLootRuntime(seed) {
  return {
    rng: new Rng(seed),
    pity: 0,
    l4Gap: 0,
    l5Used: 0,
    recent: new Map()
  };
}

export function resetPhaseLoot(rt) {
  rt.l5Used = 0;
  rt.recent.clear();
}

function pickRarity(rt, cfg, ctx) {
  if (rt.l4Gap >= cfg.hardPityContainers) return 'L4';

  const w = { ...cfg.rarityWeights };
  const boost = 1 + cfg.pityBoostPerContainer * rt.pity;
  w.L3 *= boost;
  w.L4 *= boost;

  if (ctx.night) {
    for (const key of Object.keys(cfg.nightRarityMul || {})) w[key] *= cfg.nightRarityMul[key];
  }
  if (ctx.needCat) {
    for (const key of Object.keys(cfg.needRarityMul || {})) w[key] *= cfg.needRarityMul[key];
  }
  if (rt.l5Used >= cfg.l5PerPhase) w.L5 = 0;

  return weightedPick(rt.rng, Object.entries(w));
}

function pickItem(rt, cfg, items, cats, rarity, zoneWeights) {
  const pool = items.filter((it) => cats.includes(it.cat) && it.rarity === rarity);
  const pool2 = pool.length
    ? pool
    : items.filter((it) => cats.includes(it.cat) && RARITY_ORDER.indexOf(it.rarity) <= RARITY_ORDER.indexOf(rarity));
  const finalPool = pool2.length ? pool2 : items.filter((it) => cats.includes(it.cat));
  if (!finalPool.length) return null;

  const pairs = finalPool.map((it) => {
    const zoneMul = (zoneWeights && zoneWeights[it.cat]) || 1;
    const dupeMul = rt.recent.has(it.id) ? cfg.recentDupeMul : 1;
    return [it, zoneMul * dupeMul];
  });
  return weightedPick(rt.rng, pairs);
}

/**
 * 六层掉落：保底槽 → 区域权重 → 稀缺度PRD → 个人运势 → 世界状态 → 硬保底
 * 返回 { items, rarity }，items[0] 恒为保底物（不参与随机）。
 */
export function rollContainer(container, ctx) {
  const { items, cfg } = ctx;
  const type = CONTAINER_TYPES[container.type] || CONTAINER_TYPES.crate;
  const rt = ctx.rt || createLootRuntime(1);
  const zoneWeights = ctx.zoneWeights || null;

  const baseItem = items.find((it) => it.id === type.base) || items[0];
  const result = [baseItem];

  // 随机槽数量：0/1/2，受运势影响
  const [p0, p1, p2] = cfg.slotWeights;
  const pityShift = Math.min(rt.pity * cfg.pitySlotBoost, 0.2);
  let slotCount = weightedPick(rt.rng, [
    [0, Math.max(5, p0 - pityShift * 100)],
    [1, p1],
    [2, p2 + pityShift * 100]
  ]);
  // 硬保底触发时必须至少开一个随机槽，否则保底形同虚设
  if (rt.l4Gap >= cfg.hardPityContainers && slotCount < 1) slotCount = 1;

  let bestRarity = 'L1';
  for (let i = 0; i < slotCount; i++) {
    const rarity = pickRarity(rt, cfg, ctx);
    if (RARITY_ORDER.indexOf(rarity) > RARITY_ORDER.indexOf(bestRarity)) bestRarity = rarity;
    const item = pickItem(rt, cfg, items, type.cats, rarity, zoneWeights);
    if (item) {
      result.push(item);
      rt.recent.set(item.id, true);
    }
  }

  // 运势账本与硬保底推进
  if (RARITY_ORDER.indexOf(bestRarity) >= 2) rt.pity = 0;
  else rt.pity = Math.min(rt.pity + 1, cfg.pityMax);

  if (bestRarity === 'L4' || bestRarity === 'L5') rt.l4Gap = 0;
  else rt.l4Gap += 1;

  if (bestRarity === 'L5') rt.l5Used += 1;

  return { items: result, rarity: bestRarity };
}

export function containerTypeInfo(type) {
  return CONTAINER_TYPES[type] || CONTAINER_TYPES.crate;
}
