// 丧尸：单只蠢、群体聪明。五态：idle / alert / chase / attack / stagger
const IDLE = 'idle';
const ALERT = 'alert';
const CHASE = 'chase';
const ATTACK = 'attack';
const STAGGER = 'stagger';

export class Zombie {
  constructor(x, y, cfg, variant, rng, id) {
    const v = cfg.variants[variant] || cfg.variants.walker;
    this.id = id;
    this.variant = variant;
    this.v = v;
    this.cfg = cfg;
    this.x = x;
    this.y = y;
    this.r = cfg.radius;
    this.hp = cfg.hp * v.hpMul;
    this.hpMax = this.hp;
    this.speedIdle = cfg.idleSpeed * v.speedMul;
    this.speedChase = cfg.chaseSpeed * v.speedMul;
    this.speedAlert = cfg.alertSpeed * v.speedMul;
    this.damage = cfg.damage * v.dmgMul;
    this.facing = rng.range(0, Math.PI * 2);
    this.state = IDLE;
    this.stateT = 0;
    this.windupT = 0;
    this.cooldown = 0;
    this.dead = false;
    this.deathT = 0;
    this.target = null;
    this.lastSeen = null;
    this.lostT = 0;
    this.wander = { x, y };
    this.rng = rng;
    this.stepTimer = rng.range(0.2, 1.0);
    this.staggerT = 0;
    this.knockX = 0;
    this.knockY = 0;
    this.screamCd = rng.range(2, 5);
    this.flankSign = rng.chance(0.5) ? 1 : -1;
    this.flankIndex = id % 3;
    this.attackLanded = false;
    this.aggro = 0;
  }

  get stateLabel() {
    return { idle: '游荡', alert: '警觉', chase: '追击', attack: '攻击', stagger: '受击' }[this.state] || this.state;
  }

  canSee(player, world, night) {
    if (player.dead || player.downed) return false;
    const dx = player.x - this.x;
    const dy = player.y - this.y;
    const dist = Math.hypot(dx, dy);
    const range = night ? this.cfg.sightNight : this.cfg.sightDay;
    if (dist > range) return false;
    const ang = Math.atan2(dy, dx);
    let diff = Math.abs(((ang - this.facing + Math.PI * 3) % (Math.PI * 2)) - Math.PI);
    if (dist > 70 && diff > (this.cfg.fov * Math.PI) / 360) return false;
    return !world.lineBlocked(this.x, this.y, player.x, player.y);
  }

  hear(noises, world) {
    let heard = null;
    for (const n of noises) {
      const dist = Math.hypot(n.x - this.x, n.y - this.y);
      const mul = this.cfg.__nightHearingMul || 1;
      const radius = n.amount * this.cfg.hearingScale * mul;
      if (dist <= radius) {
        if (!world.lineBlocked(this.x, this.y, n.x, n.y) || dist < radius * 0.4) {
          if (!heard || n.t > heard.t) heard = n;
        }
      }
    }
    return heard;
  }

