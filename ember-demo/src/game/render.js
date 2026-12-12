import { formatClock } from '../game/timecycle.js';
import { containerTypeInfo } from '../game/loot.js';

const W = 1280;
const H = 720;

const PALETTE = {
  bg: '#0b0c0e',
  street: '#191c21',
  streetAlt: '#1c2026',
  interior: '#24282f',
  wall: '#2e343d',
  wallTop: '#3c444e',
  ink: '#e8e6e1',
  sub: '#9aa0a6',
  dim: '#6b7078',
  ember: '#e8541e',
  ember2: '#ff7a3c',
  gold: '#d9a441',
  teal: '#3fa796',
  blood: '#8a2b22',
  cold: '#cfd6da'
};

function hash2(x, y) {
  let h = x * 374761393 + y * 668265263;
  h = (h ^ (h >> 13)) * 1274126177;
  return ((h ^ (h >> 16)) >>> 0) / 4294967296;
}

export class Renderer {
  constructor(canvas, balance, map) {
    this.canvas = canvas;
    this.ctx = canvas.getContext('2d');
    this.balance = balance;
    this.map = map;
    canvas.width = W;
    canvas.height = H;
    this.cam = { x: 0, y: 0 };
    this.lightCanvas = document.createElement('canvas');
    this.lightCanvas.width = W;
    this.lightCanvas.height = H;
    this.lightCtx = this.lightCanvas.getContext('2d');
    this.shade = new Map();
    this.tile = balance.meta.tilePx;
    this.debug = false;
    this.time = 0;
  }

  tileShade(tx, ty) {
    const key = `${tx},${ty}`;
    let v = this.shade.get(key);
    if (v === undefined) {
      v = hash2(tx, ty);
      this.shade.set(key, v);
    }
    return v;
  }

  worldToScreen(x, y) {
    return { x: x - this.cam.x + W / 2, y: y - this.cam.y + H / 2 };
  }

  screenToWorld(sx, sy) {
    return { x: sx - W / 2 + this.cam.x, y: sy - H / 2 + this.cam.y };
  }

  updateCamera(player, dt) {
    const tx = player.x;
    const ty = player.y;
    const k = Math.min(1, dt * 7.5);
    this.cam.x += (tx - this.cam.x) * k;
    this.cam.y += (ty - this.cam.y) * k;
    const halfW = W / 2;
    const halfH = H / 2;
    const worldW = this.map.meta.width * this.tile;
    const worldH = this.map.meta.height * this.tile;
    this.cam.x = Math.max(halfW - 40, Math.min(worldW - halfW + 40, this.cam.x));
    this.cam.y = Math.max(halfH - 40, Math.min(worldH - halfH + 40, this.cam.y));
  }

  draw(state) {
    const ctx = this.ctx;
    this.time = state.elapsed;
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.fillStyle = PALETTE.bg;
    ctx.fillRect(0, 0, W, H);

    this.drawFloor(ctx, state);
    this.drawDecals(ctx, state);
    this.drawBaseZone(ctx, state);
    this.drawContainers(ctx, state);
    this.drawDoors(ctx, state);
    this.drawCompanion(ctx, state);
    this.drawZombies(ctx, state);
    this.drawPlayer(ctx, state);
    this.drawLighting(ctx, state);

    this.drawHUD(ctx, state);
    this.drawSoundViz(ctx, state);
    if (this.debug) this.drawDebug(ctx, state);
  }

  visibleTiles() {
    const t = this.tile;
    const minX = Math.max(0, Math.floor((this.cam.x - W / 2) / t) - 1);
    const maxX = Math.min(this.map.meta.width - 1, Math.ceil((this.cam.x + W / 2) / t) + 1);
    const minY = Math.max(0, Math.floor((this.cam.y - H / 2) / t) - 1);
    const maxY = Math.min(this.map.meta.height - 1, Math.ceil((this.cam.y + H / 2) / t) + 1);
    return { minX, maxX, minY, maxY };
  }

