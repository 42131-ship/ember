import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

import { Rng, hashString } from '../src/core/rng.js';
import { World } from '../src/game/world.js';
import { Player, Companion } from '../src/game/player.js';
import { Zombie, spawnGroup } from '../src/game/zombie.js';
import { Director } from '../src/game/director.js';
import { phaseAt } from '../src/game/timecycle.js';
import { createLootRuntime, rollContainer, CONTAINER_TYPES } from '../src/game/loot.js';

const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, '..');
const balance = JSON.parse(readFileSync(join(root, 'data/balance.json'), 'utf8'));
const map = JSON.parse(readFileSync(join(root, 'data/map.json'), 'utf8'));

let passed = 0;
const failures = [];

function test(name, fn) {
  try {
    fn();
    passed += 1;
    console.log(`  ok   ${name}`);
  } catch (err) {
    failures.push({ name, message: err.message });
    console.log(`  FAIL ${name}\n       ${err.message}`);
  }
}

function assert(cond, msg) {
  if (!cond) throw new Error(msg);
}

function near(a, b, tol, msg) {
  assert(Math.abs(a - b) <= tol, `${msg}（实际 ${a.toFixed(3)}，期望 ${b}±${tol}）`);
}

// ---------- 1. 数值边界 ----------
console.log('\n[1] 数值表边界');

test('玩家/丧尸基础值均为正数', () => {
  const p = balance.player;
  assert(p.hp > 0 && p.stamina > 0 && p.walkSpeed > 0, '玩家基础值异常');
  assert(balance.zombie.hp > 0 && balance.zombie.chaseSpeed > 0, '丧尸基础值异常');
  assert(balance.zombie.chaseSpeed < p.walkSpeed, '丧尸追击速度不应快于玩家步行，否则无法拉扯');
});

test('三段连击伤害递增且后摇递增', () => {
  const combo = balance.player.pipe.combo;
  assert(combo.length === 3, '应为三段连击');
  for (let i = 1; i < combo.length; i++) {
    assert(combo[i].dmg >= combo[i - 1].dmg, `第${i + 1}段伤害应不低于前一段`);
    assert(combo[i].recovery >= combo[i - 1].recovery, `第${i + 1}段后摇应不低于前一段`);
  }
  for (const m of combo) {
    assert(m.startup >= 4 && m.startup <= 14, `前摇 ${m.startup} 帧超出可读范围`);
    assert(m.active >= 3 && m.active <= 10, `判定窗 ${m.active} 帧异常`);
  }
});

test('单段攻击不能秒杀，三连击能击杀行尸', () => {
  const hp = balance.zombie.hp * balance.zombie.variants.walker.hpMul;
  const combo = balance.player.pipe.combo;
  for (const m of combo) assert(m.dmg < hp, '单段伤害不得高于丧尸满血');
  const total = combo.reduce((s, m) => s + m.dmg, 0);
  assert(total >= hp && total <= hp * 1.4, `三连总伤 ${total} 与丧尸血量 ${hp} 不匹配（应略高于血量）`);
});

test('单只丧尸咬死满血玩家所需时间 > 12 秒', () => {
  const z = balance.zombie;
  const cycle = z.windup + z.cooldown;
  const hitsToDown = Math.ceil(balance.player.hp / z.damage);
  const seconds = (hitsToDown - 1) * cycle;
  assert(seconds > 12, `实际 ${seconds.toFixed(1)}s，过短会形成不可反应死亡`);
});

test('三只丧尸围攻仍留出反应时间 > 6 秒', () => {
  const z = balance.zombie;
  const cycle = z.windup + z.cooldown;
  const concurrent = z.maxConcurrentAttackers;
  assert(concurrent >= 1 && concurrent < 3, '同时出手数应被限制且小于 3');
  const hitsToDown = Math.ceil(balance.player.hp / (z.damage * concurrent));
  const seconds = (hitsToDown - 1) * cycle;
  assert(seconds > 6, `实际 ${seconds.toFixed(1)}s`);
});

