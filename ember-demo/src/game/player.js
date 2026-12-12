// 玩家：钢管近战（帧数据驱动）+ 耐力 + 翻滚无敌帧 + 濒死缓冲
export class Player {
  constructor(x, y, cfg, balance) {
    this.cfg = cfg;
    this.balance = balance;
    this.x = x;
    this.y = y;
    this.r = cfg.radius;
    this.hp = cfg.hp;
    this.hpMax = cfg.hp;
    this.stamina = cfg.stamina;
    this.staminaMax = cfg.stamina;
    this.infection = 0;
    this.infectionMax = cfg.infectedMax;
    this.downed = false;
    this.dead = false;
    this.turned = false;
    this.bleed = 0;
    this.reviveProgress = 0;
    this.facing = 0;
    this.state = 'idle';
    this.stateT = 0;
    this.comboIndex = 0;
    this.comboTimer = 0;
    this.queued = false;
    this.hasHit = false;
    this.dodgeT = 0;
    this.dodgeCd = 0;
    this.dodgeDirX = 0;
    this.dodgeDirY = 0;
    this.iframe = 0;
    this.staminaDelay = 0;
    this.durability = cfg.pipe.durability;
    this.inventory = { bandage: 2, antibiotic: 1 };
    this.supplies = [];
    this.stepTimer = 0;
    this.moving = false;
    this.speedNow = 0;
    this.reviveTarget = null;
  }

  get pipeBroken() {
    return this.durability <= 0;
  }

  get attackMoveScale() {
    return this.state === 'idle' ? 1 : 0.42;
  }