  isInterior(tx, ty) {
    for (const b of this.map.buildings) {
      const [x, y, w, h] = b.rect;
      if (tx > x && tx < x + w - 1 && ty > y && ty < y + h - 1) return b;
    }
    return null;
  }

  drawFloor(ctx, state) {
    const t = this.tile;
    const { minX, maxX, minY, maxY } = this.visibleTiles();
    for (let ty = minY; ty <= maxY; ty++) {
      for (let tx = minX; tx <= maxX; tx++) {
        const s = this.worldToScreen(tx * t, ty * t);
        const b = this.isInterior(tx, ty);
        const v = this.tileShade(tx, ty);
        let color;
        if (b) color = b.safe ? '#272a25' : PALETTE.interior;
        else color = v > 0.5 ? PALETTE.street : PALETTE.streetAlt;
        ctx.fillStyle = color;
        ctx.fillRect(s.x, s.y, t + 0.6, t + 0.6);
        if (v > 0.93 && !b) {
          ctx.fillStyle = 'rgba(0,0,0,0.25)';
          ctx.fillRect(s.x + 6, s.y + 10, t - 14, 3);
        }
      }
    }

    // 墙体
    for (let ty = minY; ty <= maxY; ty++) {
      for (let tx = minX; tx <= maxX; tx++) {
        if (!state.world.isWallTile(tx, ty)) continue;
        const s = this.worldToScreen(tx * t, ty * t);
        ctx.fillStyle = PALETTE.wall;
        ctx.fillRect(s.x, s.y, t, t);
        ctx.fillStyle = PALETTE.wallTop;
        ctx.fillRect(s.x, s.y, t, 6);
        ctx.fillStyle = 'rgba(0,0,0,0.35)';
        ctx.fillRect(s.x, s.y + t - 5, t, 5);
      }
    }
  }

  drawBaseZone(ctx, state) {
    const b = state.world.baseRect;
    if (!b) return;
    const t = this.tile;
    const s = this.worldToScreen(b.x * t, b.y * t);
    ctx.save();
    ctx.strokeStyle = 'rgba(217,164,65,0.22)';
    ctx.setLineDash([10, 8]);
    ctx.lineWidth = 2;
    ctx.strokeRect(s.x + 3, s.y + 3, b.w * t - 6, b.h * t - 6);
    ctx.restore();
  }

  drawDecals(ctx, state) {
    for (const d of state.world.decals) {
      const s = this.worldToScreen(d.x, d.y);
      ctx.fillStyle = d.kind === 'blood' ? 'rgba(138,43,34,0.5)' : 'rgba(0,0,0,0.25)';
      ctx.beginPath();
      ctx.ellipse(s.x, s.y, d.r, d.r * 0.68, d.rot || 0, 0, Math.PI * 2);
      ctx.fill();
    }
  }

  drawContainers(ctx, state) {
    const t = this.tile;
    for (const c of state.world.containers) {
      const s = this.worldToScreen(c.px, c.py);
      const info = containerTypeInfo(c.type);
      const searched = c.searched;
      const size = t * 0.62;
      ctx.save();
      ctx.translate(s.x, s.y);
      if (searched) {
        ctx.rotate(0.22);
        ctx.globalAlpha = 0.55;
        ctx.fillStyle = '#2b2f35';
        ctx.fillRect(-size / 2, -size / 2, size, size * 0.8);
        ctx.strokeStyle = 'rgba(0,0,0,0.6)';
        ctx.strokeRect(-size / 2, -size / 2, size, size * 0.8);
      } else {
        ctx.fillStyle = info.secure ? '#3a3226' : '#33383f';
        ctx.fillRect(-size / 2, -size / 2, size, size * 0.85);
        ctx.fillStyle = 'rgba(255,255,255,0.08)';
        ctx.fillRect(-size / 2, -size / 2, size, 4);
        if (info.secure) {
          ctx.strokeStyle = PALETTE.gold;
          ctx.globalAlpha = 0.55 + 0.25 * Math.sin(this.time * 2.2);
          ctx.lineWidth = 1.6;
          ctx.strokeRect(-size / 2, -size / 2, size, size * 0.85);
          ctx.globalAlpha = 1;
          ctx.fillStyle = PALETTE.gold;
          ctx.fillRect(-2, size * 0.1, 4, 6);
        }
      }
      ctx.restore();

      const near = state.nearContainer && state.nearContainer.container === c;
      if (near) {
        ctx.strokeStyle = 'rgba(207,214,218,0.7)';
        ctx.lineWidth = 1.5;
        ctx.strokeRect(s.x - t * 0.42, s.y - t * 0.42, t * 0.84, t * 0.84);
      }
    }
  }