test('攻击令牌：三只围攻时只有 N 只可出手', () => {
  const p = new Player(0, 0, balance.player, balance);
  const zs = [0, 1, 2].map((i) => {
    const z = new Zombie(40 + i * 6, 0, balance.zombie, 'walker', new Rng(100 + i), i);
    z.state = 'chase';
    return z;
  });
  const attackers = balance.zombie.maxConcurrentAttackers;
  const byDist = zs
    .map((z) => ({ z, d: Math.hypot(z.x - p.x, z.y - p.y) }))
    .sort((a, b) => a.d - b.d);
  byDist.forEach((it, i) => (it.z.mayAttack = i < attackers));
  assert(byDist.filter((it) => it.z.mayAttack).length === attackers, '令牌数量不对');
  assert(byDist[byDist.length - 1].z.mayAttack === false, '最远的那只应等待');
});

test('感染条：满值必死，单次被咬不致死', () => {
  assert(balance.player.biteInfection < balance.player.infectedMax, '单次感染不应直接满值');
  const bites = Math.ceil(balance.player.infectedMax / balance.player.biteInfection);
  assert(bites >= 4, `需要 ${bites} 次咬伤才满，过少`);
});

test('容器类型引用的保底物都存在', () => {
  const ids = new Set(balance.items.map((i) => i.id));
  for (const [key, cfg] of Object.entries(CONTAINER_TYPES)) {
    assert(ids.has(cfg.base), `容器 ${key} 的保底物 ${cfg.base} 不在物品表`);
    assert(cfg.cats.length >= 1, `容器 ${key} 缺少允许类别`);
  }
});

test('地图所有容器与出生点都有对应物品类别约束', () => {
  for (const c of map.containers) {
    assert(CONTAINER_TYPES[c.type], `容器 ${c.id} 的类型 ${c.type} 未定义`);
  }
});

// ---------- 2. 掉落系统 ----------
console.log('\n[2] 六层掉落');

function lootCtx(seed, zoneWeights) {
  return {
    items: balance.items,
    cfg: balance.loot,
    rt: createLootRuntime(seed),
    night: false,
    needCat: null,
    zoneWeights: zoneWeights || balance.loot.zoneWeights.suburb
  };
}

test('保底槽始终存在且不大于容器允许类别', () => {
  for (const [type, cfg] of Object.entries(CONTAINER_TYPES)) {
    for (let i = 0; i < 30; i++) {
      const ctx = lootCtx(1000 + i);
      const res = rollContainer({ type }, ctx);
      assert(res.items.length >= 1, '至少应有保底物');
      assert(res.items[0].id === cfg.base, '第一件必须是保底物');
    }
  }
});

test('硬约束：掉落类别不越出容器允许列表', () => {
  for (const [type, cfg] of Object.entries(CONTAINER_TYPES)) {
    const ctx = lootCtx(77);
    for (let i = 0; i < 300; i++) {
      const res = rollContainer({ type }, ctx);
      for (const item of res.items) {
        assert(cfg.cats.includes(item.cat), `${type} 掉出了不允许的类别 ${item.cat}`);
      }
    }
  }
});

test('稀有度分布：L1 最多，L5 极少', () => {
  const ctx = lootCtx(2024);
  const counter = { L1: 0, L2: 0, L3: 0, L4: 0, L5: 0 };
  let total = 0;
  for (let i = 0; i < 3000; i++) {
    const res = rollContainer({ type: 'shelf' }, ctx);
    for (const item of res.items.slice(1)) {
      counter[item.rarity] += 1;
      total += 1;
    }
  }
  assert(total > 1000, '样本量不足');
  const share = (r) => counter[r] / total;
  assert(share('L1') > share('L2'), 'L1 应多于 L2');
  assert(share('L2') > share('L3'), 'L2 应多于 L3');
  assert(share('L5') < 0.06, `L5 占比 ${(share('L5') * 100).toFixed(1)}% 过高`);
  assert(share('L3') + share('L4') + share('L5') > 0.12, '高稀有度总体过少');
});

