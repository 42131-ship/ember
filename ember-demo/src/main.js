import { Input } from './core/input.js';
import { AudioEngine } from './core/audio.js';
import { Rng, hashString } from './core/rng.js';
import { World } from './game/world.js';
import { Player, Companion } from './game/player.js';
import { spawnGroup } from './game/zombie.js';
import { Director } from './game/director.js';
import { phaseAt } from './game/timecycle.js';
import { resetPhaseLoot } from './game/loot.js';
import { Renderer } from './game/render.js';

const canvas = document.getElementById('game');
const audio = new AudioEngine();
const input = new Input(canvas);

const META_KEY = 'ember_meta_v1';

// 运行期异常直接显示在页面上，避免“黑屏但不知道原因”
window.addEventListener('error', (e) => {
  const el = document.getElementById('err-banner');
  if (!el) return;
  el.style.display = 'block';
  el.textContent = `运行错误：${e.message}\n${e.filename || ''}:${e.lineno || ''}`;
});

let balance = null;
let map = null;
let renderer = null;

let world = null;
let player = null;
let companion = null;
let zombies = [];
let director = null;
let phase = null;

let bgWorld = null;
let bgPlayer = null;

let screen = 'title';
let runActive = false;
let paused = false;
let elapsed = 0;
let t01 = 0;
let remaining = 0;
let hasDeparted = false;
let settleTimer = 0;
let hitstop = 0;
let messages = [];
let lastPhaseId = '';
let flashOn = true;
let reviveHold = 0;
let dayWrapCount = 0;
let nextZombieId = 1000;
let startAt01 = 0;
let lastRun = null;
let meta = loadMeta();

function loadMeta() {
  try {
    const raw = localStorage.getItem(META_KEY);
    if (raw) {
      const m = JSON.parse(raw);
      return {
        day: m.day || 1,
        searched: Array.isArray(m.searched) ? m.searched : [],
        deaths: Array.isArray(m.deaths) ? m.deaths : [],
        companionAlive: m.companionAlive !== false,
        bestValue: m.bestValue || 0,
        totalValue: m.totalValue || 0,
        runs: m.runs || 0,
        infection: m.infection || 0,
        cleared: !!m.cleared
      };
    }
  } catch (e) {
    /* 存档损坏，按新档处理 */
  }
  return {
    day: 1,
    searched: [],
    deaths: [],
    companionAlive: true,
    bestValue: 0,
    totalValue: 0,
    runs: 0,
    infection: 0,
    cleared: false
  };
}

function saveMeta() {
  try {
    localStorage.setItem(META_KEY, JSON.stringify(meta));
  } catch (e) {
    /* 隐私模式忽略 */
  }
}

const fmt = (n) => Math.round(n).toLocaleString('zh-CN');

async function boot() {
  try {
    const [b, m] = await Promise.all([
      fetch('./data/balance.json').then((r) => r.json()),
      fetch('./data/map.json').then((r) => r.json())
    ]);
    balance = b;
    map = m;
    renderer = new Renderer(canvas, balance, map);
    buildTitleMeta();
    showScreen('title');

    // 便于自动化验收：?autostart=1 直接进入第 N 天，?debug=1 打开调试层
    const params = new URLSearchParams(location.search);
    if (params.get('debug') === '1') renderer.debug = true;
    const tParam = parseFloat(params.get('t'));
    if (Number.isFinite(tParam)) startAt01 = Math.min(0.99, Math.max(0, tParam));
    if (params.get('autostart') === '1') startRun();

    requestAnimationFrame(loop);
  } catch (err) {
    const el = document.getElementById('boot-error');
    el.style.display = 'block';
    el.textContent = '读取数据失败：' + err.message + ' —— 请用本地服务器打开（python -m http.server），不要直接双击 index.html。';
  }
}

function buildTitleMeta() {
  const el = document.getElementById('title-meta');
  const dayNum = document.getElementById('day-num');
  if (dayNum) dayNum.textContent = String(meta.day);
  if (!el) return;
  el.innerHTML = `
    <div>第 <b>${meta.day}</b> 天 · 已搜空容器 <b>${meta.searched.length}/${map.containers.length}</b>${meta.cleared ? ' · <b>区域已枯竭</b>' : ''}</div>
    <div>累计战利品价值 <b>${fmt(meta.totalValue)}</b> · 最佳单局 <b>${fmt(meta.bestValue)}</b></div>
    <div>幸存者：${meta.companionAlive ? '陈钢、苏晚' : '陈钢（苏晚已阵亡）'}${
      meta.deaths.length ? ' · 已失去 ' + meta.deaths.join('、') : ''
    }</div>
    <div>陈钢血疫感染：<b>${Math.round(meta.infection || 0)}%</b>${meta.infection >= 60 ? ' —— 快到极限了' : ''}</div>
  `;
}