  drawDoors(ctx, state) {
    const t = this.tile;
    for (const door of state.world.doors.values()) {
      const s = this.worldToScreen(door.tx * t, door.ty * t);
      ctx.save();
      if (door.open) {
        ctx.fillStyle = 'rgba(63,167,150,0.22)';
        ctx.fillRect(s.x + 4, s.y + 4, t - 8, t - 8);
        ctx.strokeStyle = 'rgba(63,167,150,0.6)';
        ctx.lineWidth = 2;
        ctx.strokeRect(s.x + 4, s.y + 4, t - 8, t - 8);
      } else {
        ctx.fillStyle = '#3b3128';
        ctx.fillRect(s.x + 2, s.y + 2, t - 4, t - 4);
        ctx.fillStyle = PALETTE.gold;
        ctx.fillRect(s.x + t - 12, s.y + t / 2 - 2, 4, 4);
      }
      ctx.restore();
    }
  }

  drawPlayer(ctx, state) {
    const p = state.player;
    const s = this.worldToScreen(p.x, p.y);
    ctx.save();
    ctx.translate(s.x, s.y);

    // 影子
    ctx.fillStyle = 'rgba(0,0,0,0.42)';
    ctx.beginPath();
    ctx.ellipse(0, 10, 18, 9, 0, 0, Math.PI * 2);
    ctx.fill();

    if (p.downed) {
      ctx.rotate(1.2);
      ctx.fillStyle = '#5a4038';
      ctx.beginPath();
      ctx.ellipse(0, 0, 22, 12, 0, 0, Math.PI * 2);
      ctx.fill();
      ctx.fillStyle = PALETTE.ember;
      ctx.beginPath();
      ctx.arc(14, 0, 4, 0, Math.PI * 2);
      ctx.fill();
      ctx.restore();
      return;
    }

    // 攻击扇形
    if (p.state === 'active') {
      const move = p.cfg.pipe.combo[p.comboIndex];
      ctx.save();
      ctx.rotate(p.facing);
      const grad = ctx.createRadialGradient(0, 0, 10, 0, 0, move.reach);
      grad.addColorStop(0, 'rgba(255,122,60,0.34)');
      grad.addColorStop(1, 'rgba(255,122,60,0)');
      ctx.fillStyle = grad;
      ctx.beginPath();
      ctx.moveTo(0, 0);
      ctx.arc(0, 0, move.reach, (-move.arc / 2) * Math.PI / 180, (move.arc / 2) * Math.PI / 180);
      ctx.closePath();
      ctx.fill();
      ctx.restore();
    }

    // 身体
    const bodyColor = p.iframe > 0 ? '#8fb3c8' : '#3d4650';
    ctx.fillStyle = bodyColor;
    ctx.beginPath();
    ctx.arc(0, 0, 14, 0, Math.PI * 2);
    ctx.fill();
    ctx.strokeStyle = 'rgba(232,230,225,0.55)';
    ctx.lineWidth = 2;
    ctx.stroke();

    // 朝向 + 钢管
    ctx.save();
    ctx.rotate(p.facing);
    const pipeLen = p.state === 'active' ? 34 : 26;
    const swingOffset = p.state === 'active' ? -0.35 : 0.15;
    ctx.rotate(swingOffset);
    ctx.strokeStyle = p.pipeBroken ? '#5c5350' : '#c9cfd4';
    ctx.lineWidth = 4;
    ctx.lineCap = 'round';
    ctx.beginPath();
    ctx.moveTo(6, 0);
    ctx.lineTo(pipeLen, 0);
    ctx.stroke();
    ctx.restore();

    // 手电光锥（视觉）
    ctx.restore();

    // 耐力环
    const ratio = p.stamina / p.staminaMax;
    if (ratio < 0.999) {
      ctx.save();
      ctx.strokeStyle = ratio > 0.35 ? 'rgba(207,214,218,0.55)' : 'rgba(232,84,30,0.8)';
      ctx.lineWidth = 3;
      ctx.beginPath();
      ctx.arc(s.x, s.y, 21, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * ratio);
      ctx.stroke();
      ctx.restore();
    }
  }