  update(dt, ctx) {
    const events = [];
    if (this.dead) {
      this.deathT += dt;
      return events;
    }
    if (this.cooldown <= 0) this.cooldown = 0;
    this.cooldown = Math.max(0, this.cooldown - dt);
    this.screamCd -= dt;

    if (this.state === STAGGER) {
      this.staggerT -= dt;
      this.x += this.knockX * dt;
      this.y += this.knockY * dt;
      this.knockX *= 0.86;
      this.knockY *= 0.86;
      if (this.staggerT <= 0) this.state = this.lastSeen ? CHASE : ALERT;
      return events;
    }

    const { player, companion, world, noises, night } = ctx;

    // 听觉
    const heard = this.hear(noises, world);
    const seesPlayer = this.canSee(player, world, night);

    if (seesPlayer) {
      this.lastSeen = { x: player.x, y: player.y };
      this.lostT = 0;
      this.aggro = Math.min(1, this.aggro + dt * 2);
      if (this.state === IDLE || this.state === ALERT) this.state = CHASE;
      if (this.variant === 'screamer' && this.screamCd <= 0 && this.state === CHASE) {
        this.screamCd = 7;
        events.push({ type: 'scream', x: this.x, y: this.y, radius: this.v.screamRadius || 420 });
      }
    } else if (heard && (this.state === IDLE || this.state === ALERT)) {
      this.lastSeen = { x: heard.x, y: heard.y };
      this.state = ALERT;
      this.stateT = 0;
    } else if (this.state === CHASE) {
      this.lostT += dt;
      if (this.lostT > this.cfg.giveUpSec) {
        this.state = ALERT;
        this.stateT = 0;
      }
    }

    // 同伴也会被咬
    let target = seesPlayer ? { x: player.x, y: player.y, isPlayer: true } : this.lastSeen;
    if (!target && companion && !companion.dead && !companion.downed) {
      const d = Math.hypot(companion.x - this.x, companion.y - this.y);
      if (d < 130) target = { x: companion.x, y: companion.y, isPlayer: false };
    }

    if (!target) {
      this.state = IDLE;
      this.wanderIdle(dt, world);
      this.scheduleStep(dt, events, 0.9);
      return events;
    }

    const dx = target.x - this.x;
    const dy = target.y - this.y;
    const dist = Math.hypot(dx, dy);
    this.facing = Math.atan2(dy, dx);

    // 攻击
    if (this.state === ATTACK) {
      this.windupT -= dt;
      if (this.windupT <= 0 && !this.attackLanded) {
        this.attackLanded = true;
        if (dist <= this.cfg.attackRange + 12) {
          events.push({ type: 'hitTarget', isPlayer: target.isPlayer, damage: this.damage });
        }
        this.cooldown = this.cfg.cooldown;
        this.state = CHASE;
      }
      return events;
    }

    if (this.state === CHASE && dist <= this.cfg.attackRange && this.cooldown <= 0 && this.mayAttack !== false) {
      this.state = ATTACK;
      this.windupT = this.cfg.windup;
      this.attackLanded = false;
      return events;
    }

    // 追击/警觉移动 + 侧翼
    const speed = this.state === CHASE ? this.speedChase : this.speedAlert;
    let mx = dx / (dist || 1);
    let my = dy / (dist || 1);

    if (this.state === CHASE && this.flankIndex > 0 && dist > 120) {
      const side = this.flankSign * (this.flankIndex === 2 ? -1 : 1) * 0.55;
      mx += -my * side;
      my += mx * side;
      const l = Math.hypot(mx, my) || 1;
      mx /= l;
      my /= l;
    }

    // 彼此分离，避免叠成一坨
    if (ctx.others) {
      let sx = 0;
      let sy = 0;
      for (const o of ctx.others) {
        if (o === this || o.dead) continue;
        const ox = this.x - o.x;
        const oy = this.y - o.y;
        const od = Math.hypot(ox, oy);
        if (od > 0 && od < 34) {
          sx += ox / od;
          sy += oy / od;
        }
      }
      mx += sx * 0.55;
      my += sy * 0.55;
      const l = Math.hypot(mx, my) || 1;
      mx /= l;
      my /= l;
    }

    const moved = world.moveCircle(this.x, this.y, this.r, mx * speed * dt, my * speed * dt);
    const blocked = Math.abs(moved.x - this.x) < 0.01 && Math.abs(moved.y - this.y) < 0.01;
    this.x = moved.x;
    this.y = moved.y;
    if (blocked && this.state === IDLE) {
      this.wander = { x: this.x + this.rng.range(-120, 120), y: this.y + this.rng.range(-120, 120) };
    }

    this.scheduleStep(dt, events, this.state === CHASE ? 0.62 : 1.05);
    return events;
  }

  wanderIdle(dt, world) {
    const d = Math.hypot(this.wander.x - this.x, this.wander.y - this.y);
    if (d < 18) {
      this.wander = { x: this.x + this.rng.range(-140, 140), y: this.y + this.rng.range(-140, 140) };
      return;
    }
    const mx = (this.wander.x - this.x) / d;
    const my = (this.wander.y - this.y) / d;
    this.facing = Math.atan2(my, mx);
    const moved = world.moveCircle(this.x, this.y, this.r, mx * this.speedIdle * dt, my * this.speedIdle * dt);
    this.x = moved.x;
    this.y = moved.y;
  }

  scheduleStep(dt, events, base) {
    this.stepTimer -= dt;
    if (this.stepTimer <= 0) {
      // 丧尸脚步：无规律、带拖曳
      this.stepTimer = this.rng.range(base * 0.55, base * 1.9);
      events.push({ type: 'step', drag: this.rng.chance(0.35), variant: this.variant });
    }
  }

  takeDamage(amount, knock, angle) {
    if (this.dead) return { killed: false };
    this.hp -= amount;
    if (this.hp <= 0) {
      this.dead = true;
      this.deathT = 0;
      return { killed: true, x: this.x, y: this.y, variant: this.variant };
    }
    const staggerChance = 1 - this.cfg.staggerResist;
    if (this.rng.chance(Math.min(0.95, staggerChance + knock / 400))) {
      this.state = STAGGER;
      this.staggerT = this.cfg.stagger;
      this.knockX = Math.cos(angle) * knock * 3.2;
      this.knockY = Math.sin(angle) * knock * 3.2;
      this.lastSeen = { x: this.x + Math.cos(angle) * 40, y: this.y + Math.sin(angle) * 40 };
    } else if (this.state === IDLE) {
      this.state = ALERT;
      this.lastSeen = { x: this.x, y: this.y };
    }
    return { killed: false };
  }
}

export function spawnGroup(spawnPoints, cfg, rng, zombies, idStart, forceVariant) {
  const [min, max] = cfg.groupSize;
  const size = Math.floor(rng.range(min, max + 1));
  const point = spawnPoints[Math.floor(rng.range(0, spawnPoints.length))];
  const created = [];
  for (let i = 0; i < size; i++) {
    const ox = (rng.next() - 0.5) * 70;
    const oy = (rng.next() - 0.5) * 70;
    let variant = forceVariant || 'walker';
    if (!forceVariant) {
      const roll = rng.next();
      if (roll > 0.92) variant = 'bloater';
      else if (roll > 0.78) variant = 'screamer';
    }
    created.push(new Zombie(point.x + ox, point.y + oy, cfg, variant, rng, idStart + i));
  }
  return created;
}