function showScreen(name) {
  ['title', 'settle', 'death', 'pause', 'help'].forEach((id) => {
    const el = document.getElementById('screen-' + id);
    if (el) el.classList.toggle('hidden', id !== name);
  });
}

function startRun() {
  audio.init();
  audio.resume();
  audio.startAmbience();
  audio.setAmbienceNight(false);

  const seed = (hashString(String(Date.now())) ^ (meta.day * 2654435761)) >>> 0;
  world = new World(map, balance, seed);
  for (const c of world.containers) {
    if (meta.searched.includes(c.id)) c.searched = true;
  }

  const t = balance.meta.tilePx;
  player = new Player(map.playerStart[0] * t, map.playerStart[1] * t, balance.player, balance);
  // 感染跨天累积：这是永久代价的一部分
  player.infection = Math.min(balance.player.infectedMax - 1, meta.infection || 0);
  companion = meta.companionAlive
    ? new Companion(map.companionStart[0] * t, map.companionStart[1] * t, balance.companion)
    : null;

  zombies = [];
  director = new Director(balance.director);
  elapsed = startAt01 * balance.meta.dayLengthSec;
  t01 = startAt01;
  phase = phaseAt(t01, balance.time);
  lastPhaseId = phase.id;
  dayWrapCount = Math.floor(elapsed / balance.meta.dayLengthSec);
  hasDeparted = false;
  messages = [];
  reviveHold = 0;
  hitstop = 0;
  settleTimer = 0;
  nextZombieId = 1000;
  paused = false;
  flashOn = true;
  runActive = true;
  screen = 'playing';
  renderer.cam.x = player.x;
  renderer.cam.y = player.y;

  for (let i = 0; i < 2; i++) {
    const group = spawnAtSafePoint('walker');
    if (group.length) zombies.push(...group);
  }

  showScreen('none');
  buildTitleMeta();
  pushMessage('天亮着。搜完就回来，别等天黑。');
}

function spawnAtSafePoint(forceVariant) {
  const t = balance.meta.tilePx;
  const points = map.spawns
    .map(([x, y]) => ({ x: (x + 0.5) * t, y: (y + 0.5) * t }))
    .filter((p) => !inView(p.x, p.y, 140) && Math.hypot(p.x - player.x, p.y - player.y) > 520);
  if (!points.length) return [];
  const rng = new Rng(hashString(`${Date.now()}-${Math.random()}`));
  const group = spawnGroup(points, balance.zombie, rng, zombies, nextZombieId, forceVariant);
  for (const z of group) nextZombieId = Math.max(nextZombieId, z.id + 1);
  return group;
}

function inView(x, y, margin = 0) {
  return Math.abs(x - renderer.cam.x) < 640 + margin && Math.abs(y - renderer.cam.y) < 360 + margin;
}

function pushMessage(text, ttl = 4.5) {
  messages.push({ text, life: ttl });
  if (messages.length > 6) messages.shift();
}

function loop(ts) {
  const dt = Math.min(0.05, (ts - (loop.last || ts)) / 1000);
  loop.last = ts;
  const snap = input.snapshot();

  if (screen === 'title') {
    if (snap.pause) {
      screen = 'help';
      showScreen('help');
    }
    drawTitleScene();
    requestAnimationFrame(loop);
    return;
  }

  if (screen === 'help') {
    if (snap.pause || snap.interact) {
      screen = runActive ? 'playing' : 'title';
      showScreen(runActive ? 'none' : 'title');
    }
    requestAnimationFrame(loop);
    return;
  }

  if (screen === 'settle' || screen === 'death') {
    if (snap.restart) {
      if (screen === 'settle') nextDay();
      else startRun();
    }
    requestAnimationFrame(loop);
    return;
  }

  if (snap.pause) {
    paused = !paused;
    showScreen(paused ? 'pause' : 'none');
    requestAnimationFrame(loop);
    return;
  }
  if (snap.restart) {
    startRun();
    requestAnimationFrame(loop);
    return;
  }
  if (snap.soundViz) {
    audio.visualEnabled = !audio.visualEnabled;
    pushMessage(audio.visualEnabled ? '声音可视化：开（听障辅助）' : '声音可视化：关');
  }
  if (snap.flash) {
    flashOn = !flashOn;
    pushMessage(flashOn ? '手电：开（更亮，也更显眼）' : '手电：关');
  }
  if (snap.use1) {
    pushMessage(player.useItem('bandage') ? '缠上绷带，血止住了' : '没有绷带，或血是满的');
  }
  if (snap.use2) {
    pushMessage(player.useItem('antibiotic') ? '抗生素压住了感染' : '没有抗生素');
  }

  if (!paused) {
    if (hitstop > 0) hitstop -= dt;
    else update(dt, snap);
  }

  if (runActive) renderer.updateCamera(player, dt);
  draw();
  requestAnimationFrame(loop);
}