  drawCompanion(ctx, state) {
    const c = state.companion;
    if (!c || c.dead) return;
    const s = this.worldToScreen(c.x, c.y);
    ctx.save();
    ctx.translate(s.x, s.y);
    ctx.fillStyle = 'rgba(0,0,0,0.35)';
    ctx.beginPath();
    ctx.ellipse(0, 9, 14, 7, 0, 0, Math.PI * 2);
    ctx.fill();
    if (c.downed) {
      ctx.rotate(1.3);
      ctx.fillStyle = '#3f4f4b';
      ctx.beginPath();
      ctx.ellipse(0, 0, 18, 10, 0, 0, Math.PI * 2);
      ctx.fill();
    } else {
      ctx.fillStyle = PALETTE.teal;
      ctx.globalAlpha = 0.9;
      ctx.beginPath();
      ctx.arc(0, 0, 11, 0, Math.PI * 2);
      ctx.fill();
      ctx.globalAlpha = 1;
      ctx.fillStyle = '#16302c';
      ctx.beginPath();
      ctx.arc(Math.cos(c.facing) * 7, Math.sin(c.facing) * 7, 4, 0, Math.PI * 2);
      ctx.fill();
      if (c.attackFlash > 0) {
        ctx.strokeStyle = PALETTE.teal;
        ctx.lineWidth = 2;
        ctx.beginPath();
        ctx.arc(0, 0, 20, c.facing - 0.5, c.facing + 0.5);
        ctx.stroke();
      }
    }
    ctx.restore();
  }

  drawZombies(ctx, state) {
    for (const z of state.zombies) {
      const s = this.worldToScreen(z.x, z.y);
      if (s.x < -80 || s.x > W + 80 || s.y < -80 || s.y > H + 80) continue;
      ctx.save();
      ctx.translate(s.x, s.y);
      const alpha = z.dead ? Math.max(0, 1 - z.deathT / 6) : 1;
      ctx.globalAlpha = alpha;

      ctx.fillStyle = 'rgba(0,0,0,0.35)';
      ctx.beginPath();
      ctx.ellipse(0, 8, 13, 6, 0, 0, Math.PI * 2);
      ctx.fill();

      if (z.dead) {
        ctx.rotate(1.45);
      } else {
        const sway = Math.sin(this.time * (z.state === 'chase' ? 9 : 3) + z.id) * 0.12;
        ctx.rotate(sway);
      }

      const skin = z.variant === 'bloater' ? '#4a5a42' : z.variant === 'screamer' ? '#5b4652' : '#4a4f4b';
      ctx.fillStyle = skin;
      ctx.beginPath();
      ctx.arc(0, 0, z.variant === 'bloater' ? 17 : 13, 0, Math.PI * 2);
      ctx.fill();

      // 眼睛：警觉/追击时发红
      if (!z.dead) {
        const alerted = z.state === 'chase' || z.state === 'attack' || z.state === 'alert';
        ctx.fillStyle = alerted ? 'rgba(232,84,30,0.95)' : 'rgba(150,150,140,0.35)';
        const ex = Math.cos(z.facing) * 7;
        const ey = Math.sin(z.facing) * 7;
        ctx.beginPath();
        ctx.arc(ex - 2, ey - 2, 1.6, 0, Math.PI * 2);
        ctx.arc(ex + 2, ey + 2, 1.6, 0, Math.PI * 2);
        ctx.fill();
      }

      // 攻击前摇：可读的抬手
      if (z.state === 'attack' && !z.dead) {
        const t = 1 - z.windupT / z.cfg.windup;
        ctx.strokeStyle = `rgba(232,84,30,${0.25 + 0.55 * t})`;
        ctx.lineWidth = 2.5;
        ctx.beginPath();
        ctx.arc(0, 0, 20 + 6 * t, z.facing - 0.6, z.facing + 0.6);
        ctx.stroke();
      }

      ctx.globalAlpha = 1;
      ctx.restore();
    }
  }