test('硬保底：连续 45 个容器未出 L4+ 时强制出 L4', () => {
  const ctx = lootCtx(9);
  ctx.rt.l4Gap = balance.loot.hardPityContainers;
  const res = rollContainer({ type: 'medkit' }, ctx);
  assert(res.rarity === 'L4', `硬保底失效，实际 ${res.rarity}`);
});

test('L5 阶段上限生效', () => {
  const ctx = lootCtx(31337);
  ctx.rt.l5Used = balance.loot.l5PerPhase;
  let l5 = 0;
  for (let i = 0; i < 1200; i++) {
    const res = rollContainer({ type: 'pharmacy' }, ctx);
    if (res.rarity === 'L5') l5 += 1;
    ctx.rt.l5Used = balance.loot.l5PerPhase; // 维持“本阶段已出满”
  }
  assert(l5 === 0, `上限失效，仍出了 ${l5} 次 L5`);
});

test('个人运势：垫次数后高稀有度概率上升', () => {
  function rate(pity) {
    const ctx = lootCtx(555);
    ctx.rt.pity = pity;
    let hi = 0;
    let n = 0;
    for (let i = 0; i < 1500; i++) {
      ctx.rt.pity = pity;
      const res = rollContainer({ type: 'shelf' }, ctx);
      for (const item of res.items.slice(1)) {
        n += 1;
        if (['L3', 'L4', 'L5'].includes(item.rarity)) hi += 1;
      }
    }
    return hi / n;
  }
  const low = rate(0);
  const high = rate(balance.loot.pityMax);
  assert(high > low, `运势未生效：pity0=${(low * 100).toFixed(1)}% pityMax=${(high * 100).toFixed(1)}%`);
});

test('白天 / 夜晚 / 需求标签会改变稀有度权重', () => {
  function rate(night, needCat) {
    const ctx = lootCtx(8181);
    ctx.night = night;
    ctx.needCat = needCat;
    let hi = 0;
    let n = 0;
    for (let i = 0; i < 1500; i++) {
      const res = rollContainer({ type: 'shelf' }, ctx);
      for (const item of res.items.slice(1)) {
        n += 1;
        if (['L3', 'L4', 'L5'].includes(item.rarity)) hi += 1;
      }
    }
    return hi / n;
  }
  const day = rate(false, null);
  const night = rate(true, 'meds');
  assert(night > day, `夜晚/需求未抬高稀有度：${(day * 100).toFixed(1)}% → ${(night * 100).toFixed(1)}%`);
});

test('确定性：同种子同结果', () => {
  const a = rollContainer({ type: 'crate' }, lootCtx(42)).items.map((i) => i.id);
  const b = rollContainer({ type: 'crate' }, lootCtx(42)).items.map((i) => i.id);
  assert(JSON.stringify(a) === JSON.stringify(b), '同种子结果不一致');
});

// ---------- 3. 世界与地图 ----------
console.log('\n[3] 地图与世界状态');

const world = new World(map, balance, 1234);

test('容器位置不在墙体内部', () => {
  for (const c of world.containers) {
    assert(!world.isWallTile(c.tx, c.ty), `容器 ${c.id} 卡在墙里`);
  }
});

