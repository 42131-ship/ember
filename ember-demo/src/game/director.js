// AI 导演：结构化不可预测——铺垫/高潮/喘息三相位
// 只调度“压力”，不凭空加血加伤；尸潮只在合理入口生成。
export class Director {
  constructor(cfg) {
    this.cfg = cfg;
    this.heat = 0;
    this.phase = 'build';
    this.holdTime = 0;
    this.peakLeft = 0;
    this.relaxLeft = 0;
    this.spawnTimer = this.rollInterval(false, 0);
    this.lastSpawnKind = 'none';
    this.spawnsTotal = 0;
  }

  rollInterval(night, heat) {
    const [min, max] = this.cfg.spawnInterval;
    const base = min + Math.random() * (max - min);
    const nightMul = night ? this.cfg.spawnIntervalNightMul : 1;
    const heatMul = 1 - 0.4 * heat;
    return Math.max(20, base * nightMul * heatMul);
  }

  addKill() {
    this.heat += this.cfg.intensity.fromKill;
  }

  addNoise(amount) {
    this.heat += this.cfg.intensity.fromNoise * Math.min(3, amount);
  }

  update(dt, ctx) {
    const c = this.cfg.intensity;
    if (ctx.night) this.heat += c.fromNight * dt;
    if (ctx.lowHp) this.heat += c.fromLowHp * dt;
    this.heat -= c.decay * dt;
    this.heat = Math.max(0, Math.min(1, this.heat));

    let spawned = false;
    let spawnKind = 'none';

    if (this.phase === 'relax') {
      this.relaxLeft -= dt;
      this.heat *= 0.99;
      if (this.relaxLeft <= 0) {
        this.phase = 'build';
        this.holdTime = 0;
      }
    } else if (this.phase === 'peak') {
      this.peakLeft -= dt;
      if (this.peakLeft <= 0) {
        this.phase = 'relax';
        this.relaxLeft = this.cfg.relaxDuration;
      }
    } else {
      if (this.heat >= 0.55) this.holdTime += dt;
      else this.holdTime = Math.max(0, this.holdTime - dt * 0.5);

      if (this.holdTime >= this.cfg.buildToPeak) {
        this.phase = 'peak';
        this.peakLeft = 8;
        this.holdTime = 0;
        spawned = true;
        spawnKind = 'peak';
      }
    }

    this.spawnTimer -= dt;
    const maxAlive = ctx.maxAlive + (ctx.night ? this.cfg.maxAliveBonusAtNight : 0);
    if (this.spawnTimer <= 0) {
      if (this.phase !== 'relax' && ctx.aliveCount < maxAlive) {
        spawned = true;
        spawnKind = spawnKind === 'peak' ? 'peak' : 'patrol';
      }
      this.spawnTimer = this.rollInterval(ctx.night, this.heat);
    }

    if (spawned) this.spawnsTotal += 1;
    if (spawnKind !== 'none') this.lastSpawnKind = spawnKind;

    return { phase: this.phase, spawned, spawnKind, heat: this.heat };
  }
}