  update(dt, input, world, hooks) {
    const events = [];
    if (this.dead) return events;

    if (this.downed) {
      this.bleed -= dt;
      if (this.bleed <= 0) {
        this.dead = true;
        events.push({ type: 'death', turned: this.turned });
      }
      return events;
    }

    // 计时器
    this.iframe = Math.max(0, this.iframe - dt);
    this.dodgeCd = Math.max(0, this.dodgeCd - dt);
    this.comboTimer = Math.max(0, this.comboTimer - dt);
    this.staminaDelay = Math.max(0, this.staminaDelay - dt);

    const staminaCfg = this.cfg;
    if (this.staminaDelay <= 0 && this.stamina < this.staminaMax) {
      this.stamina = Math.min(this.staminaMax, this.stamina + staminaCfg.staminaRegen * dt);
    }

    // 翻滚
    if (this.dodgeT > 0) {
      this.dodgeT -= dt;
      const speed = staminaCfg.dodge.distance / staminaCfg.dodge.duration;
      const moved = world.moveCircle(this.x, this.y, this.r, this.dodgeDirX * speed * dt, this.dodgeDirY * speed * dt);
      this.x = moved.x;
      this.y = moved.y;
      this.speedNow = speed;
      return events;
    }

    const wantDodge = input.dodge && this.dodgeCd <= 0 && this.stamina >= staminaCfg.dodge.cost;
    if (wantDodge) {
      let dx = input.moveX;
      let dy = input.moveY;
      if (Math.hypot(dx, dy) < 0.2) {
        dx = Math.cos(this.facing);
        dy = Math.sin(this.facing);
      }
      const len = Math.hypot(dx, dy) || 1;
      this.dodgeDirX = dx / len;
      this.dodgeDirY = dy / len;
      this.dodgeT = staminaCfg.dodge.duration;
      this.stamina -= staminaCfg.dodge.cost;
      this.staminaDelay = staminaCfg.staminaRegenDelay;
      this.dodgeCd = staminaCfg.dodge.cooldown;
      this.iframe = staminaCfg.dodge.iframes;
      this.state = 'idle';
      this.stateT = 0;
      events.push({ type: 'dodge' });
      return events;
    }

    // 瞄准朝向
    this.facing = Math.atan2(input.aimY - this.y, input.aimX - this.x);

    // 移动
    const crouch = input.crouch && !input.sprint;
    let speed = crouch ? staminaCfg.crouchSpeed : input.sprint && this.stamina > 1 ? staminaCfg.sprintSpeed : staminaCfg.walkSpeed;
    speed *= this.attackMoveScale;

    let mx = input.moveX;
    let my = input.moveY;
    const mlen = Math.hypot(mx, my);
    if (mlen > 1) {
      mx /= mlen;
      my /= mlen;
    }
    this.moving = mlen > 0.05;
    this.speedNow = this.moving ? speed : 0;

    if (this.moving) {
      const moved = world.moveCircle(this.x, this.y, this.r, mx * speed * dt, my * speed * dt);
      this.x = moved.x;
      this.y = moved.y;

      if (input.sprint && !crouch) {
        this.stamina = Math.max(0, this.stamina - staminaCfg.sprintCost * dt);
        this.staminaDelay = staminaCfg.staminaRegenDelay;
      }

      // 自身脚步：噪声 + 听觉反馈
      this.stepTimer -= dt;
      const interval = input.sprint ? 0.32 : crouch ? 0.86 : 0.52;
      if (this.stepTimer <= 0) {
        this.stepTimer = interval;
        const noiseAmount = crouch ? this.balance.noise.crouch : input.sprint ? this.balance.noise.sprint : this.balance.noise.walk;
        events.push({ type: 'step', noise: noiseAmount, sprint: !!input.sprint, crouch });
      }
    } else {
      this.stepTimer = 0;
    }

    // 攻击输入
    const attackOk = !this.pipeBroken && this.stamina >= this.currentAttackCost();
    if (input.attackPressed) {
      if (this.state === 'idle' && attackOk) this.startAttack(events);
      else if ((this.state === 'active' || this.state === 'recovery') && this.comboIndex < staminaCfg.pipe.combo.length - 1) this.queued = true;
    }

    // 攻击状态机
    if (this.state !== 'idle') {
      this.stateT += dt;
      const move = staminaCfg.pipe.combo[this.comboIndex];
      const startup = move.startup / 60;
      const active = move.active / 60;
      const recovery = move.recovery / 60;

      if (this.state === 'startup' && this.stateT >= startup) {
        this.state = 'active';
        this.stateT = 0;
        this.hasHit = false;
        events.push({
          type: 'swing',
          combo: this.comboIndex,
          angle: this.facing,
          reach: move.reach,
          arc: move.arc,
          damage: move.dmg,
          knock: move.knock,
          name: move.name
        });
      } else if (this.state === 'active' && this.stateT >= active) {
        this.state = 'recovery';
        this.stateT = 0;
      } else if (this.state === 'recovery' && this.stateT >= recovery) {
        const canChain = this.queued && this.comboIndex < staminaCfg.pipe.combo.length - 1 && this.stamina >= this.currentAttackCost();
        this.state = 'idle';
        this.stateT = 0;
        this.queued = false;
        if (canChain) {
          this.comboIndex += 1;
          this.startAttack(events);
        } else {
          this.comboIndex = 0;
          this.comboTimer = 1.1;
        }
      }
    } else if (this.comboTimer <= 0) {
      this.comboIndex = 0;
    }

    return events;
  }

  currentAttackCost() {
    const move = this.cfg.pipe.combo[Math.min(this.comboIndex, this.cfg.pipe.combo.length - 1)];
    return move.stamina ?? this.cfg.attackStamina;
  }

  startAttack(events) {
    const move = this.cfg.pipe.combo[this.comboIndex];
    this.state = 'startup';
    this.stateT = 0;
    this.hasHit = false;
    this.stamina = Math.max(0, this.stamina - (move.stamina ?? this.cfg.attackStamina));
    this.staminaDelay = this.cfg.staminaRegenDelay;
    events.push({ type: 'attackStart', combo: this.comboIndex });
  }

  onHitConfirmed(count) {
    if (count <= 0) return;
    this.durability = Math.max(0, this.durability - this.cfg.pipe.durabilityPerHit * count);
  }

  applyDamage(amount, opts = {}) {
    if (this.dead || this.downed) return { applied: 0 };
    if (this.iframe > 0) return { applied: 0, dodged: true };
    this.hp = Math.max(0, this.hp - amount);
    if (opts.infection) this.infection = Math.min(this.infectionMax, this.infection + opts.infection);
    if (this.hp <= 0) {
      this.downed = true;
      this.bleed = this.cfg.downedBleedSec;
      this.state = 'idle';
      this.stateT = 0;
    }
    if (this.infection >= this.infectionMax) {
      this.downed = false;
      this.turned = true;
      this.dead = true;
    }
    return { applied: amount };
  }