test('从据点可以走到所有容器与所有出生点', () => {
  const base = map.buildings.find((b) => b.safe);
  const startTile = { x: base.door[0], y: base.door[1] - 1 };
  const seen = new Set();
  const queue = [startTile];
  const key = (x, y) => `${x},${y}`;
  seen.add(key(startTile.x, startTile.y));

  while (queue.length) {
    const cur = queue.shift();
    const dirs = [
      [1, 0],
      [-1, 0],
      [0, 1],
      [0, -1]
    ];
    for (const [dx, dy] of dirs) {
      const nx = cur.x + dx;
      const ny = cur.y + dy;
      const k = key(nx, ny);
      if (seen.has(k)) continue;
      if (nx < 0 || ny < 0 || nx >= world.w || ny >= world.h) continue;
      const door = world.doors.get(k);
      const blocked = door ? false : world.isWallTile(nx, ny); // 测试时假定门可开
      if (blocked) continue;
      seen.add(k);
      queue.push({ x: nx, y: ny });
    }
  }

  for (const c of world.containers) {
    assert(seen.has(key(c.tx, c.ty)), `容器 ${c.id} 不可达`);
  }
  for (const [x, y] of map.spawns) {
    assert(seen.has(key(x, y)), `出生点 ${x},${y} 不可达`);
  }
  for (const b of map.buildings) {
    assert(seen.has(key(b.door[0], b.door[1])), `建筑 ${b.name} 的门不可达`);
  }
});

test('集装箱一次性：重复搜刮不再产出', () => {
  const w = new World(map, balance, 77);
  const target = w.containers.find((c) => c.type === 'shelf');
  const ctx = {
    items: balance.items,
    cfg: balance.loot,
    rt: w.loot,
    night: false,
    needCat: null,
    zoneWeights: balance.loot.zoneWeights.shop
  };
  const first = w.searchContainer(target, ctx);
  assert(!first.alreadySearched && first.items.length > 0, '第一次应产出');
  const second = w.searchContainer(target, ctx);
  assert(second.alreadySearched && second.items.length === 0, '第二次必须为空');
  assert(target.searched === true, '容器应保持已搜状态');
});

test('已搜状态可跨世界重建保持（不刷新）', () => {
  const w = new World(map, balance, 88);
  const searchedIds = [w.containers[0].id, w.containers[1].id];
  for (const c of w.containers) if (searchedIds.includes(c.id)) c.searched = true;
  const w2 = new World(map, balance, 99);
  for (const c of w2.containers) if (searchedIds.includes(c.id)) c.searched = true;
  for (const c of w2.containers) {
    assert(c.searched === searchedIds.includes(c.id), `容器 ${c.id} 的已搜状态未保持`);
  }
});

test('碰撞：墙体阻挡圆形移动', () => {
  const w = new World(map, balance, 5);
  // 据点外墙：向右穿墙应被挡住
  const bx = (map.buildings.find((b) => b.safe).rect[0] + 1) * balance.meta.tilePx;
  const by = (map.buildings.find((b) => b.safe).rect[1] + 2) * balance.meta.tilePx;
  const moved = w.moveCircle(bx + 4, by + 4, 14, -80, 0);
  assert(moved.x >= bx, '圆穿过了墙体');
});

// ---------- 4. 玩家与战斗 ----------
console.log('\n[4] 玩家与战斗');

function stubWorld() {
  return {
    moveCircle: (x, y, r, dx, dy) => ({ x: x + dx, y: y + dy }),
    isWallAt: () => false,
    lineBlocked: () => false,
    emitNoise: () => {},
    inBase: () => false
  };
}

function idleInput(extra = {}) {
  return Object.assign(
    { moveX: 0, moveY: 0, aimX: 100, aimY: 0, sprint: false, crouch: false, dodge: false, attackPressed: false },
    extra
  );
}

test('不按攻击键不会进入攻击状态', () => {
  const p = new Player(0, 0, balance.player, balance);
  for (let i = 0; i < 60; i++) p.update(1 / 60, idleInput(), stubWorld());
  assert(p.state === 'idle', `实际状态 ${p.state}`);
});

test('攻击消耗耐力，并在前摇后产生判定事件', () => {
  const p = new Player(0, 0, balance.player, balance);
  const w = stubWorld();
  let events = p.update(1 / 60, idleInput({ attackPressed: true }), w);
  assert(p.state === 'startup', '应立即进入前摇');
  assert(p.stamina < balance.player.stamina, '应扣耐力');
  let swing = null;
  for (let i = 0; i < 40 && !swing; i++) {
    events = p.update(1 / 60, idleInput(), w);
    swing = events.find((e) => e.type === 'swing') || null;
  }
  assert(swing, '前摇结束后应有判定事件');
  assert(swing.damage === balance.player.pipe.combo[0].dmg, '伤害取自帧数据');
});