function drawTitleScene() {
  if (!bgWorld) {
    const t = balance.meta.tilePx;
    bgWorld = new World(map, balance, 12345);
    bgPlayer = new Player(map.playerStart[0] * t, map.playerStart[1] * t, balance.player, balance);
    bgWorld.containers[0].searched = false;
    renderer.cam.x = bgPlayer.x;
    renderer.cam.y = bgPlayer.y;
  }
  const bgPhase = phaseAt(0.32, balance.time);
  renderer.draw({
    world: bgWorld,
    player: bgPlayer,
    companion: null,
    zombies: [],
    phase: bgPhase,
    elapsed: performance.now() / 1000,
    t01: 0.32,
    remaining: 300,
    director: { heat: 0, phase: 'build' },
    audio,
    messages: [],
    prompt: '',
    nearContainer: null,
    inBase: true,
    objective: '',
    flashlight: false
  });
}

function update(dt, snap) {
  elapsed += dt;
  const dayLen = balance.meta.dayLengthSec;
  t01 = (elapsed % dayLen) / dayLen;
  remaining = dayLen - (elapsed % dayLen);

  // 一天必须结束：否则玩家只要不出门，循环就永远不会推进
  if (Math.floor(elapsed / dayLen) > dayWrapCount) {
    dayWrapCount = Math.floor(elapsed / dayLen);
    endRun(true, false, { dawn: true, outside: !world.inBase(player.x, player.y) });
    return;
  }

  const nextPhase = phaseAt(t01, balance.time);
  if (nextPhase.id !== lastPhaseId) {
    lastPhaseId = nextPhase.id;
    resetPhaseLoot(world.loot);
    if (nextPhase.id === 'dusk') pushMessage('光线在退。该往回走了。');
    if (nextPhase.id === 'night') {
      pushMessage('天黑了。它们开始动了。');
      audio.setAmbienceNight(true);
    }
    if (nextPhase.id === 'dawn') audio.setAmbienceNight(false);
  }
  phase = nextPhase;
  const night = phase.id === 'night';

  const aim = renderer.screenToWorld(snap.aimX, snap.aimY);
  const pEvents = player.update(
    dt,
    {
      moveX: snap.moveX,
      moveY: snap.moveY,
      aimX: aim.x,
      aimY: aim.y,
      sprint: snap.sprint,
      crouch: snap.crouch,
      dodge: snap.dodge,
      attackPressed: snap.attackPressed
    },
    world
  );

  for (const ev of pEvents) {
    if (ev.type === 'step') {
      world.emitNoise(player.x, player.y, ev.noise, 'player-step', elapsed);
      audio.humanStep({ dist: 0, sprint: ev.sprint });
    } else if (ev.type === 'attackStart') {
      audio.swing();
    } else if (ev.type === 'swing') {
      resolveSwing(ev);
    } else if (ev.type === 'death') {
      endRun(false, ev.turned);
      return;
    }
  }

  if (!world.inBase(player.x, player.y)) hasDeparted = true;

  if (companion) {
    const cEvents = companion.update(dt, player, zombies, world, {
      onCompanionHit: (z, dmg) => {
        const res = z.takeDamage(dmg, 26, Math.atan2(z.y - companion.y, z.x - companion.x));
        if (res.killed) {
          director.addKill();
          world.addDecal(z.x, z.y, 16, 'blood');
        }
        audio.hit();
        audio.pulse('human', 0, 0.2);
      }
    });
    for (const ev of cEvents) {
      if (ev.type === 'companionStep') {
        world.emitNoise(companion.x, companion.y, 0.8, 'companion-step', elapsed);
        const d = Math.hypot(companion.x - player.x, companion.y - player.y);
        audio.humanStep({ dist: d, pan: panOf(companion.x) });
      } else if (ev.type === 'revivedPlayer') {
        pushMessage('苏晚把你拽了起来。「别死在这儿。」');
      } else if (ev.type === 'companionDeath') {
        meta.companionAlive = false;
        if (!meta.deaths.includes('苏晚')) meta.deaths.push('苏晚');
        saveMeta();
        pushMessage('苏晚没再站起来。');
      }
    }
  }

  balance.zombie.__nightHearingMul = night ? balance.zombie.nightHearingMul : 1;

  // 攻击令牌：同一时刻只有最近的 N 只能真正出手，避免被三只同时咬成必死
  const attackers = balance.zombie.maxConcurrentAttackers || 2;
  const byDist = zombies
    .filter((z) => !z.dead)
    .map((z) => ({ z, d: Math.hypot(z.x - player.x, z.y - player.y) }))
    .sort((a, b) => a.d - b.d);
  byDist.forEach((item, i) => {
    item.z.mayAttack = i < attackers;
  });

  const ctx = { player, companion, world, noises: world.noises, night, others: zombies };

  for (const z of zombies) {
    const zEvents = z.update(dt, ctx);
    for (const ev of zEvents) {
      if (ev.type === 'step') {
        const d = Math.hypot(z.x - player.x, z.y - player.y);
        audio.zombieStep({ dist: d, pan: panOf(z.x), drag: ev.drag });
      } else if (ev.type === 'hitTarget') {
        if (ev.isPlayer) {
          const res = player.applyDamage(ev.damage, { infection: balance.player.biteInfection });
          if (res.applied) {
            audio.hurt();
            world.addDecal(player.x, player.y, 14, 'blood');
            pushMessage('被抓伤了。感染在往上爬。', 2.5);
          } else if (res.dodged) {
            pushMessage('闪开了。', 1.2);
          }
        } else if (companion) {
          companion.applyDamage(ev.damage);
          audio.hurt();
        }
      } else if (ev.type === 'scream') {
        world.emitNoise(ev.x, ev.y, balance.noise.scream, 'scream', elapsed);
        director.addNoise(balance.noise.scream);
        audio.screamer();
        pushMessage('尖叫者把周围的都招来了。', 3);
      }
    }
  }

  if (player.dead) {
    endRun(false, player.turned);
    return;
  }

  const alive = zombies.filter((z) => !z.dead).length;
  const dRes = director.update(dt, {
    night,
    lowHp: player.hp / player.hpMax < 0.35,
    aliveCount: alive,
    maxAlive: balance.zombie.maxAlive
  });
  if (dRes.spawned) {
    const group = spawnAtSafePoint(null);
    if (group.length) zombies.push(...group);
    if (dRes.spawnKind === 'peak') pushMessage('尸潮开始聚集——找地方守，或者跑。', 4);
  }

  zombies = zombies.filter((z) => !z.dead || z.deathT < 8);
  updateInteraction(snap, dt);
  world.pruneNoises(elapsed);

  messages = messages.filter((m) => {
    m.life -= dt;
    return m.life > 0;
  });

  const inBase = world.inBase(player.x, player.y);
  if (inBase && hasDeparted && (phase.id === 'night' || phase.id === 'dusk')) {
    settleTimer += dt;
    if (settleTimer > 2.2) endRun(true, false);
  } else {
    settleTimer = 0;
  }
}