  revive(hp = 40) {
    if (!this.downed) return false;
    this.downed = false;
    this.bleed = 0;
    this.hp = hp;
    this.infection = Math.min(this.infectionMax - 1, this.infection);
    this.iframe = 1.0;
    return true;
  }

  useItem(kind) {
    if ((this.inventory[kind] || 0) <= 0) return false;
    if (kind === 'bandage') {
      if (this.hp >= this.hpMax) return false;
      this.inventory.bandage -= 1;
      this.hp = Math.min(this.hpMax, this.hp + 30);
      return true;
    }
    if (kind === 'antibiotic') {
      if (this.infection <= 0) return false;
      this.inventory.antibiotic -= 1;
      this.infection = Math.max(0, this.infection - 40);
      return true;
    }
    return false;
  }

  addSupply(item) {
    this.supplies.push(item);
    if (item.id === 'bandage') this.inventory.bandage += 1;
    else if (item.id === 'antibiotic') this.inventory.antibiotic += 1;
    else if (item.id === 'patch' || item.id === 'painkiller') this.inventory.bandage += 1;
  }

  get supplyValue() {
    return this.supplies.reduce((sum, it) => sum + (it.value || 0), 0);
  }
}

// 同伴：跟随、近战、能把倒地的你拉起来（也可能会死）
export class Companion {
  constructor(x, y, cfg) {
    this.cfg = cfg;
    this.x = x;
    this.y = y;
    this.r = 14;
    this.hp = cfg.hp;
    this.hpMax = cfg.hp;
    this.downed = false;
    this.dead = false;
    this.bleed = 0;
    this.cooldown = 0;
    this.reviveT = 0;
    this.facing = 0;
    this.stepTimer = 0;
    this.attackFlash = 0;
  }

  update(dt, player, zombies, world, hooks) {
    const events = [];
    if (this.dead) return events;
    if (this.downed) {
      this.bleed -= dt;
      if (this.bleed <= 0) {
        this.dead = true;
        events.push({ type: 'companionDeath' });
      }
      return events;
    }

    this.cooldown = Math.max(0, this.cooldown - dt);
    this.attackFlash = Math.max(0, this.attackFlash - dt);

    // 优先救人
    if (player.downed && !player.dead && Math.hypot(player.x - this.x, player.y - this.y) < 70) {
      this.reviveT += dt;
      if (this.reviveT >= this.cfg.reviveChannelSec) {
        player.revive(40);
        this.reviveT = 0;
        events.push({ type: 'revivedPlayer' });
      }
      return events;
    }
    this.reviveT = 0;

    // 找最近威胁
    let target = null;
    let bestD = 260;
    for (const z of zombies) {
      if (z.dead) continue;
      const d = Math.hypot(z.x - this.x, z.y - this.y);
      if (d < bestD) {
        bestD = d;
        target = z;
      }
    }

    let tx = player.x;
    let ty = player.y;
    if (target) {
      tx = target.x;
      ty = target.y;
      if (bestD <= this.cfg.attackRange && this.cooldown <= 0) {
        this.cooldown = this.cfg.attackCooldown;
        this.attackFlash = 0.16;
        hooks.onCompanionHit(target, this.cfg.damage);
      }
    }

    const dx = tx - this.x;
    const dy = ty - this.y;
    const dist = Math.hypot(dx, dy);
    const stop = target ? this.cfg.attackRange * 0.8 : this.cfg.followDistance;
    if (dist > stop) {
      const speed = this.cfg.speed;
      const nx = dx / (dist || 1);
      const ny = dy / (dist || 1);
      const moved = world.moveCircle(this.x, this.y, this.r, nx * speed * dt, ny * speed * dt);
      this.x = moved.x;
      this.y = moved.y;
      this.facing = Math.atan2(ny, nx);
      this.stepTimer -= dt;
      if (this.stepTimer <= 0) {
        this.stepTimer = 0.52;
        events.push({ type: 'companionStep' });
      }
    }
    return events;
  }

  applyDamage(amount) {
    if (this.dead || this.downed) return;
    this.hp = Math.max(0, this.hp - amount);
    if (this.hp <= 0) {
      this.downed = true;
      this.bleed = this.cfg.downedBleedSec;
    }
  }

  revive() {
    if (!this.downed) return false;
    this.downed = false;
    this.bleed = 0;
    this.hp = Math.round(this.hpMax * 0.5);
    return true;
  }
}