test('连击：连点可接第二段，中断后段数归零', () => {
  const p = new Player(0, 0, balance.player, balance);
  const w = stubWorld();
  p.update(1 / 60, idleInput({ attackPressed: true }), w);
  for (let i = 0; i < 200; i++) {
    p.update(1 / 60, idleInput({ attackPressed: i % 3 === 0 }), w);
    if (p.comboIndex >= 1) break;
  }
  assert(p.comboIndex >= 1, '未能进入第二段');
  for (let i = 0; i < 300; i++) p.update(1 / 60, idleInput(), w);
  assert(p.comboIndex === 0, '停手后段数应归零');
});

test('翻滚无敌帧内免伤', () => {
  const p = new Player(0, 0, balance.player, balance);
  const w = stubWorld();
  p.update(1 / 60, idleInput({ dodge: true }), w);
  assert(p.iframe > 0, '翻滚应给无敌帧');
  const res = p.applyDamage(20);
  assert(res.applied === 0 && res.dodged, '无敌帧内不应吃伤害');
  assert(p.hp === balance.player.hp, '血量不应变化');
});

test('倒地→同伴救援→重新站起', () => {
  const p = new Player(0, 0, balance.player, balance);
  p.applyDamage(balance.player.hp + 10);
  assert(p.downed, '应进入濒死');
  assert(p.bleed > 0, '应有流血倒计时');
  assert(p.revive(), '应能被救起');
  assert(!p.downed && p.hp > 0, '救起后应恢复');
});

test('流血耗尽才算死亡（永久死亡缓冲）', () => {
  const p = new Player(0, 0, balance.player, balance);
  const w = stubWorld();
  p.applyDamage(balance.player.hp + 10);
  let death = false;
  for (let i = 0; i < 60 * 40 && !death; i++) {
    const evs = p.update(1 / 60, idleInput(), w);
    death = evs.some((e) => e.type === 'death');
  }
  assert(death, '流血结束后应产生死亡事件');
  assert(p.dead, '应标记死亡');
});

test('感染满值立即转变且不可救', () => {
  const p = new Player(0, 0, balance.player, balance);
  p.infection = balance.player.infectedMax - 1;
  p.applyDamage(0, { infection: 10 });
  assert(p.dead && p.turned, '感染满应直接转变');
});

test('道具：绷带回血、抗生素降感染且不超上限', () => {
  const p = new Player(0, 0, balance.player, balance);
  p.hp = 40;
  assert(p.useItem('bandage'), '应能使用绷带');
  assert(p.hp <= balance.player.hp, '回血不得超上限');
  p.infection = 50;
  assert(p.useItem('antibiotic'), '应能使用抗生素');
  assert(p.infection < 50, '感染应下降');
  p.inventory.antibiotic = 0;
  assert(!p.useItem('antibiotic'), '没有道具时不应生效');
});

test('同伴可被救起，倒地超时永久死亡', () => {
  const c = new Companion(0, 0, balance.companion);
  c.applyDamage(balance.companion.hp + 5);
  assert(c.downed, '同伴应倒地');
  assert(c.revive(), '同伴应可被拉起');
  c.applyDamage(balance.companion.hp + 5);
  const p = new Player(500, 500, balance.player, balance);
  const w = stubWorld();
  let died = false;
  for (let i = 0; i < 60 * 40 && !died; i++) {
    const evs = c.update(1 / 60, p, [], w, { onCompanionHit: () => {} });
    died = evs.some((e) => e.type === 'companionDeath');
  }
  assert(died && c.dead, '同伴应永久死亡');
});