  drawLighting(ctx, state) {
    const lc = this.lightCtx;
    const light = state.phase.light;
    lc.setTransform(1, 0, 0, 1, 0, 0);
    lc.clearRect(0, 0, W, H);

    const darkness = 1 - light;
    if (darkness <= 0.02) return;

    lc.fillStyle = `rgba(6,7,9,${0.82 * darkness})`;
    lc.fillRect(0, 0, W, H);

    lc.globalCompositeOperation = 'destination-out';

    const p = this.worldToScreen(state.player.x, state.player.y);
    const flashOn = state.flashlight;
    const pRadius = flashOn ? 300 : 180;
    const pGrad = lc.createRadialGradient(p.x, p.y, 6, p.x, p.y, pRadius);
    pGrad.addColorStop(0, 'rgba(0,0,0,0.95)');
    pGrad.addColorStop(0.55, 'rgba(0,0,0,0.55)');
    pGrad.addColorStop(1, 'rgba(0,0,0,0)');
    lc.fillStyle = pGrad;
    lc.beginPath();
    lc.arc(p.x, p.y, pRadius, 0, Math.PI * 2);
    lc.fill();

    for (const lamp of this.map.lamps) {
      const s = this.worldToScreen(lamp.x * this.tile, lamp.y * this.tile);
      const r = lamp.r;
      const g = lc.createRadialGradient(s.x, s.y, 8, s.x, s.y, r);
      g.addColorStop(0, 'rgba(0,0,0,0.8)');
      g.addColorStop(1, 'rgba(0,0,0,0)');
      lc.fillStyle = g;
      lc.beginPath();
      lc.arc(s.x, s.y, r, 0, Math.PI * 2);
      lc.fill();
    }
    lc.globalCompositeOperation = 'source-over';

    ctx.drawImage(this.lightCanvas, 0, 0);

    // 夜色偏冷
    if (state.phase.id === 'night') {
      ctx.fillStyle = 'rgba(30,52,84,0.16)';
      ctx.fillRect(0, 0, W, H);
    } else if (state.phase.id === 'dusk') {
      ctx.fillStyle = 'rgba(120,60,30,0.1)';
      ctx.fillRect(0, 0, W, H);
    }
  }