function panOf(x) {
  return Math.max(-1, Math.min(1, (x - player.x) / 520));
}

function resolveSwing(ev) {
  let hits = 0;
  for (const z of zombies) {
    if (z.dead) continue;
    const dx = z.x - player.x;
    const dy = z.y - player.y;
    const dist = Math.hypot(dx, dy);
    if (dist > ev.reach + z.r + 12) continue;
    const ang = Math.atan2(dy, dx);
    const diff = Math.abs((((ang - ev.angle + Math.PI * 3) % (Math.PI * 2)) - Math.PI + Math.PI * 2) % (Math.PI * 2) - Math.PI);
    if (diff > (ev.arc * Math.PI) / 360) continue;
    hits += 1;
    const res = z.takeDamage(ev.damage, ev.knock, ev.angle);
    world.addDecal(z.x, z.y, 12, 'blood');
    if (res.killed) {
      director.addKill();
      audio.groan();
      if (z.variant === 'bloater') {
        const bd = balance.zombie.variants.bloater;
        if (Math.hypot(player.x - z.x, player.y - z.y) < bd.burstRadius) {
          player.applyDamage(bd.burstDamage, { infection: 8 });
          pushMessage('肿胀者炸开了。你不该站这么近。', 3);
        }
        world.emitNoise(z.x, z.y, 4, 'burst', elapsed);
      }
    }
  }
  if (hits > 0) {
    player.onHitConfirmed(hits);
    hitstop = 0.055;
    audio.hit();
    world.emitNoise(player.x, player.y, balance.noise.hit, 'hit', elapsed);
    director.addNoise(balance.noise.hit * 0.4);
  }
}