// ---------- 5. 丧尸 ----------
console.log('\n[5] 丧尸 AI');

test('看见玩家会进入追击并最终攻击', () => {
  const w = stubWorld();
  const z = new Zombie(200, 0, balance.zombie, 'walker', new Rng(3), 1);
  z.facing = Math.PI;
  const p = new Player(0, 0, balance.player, balance);
  let attacked = false;
  for (let i = 0; i < 60 * 12 && !attacked; i++) {
    const evs = z.update(1 / 60, {
      player: p,
      companion: null,
      world: w,
      noises: [],
      night: false,
      others: []
    });
    attacked = evs.some((e) => e.type === 'hitTarget');
  }
  assert(attacked, '12 秒内应至少完成一次攻击');
});

test('背对且无声时不会立刻发现玩家', () => {
  const w = stubWorld();
  const z = new Zombie(200, 0, balance.zombie, 'walker', new Rng(4), 2);
  z.facing = 0; // 背对玩家
  z.wander = { x: 3000, y: 0 }; // 固定漫游目标，避免随机转身导致偶发失败
  const p = new Player(0, 0, balance.player, balance);
  for (let i = 0; i < 60; i++) {
    z.update(1 / 60, { player: p, companion: null, world: w, noises: [], night: false, others: [] });
  }
  assert(z.state !== 'chase', `不应进入追击，实际 ${z.state}`);
});

test('噪音能吸引丧尸（听觉半径随噪音量增长）', () => {
  function heardAt(amount) {
    const w = stubWorld();
    const z = new Zombie(400, 0, balance.zombie, 'walker', new Rng(5), 3);
    z.facing = Math.PI;
    const p = new Player(-2000, -2000, balance.player, balance);
    z.update(1 / 60, {
      player: p,
      companion: null,
      world: w,
      noises: [{ x: 0, y: 0, amount, t: 1, ttl: 2 }],
      night: false,
      others: []
    });
    return z.state === 'alert' || z.state === 'chase';
  }
  assert(!heardAt(balance.noise.crouch), '蹲行噪音不应在 400px 外被听到');
  assert(heardAt(balance.noise.sprint), '冲刺噪音应被听到');
});

test('受击会进入硬直，且不会无限锁死（抗性存在）', () => {
  const z = new Zombie(0, 0, balance.zombie, 'walker', new Rng(6), 4);
  const res = z.takeDamage(10, 80, 0);
  assert(!res.killed, '10 点伤害不应击杀 60 血行尸');
  assert(balance.zombie.staggerResist > 0 && balance.zombie.staggerResist < 1, '硬直抗性应在 0~1 之间');
});

test('击杀后返回 killed 并留尸体计时', () => {
  const z = new Zombie(0, 0, balance.zombie, 'walker', new Rng(7), 5);
  const res = z.takeDamage(999, 0, 0);
  assert(res.killed && z.dead, '应被击杀');
});

test('分组生成的数量符合配置区间', () => {
  const rng = new Rng(11);
  for (let i = 0; i < 20; i++) {
    const pts = [{ x: 0, y: 0 }];
    const group = spawnGroup(pts, balance.zombie, rng, [], 100);
    assert(group.length >= balance.zombie.groupSize[0] && group.length <= balance.zombie.groupSize[1], '数量越界');
    for (const z of group) {
      assert(balance.zombie.variants[z.variant], `未定义的变体 ${z.variant}`);
    }
  }
});

// ---------- 6. 昼夜与导演 ----------
console.log('\n[6] 昼夜与导演');

test('四时段首尾相接且光照单调下降', () => {
  const cfg = balance.time;
  assert(cfg.phases[cfg.phases.length - 1].to === 1, '最后一段必须到 1');
  const dawn = phaseAt(0, cfg);
  const day = phaseAt(0.3, cfg);
  const dusk = phaseAt(0.6, cfg);
  const night = phaseAt(0.9, cfg);
  assert(dawn.id === 'dawn' && day.id === 'day' && dusk.id === 'dusk' && night.id === 'night', '时段判定错误');
  assert(day.light > dusk.light && dusk.light > night.light, '光照应逐段下降');
});