  drawHUD(ctx, state) {
    const p = state.player;

    // 低血：边缘失血晕染（不显示数字）
    const hpRatio = p.hp / p.hpMax;
    if (hpRatio < 0.65) {
      const strength = 1 - hpRatio / 0.65;
      const g = ctx.createRadialGradient(W / 2, H / 2, H * 0.32, W / 2, H / 2, H * 0.75);
      g.addColorStop(0, 'rgba(0,0,0,0)');
      g.addColorStop(1, `rgba(138,43,34,${0.42 * strength})`);
      ctx.fillStyle = g;
      ctx.fillRect(0, 0, W, H);
    }

    // 感染：左手腕胶带刻度（左下）
    const infRatio = p.infection / p.infectionMax;
    ctx.save();
    ctx.translate(56, H - 96);
    ctx.rotate(-0.12);
    ctx.fillStyle = 'rgba(20,22,26,0.75)';
    ctx.fillRect(-18, -44, 36, 88);
    const ticks = 8;
    for (let i = 0; i < ticks; i++) {
      const on = i / ticks < infRatio;
      ctx.fillStyle = on ? PALETTE.ember : 'rgba(154,160,166,0.35)';
      ctx.fillRect(-12, 34 - i * 10, 24, 4);
    }
    ctx.restore();
    const infDanger = infRatio > 0.6;
    if (infDanger) {
      ctx.save();
      ctx.globalAlpha = 0.18 + 0.12 * Math.sin(this.time * 6);
      ctx.strokeStyle = PALETTE.ember;
      ctx.lineWidth = 3;
      ctx.strokeRect(-20, -46, 40, 92);
      ctx.restore();
    }

    // 指南针
    const bearing = ((p.facing * 180) / Math.PI + 360) % 360;
    ctx.save();
    ctx.fillStyle = 'rgba(0,0,0,0.35)';
    ctx.fillRect(W / 2 - 190, 18, 380, 26);
    ctx.strokeStyle = 'rgba(154,160,166,0.35)';
    ctx.lineWidth = 1;
    ctx.strokeRect(W / 2 - 190, 18, 380, 26);
    for (let i = -180; i <= 180; i += 15) {
      const x = W / 2 + (i / 180) * 180;
      const major = i % 45 === 0;
      ctx.fillStyle = major ? 'rgba(232,230,225,0.75)' : 'rgba(154,160,166,0.3)';
      ctx.fillRect(x, 30, 1, major ? 10 : 5);
    }
    const dirs = [['北', '0'], ['东', '90'], ['南', '180'], ['西', '270']];
    ctx.font = '12px ui-monospace, monospace';
    ctx.textAlign = 'center';
    for (const [label] of dirs) {
      // 只画正北/正东/正南/正西中距离最近的两个，避免拥挤
      if (label === '北' || label === '东' || label === '南' || label === '西') {
        const deg = { 北: 0, 东: 90, 南: 180, 西: 270 }[label];
        let d = ((deg - bearing + 540) % 360) - 180;
        if (Math.abs(d) < 170) {
          ctx.fillStyle = 'rgba(232,230,225,0.8)';
          ctx.fillText(label, W / 2 + (d / 180) * 180, 42);
        }
      }
    }
    ctx.fillStyle = PALETTE.ember;
    ctx.fillRect(W / 2 - 1, 18, 2, 26);
    // 朝向数字（弱化）
    ctx.fillStyle = 'rgba(154,160,166,0.55)';
    ctx.font = '11px ui-monospace, monospace';
    ctx.fillText(`${Math.round(bearing)}°`, W / 2, 60);
    ctx.restore();

    // 左上：时段 + 剩余时间
    ctx.save();
    ctx.font = '13px ui-monospace, monospace';
    ctx.textAlign = 'left';
    ctx.fillStyle = 'rgba(232,230,225,0.75)';
    ctx.fillText(`${state.phase.name}  ${formatClock((state.t01 + 0.25) % 1)}`, 28, 36);
    ctx.fillStyle = 'rgba(154,160,166,0.5)';
    ctx.fillText(`本日剩余 ${Math.max(0, Math.ceil(state.remaining))}s`, 28, 56);
    if (state.phase.id === 'dusk' || state.phase.id === 'night') {
      ctx.fillStyle = PALETTE.ember;
      ctx.fillText('天黑了，该回家', 28, 76);
    }
    ctx.restore();

    // 右下：物资与道具
    ctx.save();
    ctx.font = '13px ui-monospace, monospace';
    ctx.textAlign = 'right';
    const x = W - 28;
    let y = H - 96;
    ctx.fillStyle = 'rgba(154,160,166,0.55)';
    ctx.fillText(`钢管耐久 ${Math.round(p.durability)}%`, x, y);
    y += 20;
    ctx.fillStyle = 'rgba(207,214,218,0.8)';
    ctx.fillText(`[1] 绷带 ×${p.inventory.bandage}   [2] 抗生素 ×${p.inventory.antibiotic}`, x, y);
    y += 20;
    ctx.fillStyle = PALETTE.gold;
    ctx.fillText(`战利品 ${p.supplies.length} 件 · 价值 ${p.supplyValue}`, x, y);
    ctx.restore();

    // 交互提示
    if (state.prompt) {
      ctx.save();
      ctx.textAlign = 'center';
      ctx.font = '15px system-ui, sans-serif';
      const text = state.prompt;
      const w = ctx.measureText(text).width + 28;
      ctx.fillStyle = 'rgba(0,0,0,0.6)';
      ctx.fillRect(W / 2 - w / 2, H - 132, w, 32);
      ctx.strokeStyle = 'rgba(207,214,218,0.35)';
      ctx.strokeRect(W / 2 - w / 2, H - 132, w, 32);
      ctx.fillStyle = PALETTE.ink;
      ctx.fillText(text, W / 2, H - 110);
      ctx.restore();
    }

    // 同伴状态（只在据点内看得到，呼应“出门不知道家里怎样”）
    if (state.companion && !state.companion.dead) {
      ctx.save();
      ctx.font = '12px ui-monospace, monospace';
      ctx.textAlign = 'left';
      const c = state.companion;
      ctx.fillStyle = c.downed ? PALETTE.ember : 'rgba(63,167,150,0.8)';
      ctx.fillText(
        `${c.cfg.name} ${c.downed ? '倒地 ' + Math.ceil(c.bleed) + 's' : Math.ceil((c.hp / c.hpMax) * 100) + '%'}`,
        28,
        H - 24
      );
      ctx.restore();
    }

    // 消息
    if (state.messages && state.messages.length) {
      ctx.save();
      ctx.textAlign = 'center';
      ctx.font = '14px system-ui, sans-serif';
      state.messages.slice(-4).forEach((m, i, arr) => {
        const alpha = 0.35 + 0.65 * ((i + 1) / arr.length);
        ctx.fillStyle = `rgba(232,230,225,${alpha})`;
        ctx.fillText(m.text, W / 2, 100 + i * 22);
      });
      ctx.restore();
    }

    // 目标提示
    if (!state.inBase && state.phase.id !== 'night' && state.objective) {
      ctx.save();
      ctx.textAlign = 'center';
      ctx.font = '13px system-ui, sans-serif';
      ctx.fillStyle = 'rgba(217,164,65,0.7)';
      ctx.fillText(state.objective, W / 2, H - 176);
      ctx.restore();
    }
  }

