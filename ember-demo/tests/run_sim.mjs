// 集成仿真：用真实模块跑完整一天，验证“出门→搜刮→回家结算”闭环无卡死
import { readFileSync } from 'node:fs';
import { fileURLToPath } from 'node:url';
import { dirname, join } from 'node:path';

import { Rng, hashString } from '../src/core/rng.js';
import { World } from '../src/game/world.js';
import { Player, Companion } from '../src/game/player.js';
import { spawnGroup } from '../src/game/zombie.js';
import { Director } from '../src/game/director.js';
import { phaseAt } from '../src/game/timecycle.js';
import { resetPhaseLoot } from '../src/game/loot.js';

const here = dirname(fileURLToPath(import.meta.url));
const root = join(here, '..');
const balance = JSON.parse(readFileSync(join(root, 'data/balance.json'), 'utf8'));
const map = JSON.parse(readFileSync(join(root, 'data/map.json'), 'utf8'));
const TILE = balance.meta.tilePx;
const DT = 1 / 60;

function tileOf(px) {
  return Math.floor(px / TILE);
}

// 网格 BFS 寻路，门视为可开
function findPath(world, from, to) {
  const sx = tileOf(from.x);
  const sy = tileOf(from.y);
  const gx = tileOf(to.x);
  const gy = tileOf(to.y);
  const key = (x, y) => y * world.w + x;
  const prev = new Map();
  const seen = new Set([key(sx, sy)]);
  const queue = [[sx, sy]];
  let found = false;
  while (queue.length) {
    const [cx, cy] = queue.shift();
    if (cx === gx && cy === gy) {
      found = true;
      break;
    }
    for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
      const nx = cx + dx;
      const ny = cy + dy;
      if (nx < 0 || ny < 0 || nx >= world.w || ny >= world.h) continue;
      const k = key(nx, ny);
      if (seen.has(k)) continue;
      // 门视为可开：关着的门不应让寻路判定为死路
      const isDoor = world.doors.has(`${nx},${ny}`);
      if (!isDoor && world.isWallTile(nx, ny)) continue;
      seen.add(k);
      prev.set(k, key(cx, cy));
      queue.push([nx, ny]);
    }
  }
  if (!found) return null;
  const path = [];
  let cur = key(gx, gy);
  while (cur !== key(sx, sy)) {
    path.push({ x: (cur % world.w + 0.5) * TILE, y: (Math.floor(cur / world.w) + 0.5) * TILE });
    cur = prev.get(cur);
    if (cur === undefined) return null;
  }
  return path.reverse();
}