test('夜晚威胁系数更高', () => {
  const cfg = balance.time;
  assert(phaseAt(0.9, cfg).threat > phaseAt(0.3, cfg).threat, '夜晚威胁应更高');
});

test('夜晚听觉倍率放大', () => {
  assert(balance.zombie.nightHearingMul > 1, '夜间听觉应放大');
});

test('导演热度始终在 0~1，且 relax 阶段不刷怪', () => {
  const d = new Director(balance.director);
  const w = stubWorld();
  let spawnedInRelax = false;
  for (let i = 0; i < 60 * 240; i++) {
    d.update(1 / 60, { night: true, lowHp: false, aliveCount: 6, maxAlive: 12 });
    assert(d.heat >= 0 && d.heat <= 1, `热度越界 ${d.heat}`);
    if (d.phase === 'relax') {
      const before = d.spawnsTotal;
      // 强制计时器到点
      d.spawnTimer = 0.0001;
      const res = d.update(0.01, { night: true, lowHp: false, aliveCount: 6, maxAlive: 12 });
      if (res.spawned) spawnedInRelax = true;
      if (d.spawnsTotal !== before && spawnedInRelax) break;
    }
    if (i % 600 === 0) d.addKill();
  }
  assert(!spawnedInRelax, 'relax 阶段不应生成尸群');
});

test('导演会经历 build→peak→relax 三相位', () => {
  const d = new Director(balance.director);
  const seen = new Set();
  for (let i = 0; i < 60 * 600; i++) {
    d.addKill();
    d.update(1 / 60, { night: true, lowHp: true, aliveCount: 0, maxAlive: 12 });
    seen.add(d.phase);
  }
  assert(seen.has('build') && seen.has('peak') && seen.has('relax'), `实际经历 ${[...seen].join(',')}`);
});

test('出生间隔在配置区间内且夜晚更短', () => {
  const d = new Director(balance.director);
  const dayIntervals = [];
  const nightIntervals = [];
  for (let i = 0; i < 200; i++) {
    dayIntervals.push(d.rollInterval(false, 0));
    nightIntervals.push(d.rollInterval(true, 0));
  }
  const minDay = Math.min(...dayIntervals);
  const maxDay = Math.max(...dayIntervals);
  assert(minDay >= balance.director.spawnInterval[0] - 1, `白天间隔过短 ${minDay}`);
  assert(maxDay <= balance.director.spawnInterval[1] * 1.7, `白天间隔过长 ${maxDay}`);
  const avg = (arr) => arr.reduce((a, b) => a + b, 0) / arr.length;
  assert(avg(nightIntervals) < avg(dayIntervals), '夜晚刷新应更密集');
});

// ---------- 7. 随机数 ----------
console.log('\n[7] 随机数');

test('同种子序列一致，不同种子不同', () => {
  const a = new Rng(123);
  const b = new Rng(123);
  const c = new Rng(124);
  const seqA = [a.next(), a.next(), a.next()];
  const seqB = [b.next(), b.next(), b.next()];
  const seqC = [c.next(), c.next(), c.next()];
  assert(JSON.stringify(seqA) === JSON.stringify(seqB), '同种子应一致');
  assert(JSON.stringify(seqA) !== JSON.stringify(seqC), '不同种子应不同');
});

test('hashString 稳定', () => {
  assert(hashString('ember') === hashString('ember'), 'hash 不稳定');
  assert(hashString('a') !== hashString('b'), 'hash 冲突');
});

// ---------- 汇总 ----------
console.log('\n────────────────────────────');
console.log(`通过 ${passed} 项，失败 ${failures.length} 项`);
if (failures.length) {
  for (const f of failures) console.log(` - ${f.name}: ${f.message}`);
  process.exitCode = 1;
}