function updateInteraction(snap, dt) {
  let prompt = '';

  if (companion && companion.downed && !companion.dead) {
    const d = Math.hypot(companion.x - player.x, companion.y - player.y);
    if (d < 72) {
      if (snap.interact) {
        reviveHold += dt * 3.2;
        if (reviveHold >= balance.companion.reviveChannelSec) {
          companion.revive();
          reviveHold = 0;
          pushMessage('苏晚喘过来了。');
        }
      }
      const pct = Math.min(100, Math.round((reviveHold / balance.companion.reviveChannelSec) * 100));
      setPrompt(`按住 E 拉起苏晚  ${pct}%`, null, null);
      return;
    }
  }
  reviveHold = Math.max(0, reviveHold - dt * 2);

  const near = world.nearestContainer(player.x, player.y, 58);
  const door = world.nearestDoor(player.x, player.y, 64);

  if (near) {
    prompt = `E 搜刮 ${near.container.info.label}（一次性）`;
    if (snap.interact) searchNearContainer(near.container, phase.id === 'night');
  } else if (door) {
    prompt = door.open ? 'E 关门' : 'E 开门';
    if (snap.interact) {
      world.toggleDoor(door);
      world.emitNoise(door.px, door.py, balance.noise.door, 'door', elapsed);
      director.addNoise(balance.noise.door * 0.3);
      audio.door();
    }
  }
  setPrompt(prompt, null, near);
}

function setPrompt(prompt, _night, near) {
  renderer.prompt = prompt;
  renderer.nearContainer = near || null;
}

function searchNearContainer(container, night) {
  const res = world.searchContainer(container, {
    items: balance.items,
    cfg: balance.loot,
    rt: world.loot,
    night,
    needCat: null,
    zoneWeights: zoneWeightsFor(container)
  });
  if (res.alreadySearched) return;
  for (const item of res.items) player.addSupply(item);
  world.emitNoise(container.px, container.py, balance.noise.search, 'search', elapsed);
  director.addNoise(balance.noise.search * 0.3);
  audio.search();
  audio.pickup();
  pushMessage('翻出：' + res.items.map((i) => i.name).join('、'), 4);
  if (!meta.searched.includes(container.id)) meta.searched.push(container.id);
  saveMeta();
  if (meta.searched.length >= world.containers.length) {
    pushMessage('这片区域搜空了。没有可翻的地方了。', 6);
  }
}

function zoneWeightsFor(container) {
  const zone = zoneOfPoint(container.px, container.py);
  return balance.loot.zoneWeights[zone] || balance.loot.zoneWeights.suburb;
}

function zoneOfPoint(px, py) {
  if (world.inBase(px, py)) return 'station';
  const t = balance.meta.tilePx;
  for (const b of map.buildings) {
    const [x, y, w, h] = b.rect;
    if (px >= x * t && px <= (x + w) * t && py >= y * t && py <= (y + h) * t) return b.zone;
  }
  return 'suburb';
}

function endRun(alive, turned, opts = {}) {
  const rawValue = player ? player.supplyValue : 0;
  const value = alive ? (opts.dawn && opts.outside ? Math.floor(rawValue * 0.5) : rawValue) : 0;
  meta.runs += 1;
  meta.totalValue += value;
  meta.bestValue = Math.max(meta.bestValue, value);
  meta.day += 1;
  if (alive) meta.infection = player ? player.infection : 0;
  else meta.infection = turned ? 0 : player ? player.infection : 0;
  if (!alive) meta.deaths.push(turned ? '陈钢（感染末期）' : '陈钢');
  if (meta.searched.length >= (world ? world.containers.length : 0)) meta.cleared = true;
  if (companion && companion.dead && meta.companionAlive) {
    meta.companionAlive = false;
    if (!meta.deaths.includes('苏晚')) meta.deaths.push('苏晚');
  }
  saveMeta();

  lastRun = {
    alive,
    turned,
    value,
    supplies: player
      ? opts.dawn && opts.outside
        ? player.supplies.slice(0, Math.ceil(player.supplies.length / 2))
        : player.supplies.slice()
      : [],
    infection: player ? player.infection : 0,
    dawn: !!opts.dawn,
    outside: !!opts.outside,
    day: meta.day,
    cleared: meta.cleared,
    companionAlive: meta.companionAlive
  };
  runActive = false;
  screen = alive ? 'settle' : 'death';
  fillEndScreen(lastRun);
  showScreen(screen);
}