function simulate({ seed, maxSeconds = 800, startPhaseBias = 0 }) {
  const world = new World(map, balance, seed);
  const player = new Player(map.playerStart[0] * TILE, map.playerStart[1] * TILE, balance.player, balance);
  const companion = new Companion(map.companionStart[0] * TILE, map.companionStart[1] * TILE, balance.companion);
  const director = new Director(balance.director);
  const rng = new Rng(hashString('sim' + seed));
  let zombies = [];
  for (let i = 0; i < 2; i++) {
    const pts = map.spawns.map(([x, y]) => ({ x: (x + 0.5) * TILE, y: (y + 0.5) * TILE }));
    zombies.push(...spawnGroup(pts, balance.zombie, rng, zombies, 500 + i * 10, 'walker'));
  }

  const stats = {
    searched: 0,
    items: 0,
    kills: 0,
    damageTaken: 0,
    sawChase: false,
    phases: new Set(),
    ended: null,
    steps: 0,
    maxZombies: zombies.length
  };

  let elapsed = startPhaseBias * balance.meta.dayLengthSec;
  let lastPhase = phaseAt((elapsed % balance.meta.dayLengthSec) / balance.meta.dayLengthSec, balance.time).id;
  let settleTimer = 0;
  let hasDeparted = false;
  let path = null;
  let pathTarget = null;
  let searchCd = 0;

  const baseCenter = { x: 37.5 * TILE, y: 26.5 * TILE };
  const endAt = startPhaseBias * balance.meta.dayLengthSec + maxSeconds;

  while (elapsed < endAt) {
    stats.steps += 1;
    const t01 = (elapsed % balance.meta.dayLengthSec) / balance.meta.dayLengthSec;
    const phase = phaseAt(t01, balance.time);
    stats.phases.add(phase.id);
    if (phase.id !== lastPhase) {
      resetPhaseLoot(world.loot);
      lastPhase = phase.id;
    }
    const night = phase.id === 'night';
    const goHome = (phase.id === 'dusk' || night) && hasDeparted;

    // ---- 目标选择 ----
    let target = null;
    if (goHome) {
      target = baseCenter;
      pathTarget = null;
    } else {
      const free = world.containers.filter((c) => !c.searched);
      if (free.length) {
        let best = null;
        let bestD = Infinity;
        for (const c of free) {
          const d = Math.hypot(c.px - player.x, c.py - player.y);
          if (d < bestD) {
            bestD = d;
            best = c;
          }
        }
        target = { x: best.px, y: best.py, container: best };
      } else {
        target = baseCenter;
      }
    }

    // ---- 最近丧尸 ----
    let threat = null;
    let threatD = Infinity;
    for (const z of zombies) {
      if (z.dead) continue;
      const d = Math.hypot(z.x - player.x, z.y - player.y);
      if (d < threatD) {
        threatD = d;
        threat = z;
      }
    }

    // ---- 移动 ----
    let moveX = 0;
    let moveY = 0;
    if (target) {
      if (!path || pathTarget !== target) {
        const p = findPath(world, player, target);
        path = p && p.length ? p : [{ x: target.x, y: target.y }];
        pathTarget = target;
      }
      while (path.length && Math.hypot(path[0].x - player.x, path[0].y - player.y) < 16) path.shift();
      const wp = path[0] || target;
      const dx = wp.x - player.x;
      const dy = wp.y - player.y;
      const d = Math.hypot(dx, dy) || 1;
      if (d > 6) {
        moveX = dx / d;
        moveY = dy / d;
      }
      // 门：靠近就开
      const door = world.nearestDoor(player.x, player.y, 70);
      if (door && !door.open) {
        world.toggleDoor(door);
        world.emitNoise(door.px, door.py, balance.noise.door, 'door', elapsed);
        director.addNoise(balance.noise.door * 0.3);
      }
    }

    // 贴脸丧尸时停止移动并挥击
    const attackPressed = threat && threatD < 78;
    const aimX = threat ? threat.x : player.x + moveX * 100;
    const aimY = threat ? threat.y : player.y + moveY * 100;

    const events = player.update(
      DT,
      {
        moveX: attackPressed ? 0 : moveX,
        moveY: attackPressed ? 0 : moveY,
        aimX,
        aimY,
        sprint: !goHome && moveX + moveY !== 0,
        crouch: false,
        dodge: threat && threatD < 46 && player.stamina > 40,
        attackPressed
      },
      world
    );

    for (const ev of events) {
      if (ev.type === 'step') world.emitNoise(player.x, player.y, ev.noise, 'step', elapsed);
      if (ev.type === 'swing') {
        for (const z of zombies) {
          if (z.dead) continue;
          const d = Math.hypot(z.x - player.x, z.y - player.y);
          if (d > ev.reach + z.r + 12) continue;
          const ang = Math.atan2(z.y - player.y, z.x - player.x);
          const diff = Math.abs((((ang - ev.angle + Math.PI * 3) % (Math.PI * 2)) - Math.PI + Math.PI * 2) % (Math.PI * 2) - Math.PI);
          if (diff > (ev.arc * Math.PI) / 360) continue;
          const res = z.takeDamage(ev.damage, ev.knock, ev.angle);
          if (res.killed) {
            stats.kills += 1;
            director.addKill();
          }
        }
        world.emitNoise(player.x, player.y, balance.noise.hit, 'hit', elapsed);
      }
      if (ev.type === 'death') stats.ended = 'death';
    }

    if (!world.inBase(player.x, player.y)) hasDeparted = true;

    // ---- 搜刮 ----
    searchCd -= DT;
    if (target && target.container && !target.container.searched) {
      const d = Math.hypot(target.container.px - player.x, target.container.py - player.y);
      if (d < 50 && searchCd <= 0) {
        const res = world.searchContainer(target.container, {
          items: balance.items,
          cfg: balance.loot,
          rt: world.loot,
          night,
          needCat: null,
          zoneWeights: balance.loot.zoneWeights.suburb
        });
        if (!res.alreadySearched) {
          stats.searched += 1;
          stats.items += res.items.length;
          for (const it of res.items) player.addSupply(it);
          world.emitNoise(target.container.px, target.container.py, balance.noise.search, 'search', elapsed);
          searchCd = 0.6;
        }
        path = null;
        pathTarget = null;
      }
    }

    // ---- 同伴 ----
    companion.update(DT, player, zombies, world, {
      onCompanionHit: (z, dmg) => {
        const res = z.takeDamage(dmg, 20, Math.atan2(z.y - companion.y, z.x - companion.x));
        if (res.killed) {
          stats.kills += 1;
          director.addKill();
        }
      }
    });

    // ---- 丧尸 ----
    balance.zombie.__nightHearingMul = night ? balance.zombie.nightHearingMul : 1;
    const attackers = balance.zombie.maxConcurrentAttackers;
    zombies
      .filter((z) => !z.dead)
      .map((z) => ({ z, d: Math.hypot(z.x - player.x, z.y - player.y) }))
      .sort((a, b) => a.d - b.d)
      .forEach((it, i) => {
        it.z.mayAttack = i < attackers;
      });

    const ctx = { player, companion, world, noises: world.noises, night, others: zombies };
    for (const z of zombies) {
      const evs = z.update(DT, ctx);
      if (z.state === 'chase' || z.state === 'attack') stats.sawChase = true;
      for (const ev of evs) {
        if (ev.type === 'hitTarget') {
          if (ev.isPlayer) {
            const before = player.hp;
            const res = player.applyDamage(ev.damage, { infection: balance.player.biteInfection });
            if (res.applied) stats.damageTaken += before - player.hp;
          } else if (companion) {
            companion.applyDamage(ev.damage);
          }
        } else if (ev.type === 'scream') {
          world.emitNoise(ev.x, ev.y, balance.noise.scream, 'scream', elapsed);
          director.addNoise(balance.noise.scream);
        }
      }
    }

    // ---- 导演 ----
    const dRes = director.update(DT, {
      night,
      lowHp: player.hp / player.hpMax < 0.35,
      aliveCount: zombies.filter((z) => !z.dead).length,
      maxAlive: balance.zombie.maxAlive
    });
    if (dRes.spawned) {
      const pts = map.spawns.map(([x, y]) => ({ x: (x + 0.5) * TILE, y: (y + 0.5) * TILE }));
      const group = spawnGroup(pts, balance.zombie, rng, zombies, 900 + stats.steps);
      zombies.push(...group);
      stats.maxZombies = Math.max(stats.maxZombies, zombies.filter((z) => !z.dead).length);
    }
    zombies = zombies.filter((z) => !z.dead || z.deathT < 8);

    world.pruneNoises(elapsed);
    elapsed += DT;

    if (!Number.isFinite(player.x) || !Number.isFinite(player.y)) {
      stats.ended = 'nan';
      break;
    }
    if (player.dead) {
      stats.ended = player.turned ? 'turned' : 'death';
      break;
    }

    if (Math.floor(elapsed / balance.meta.dayLengthSec) > Math.floor(startPhaseBias)) {
      stats.ended = 'dawn';
      break;
    }

    // ---- 回家结算 ----
    if (world.inBase(player.x, player.y) && hasDeparted && (phase.id === 'dusk' || night)) {
      settleTimer += DT;
      if (settleTimer > 2.2) {
        stats.ended = 'settled';
        break;
      }
    } else {
      settleTimer = 0;
    }
  }

  return { stats, player, elapsed, world };
}