  drawSoundViz(ctx, state) {
    const nowMs = performance.now();
    const events = state.audio.visualEvents.filter((e) => nowMs - e.t < 900);
    for (const e of events) {
      const age = (nowMs - e.t) / 900;
      const alpha = (1 - age) * Math.min(1, e.strength * 1.6);
      if (alpha <= 0.02) continue;
      const human = e.kind === 'human';
      const color = human ? '207,214,218' : '232,84,30';
      const cx = e.pan >= 0 ? W - 24 : 24;
      const cy = H / 2;
      ctx.save();
      ctx.globalAlpha = alpha;
      ctx.fillStyle = `rgba(${color},0.85)`;
      const h = human ? 34 : 22;
      ctx.beginPath();
      if (e.pan >= 0) {
        ctx.moveTo(W - 8, cy - h / 2);
        ctx.lineTo(W - 30, cy);
        ctx.lineTo(W - 8, cy + h / 2);
      } else {
        ctx.moveTo(8, cy - h / 2);
        ctx.lineTo(30, cy);
        ctx.lineTo(8, cy + h / 2);
      }
      ctx.closePath();
      ctx.fill();
      ctx.restore();
    }
  }

  drawDebug(ctx, state) {
    ctx.save();
    ctx.font = '11px ui-monospace, monospace';
    ctx.fillStyle = 'rgba(63,167,150,0.9)';
    let y = 96;
    for (const z of state.zombies) {
      if (z.dead) continue;
      const s = this.worldToScreen(z.x, z.y);
      ctx.fillText(`${z.stateLabel} ${Math.round(z.hp)}`, s.x - 18, s.y - 22);
    }
    ctx.fillStyle = 'rgba(217,164,65,0.9)';
    ctx.fillText(`heat ${state.director.heat.toFixed(2)}  phase ${state.director.phase}  alive ${state.zombies.filter((z) => !z.dead).length}`, 28, y);
    y += 16;
    ctx.fillText(`noise ${state.world.noises.length}  searched ${state.world.containers.filter((c) => c.searched).length}/${state.world.containers.length}`, 28, y);
    ctx.restore();
  }
}