function fillEndScreen(run) {
  const counts = {};
  for (const it of run.supplies) counts[it.name] = (counts[it.name] || 0) + 1;
  const list = Object.entries(counts)
    .sort((a, b) => b[1] - a[1])
    .map(([name, n]) => `<span class="chip">${name} ×${n}</span>`)
    .join('');

  const host = document.getElementById('screen-' + (run.alive ? 'settle' : 'death'));
  host.innerHTML = `
    <div class="panel">
      <div class="tag">${run.alive ? 'DAY ' + (run.day - 1) + ' · RETURNED' : 'DAY ' + (run.day - 1) + ' · LOST'}</div>
      <h2>${run.alive ? (run.dawn && run.outside ? '你在外面熬到了天亮' : '回到了据点') : '你没能回来'}</h2>
      <p class="lead">${
        run.alive
          ? run.dawn && run.outside
            ? '天亮时你还站在街上。只带回来一半——另一半丢在了路上。'
            : '门在身后关上。今天带回来的东西，够撑一阵。'
          : run.turned
            ? '感染到了尽头。你不再是你。'
            : '这一趟，社区少了一个人。'
      }</p>
      <div class="stat-row">
        <div><b>${fmt(run.value)}</b><span>战利品价值</span></div>
        <div><b>${run.supplies.length}</b><span>件物资</span></div>
        <div><b>${Math.round(run.infection)}%</b><span>血疫感染</span></div>
        <div><b>第 ${run.day} 天</b><span>${run.alive ? '社区继续' : '带着缺口继续'}</span></div>
      </div>
      <div class="chips">${list || '<span class="chip muted">空手而归</span>'}</div>
      <p class="note-line">${
        run.cleared
          ? '这片区域已经搜空——Demo 到此为止。完整版里，这里会逼你迁徙到下一个区。'
          : '容器不会刷新。明天的资源，在还没翻过的地方。'
      }</p>
      <button id="btn-next" class="primary">${
        run.cleared ? '迁徙到下一区（区域重置，社区保留）' : '进入第 ' + run.day + ' 天'
      }</button>
      <button id="btn-title" class="ghost">回到标题</button>
    </div>
  `;
  host.querySelector('#btn-next').onclick = () => {
    if (run.alive) nextDay();
    else startRun();
  };
  host.querySelector('#btn-title').onclick = () => {
    runActive = false;
    buildTitleMeta();
    screen = 'title';
    showScreen('title');
  };
}

function nextDay() {
  if (meta.cleared) {
    // 区域搜空 → 迁徙：只重置“可搜刮资源”，幸存者与死亡记录保留
    meta.searched = [];
    meta.cleared = false;
    saveMeta();
    buildTitleMeta();
  }
  startRun();
}

function draw() {
  renderer.draw({
    world,
    player,
    companion,
    zombies,
    phase,
    elapsed,
    t01,
    remaining,
    director: director || { heat: 0, phase: 'build' },
    audio,
    messages,
    prompt: renderer.prompt || '',
    nearContainer: renderer.nearContainer || null,
    inBase: world.inBase(player.x, player.y),
    flashlight: flashOn,
    objective: !hasDeparted ? '去搜刮：便利店 / 公寓 / 诊所 / 路障街口' : '天黑前回到加油站据点'
  });
}

window.addEventListener('keydown', (e) => {
  if (e.code === 'F3' && renderer) renderer.debug = !renderer.debug;
  if (e.code === 'F1' && screen !== 'settle' && screen !== 'death') {
    screen = 'help';
    showScreen('help');
  }
});

document.getElementById('btn-start').onclick = () => startRun();
document.getElementById('btn-help').onclick = () => {
  screen = 'help';
  showScreen('help');
};
document.getElementById('btn-close-help').onclick = () => {
  screen = runActive ? 'playing' : 'title';
  showScreen(runActive ? 'none' : 'title');
};
document.getElementById('btn-wipe').onclick = () => {
  localStorage.removeItem(META_KEY);
  meta = loadMeta();
  buildTitleMeta();
};

boot();