let failed = 0;
function check(name, cond, detail = '') {
  if (cond) {
    console.log(`  ok   ${name}`);
  } else {
    failed += 1;
    console.log(`  FAIL ${name} ${detail}`);
  }
}

console.log('\n[集成仿真] 完整一天闭环');
for (const seed of [11, 22, 33]) {
  const { stats, player, elapsed } = simulate({ seed });
  console.log(
    `  -- seed ${seed}: ${elapsed.toFixed(0)}s, 搜刮 ${stats.searched}, 物资 ${stats.items}, 击杀 ${stats.kills}, 受伤 ${stats.damageTaken.toFixed(0)}, 结局 ${stats.ended}`
  );
  check(`seed${seed} 坐标有效`, Number.isFinite(player.x) && Number.isFinite(player.y));
  check(`seed${seed} 产生了战斗或追击`, stats.sawChase || stats.kills > 0, `chase=${stats.sawChase} kills=${stats.kills}`);
  check(`seed${seed} 至少完成 1 次搜刮`, stats.searched > 0, `searched=${stats.searched}`);
  check(`seed${seed} 掉落数量合理`, stats.items >= stats.searched, `items=${stats.items}`);
  check(`seed${seed} 有明确结局`, stats.ended !== null, `ended=${stats.ended}`);
}

console.log('\n[集成仿真] 直接进入夜晚的压迫测试');
const nightRun = simulate({ seed: 77, maxSeconds: 260, startPhaseBias: 0.78 });
console.log(
  `  -- 夜晚起手: ${nightRun.elapsed.toFixed(0)}s, 受伤 ${nightRun.stats.damageTaken.toFixed(0)}, 最大同时存活 ${nightRun.stats.maxZombies}, 结局 ${nightRun.stats.ended}`
);
check('夜晚会施压（存在活跃尸群）', nightRun.stats.maxZombies > 2, `max=${nightRun.stats.maxZombies}`);
check('夜晚没有立即秒杀玩家', nightRun.elapsed > 20, `仅存活 ${nightRun.elapsed.toFixed(0)}s`);

console.log(failed === 0 ? '\n集成仿真全部通过' : `\n集成仿真失败 ${failed} 项`);
if (failed) process.exitCode = 1;
