import { rollContainer, containerTypeInfo, createLootRuntime } from './loot.js';

const FLOOR = 0;
const WALL = 1;

export class World {
  constructor(map, balance, seed) {
    this.map = map;
    this.balance = balance;
    this.tile = balance.meta.tilePx;
    this.w = map.meta.width;
    this.h = map.meta.height;
    this.grid = new Uint8Array(this.w * this.h);
    this.doors = new Map();
    this.noises = [];
    this.decals = [];
    this.baseRect = null;
    this.seed = seed;
    this.loot = createLootRuntime(seed);
    this.build();
    this.containers = map.containers.map((c) => ({
      ...c,
      px: (c.tx + 0.5) * this.tile,
      py: (c.ty + 0.5) * this.tile,
      searched: false,
      info: containerTypeInfo(c.type)
    }));
  }

  build() {
    this.grid.fill(FLOOR);
    for (let x = 0; x < this.w; x++) {
      this.setWall(x, 0);
      this.setWall(x, this.h - 1);
    }
    for (let y = 0; y < this.h; y++) {
      this.setWall(0, y);
      this.setWall(this.w - 1, y);
    }

    for (const b of this.map.buildings) {
      const [bx, by, bw, bh] = b.rect;
      for (let x = bx; x < bx + bw; x++) {
        this.setWall(x, by);
        this.setWall(x, by + bh - 1);
      }
      for (let y = by; y < by + bh; y++) {
        this.setWall(bx, y);
        this.setWall(bx + bw - 1, y);
      }
      if (b.door) {
        const [dx, dy] = b.door;
        this.clearWall(dx, dy);
        this.doors.set(`${dx},${dy}`, { tx: dx, ty: dy, open: false, building: b.id, name: b.name });
        this.grid[this.idx(dx, dy)] = WALL; // 关着的门等同墙体
      }
      if (b.safe) this.baseRect = { x: bx, y: by, w: bw, h: bh };
    }

    for (const [x, y, w, h] of this.map.barricades || []) {
      for (let ix = x; ix < x + w; ix++) {
        for (let iy = y; iy < y + h; iy++) this.setWall(ix, iy);
      }
    }
  }

  idx(tx, ty) {
    return ty * this.w + tx;
  }

  setWall(tx, ty) {
    if (tx < 0 || ty < 0 || tx >= this.w || ty >= this.h) return;
    this.grid[this.idx(tx, ty)] = WALL;
  }

  clearWall(tx, ty) {
    if (tx < 0 || ty < 0 || tx >= this.w || ty >= this.h) return;
    this.grid[this.idx(tx, ty)] = FLOOR;
  }

  // 门格：关 = 阻挡，开 = 通行
  isWallTile(tx, ty) {
    if (tx < 0 || ty < 0 || tx >= this.w || ty >= this.h) return true;
    const door = this.doors.get(`${tx},${ty}`);
    if (door) return !door.open;
    return this.grid[this.idx(tx, ty)] === WALL;
  }

  isWallAt(px, py) {
    return this.isWallTile(Math.floor(px / this.tile), Math.floor(py / this.tile));
  }

  circleHitsWall(px, py, r) {
    const t = this.tile;
    const minX = Math.floor((px - r) / t);
    const maxX = Math.floor((px + r) / t);
    const minY = Math.floor((py - r) / t);
    const maxY = Math.floor((py + r) / t);
    for (let ty = minY; ty <= maxY; ty++) {
      for (let tx = minX; tx <= maxX; tx++) {
        if (!this.isWallTile(tx, ty)) continue;
        const cx = Math.max(tx * t, Math.min(px, (tx + 1) * t));
        const cy = Math.max(ty * t, Math.min(py, (ty + 1) * t));
        const dx = px - cx;
        const dy = py - cy;
        if (dx * dx + dy * dy < r * r) return true;
      }
    }
    return false;
  }

  moveCircle(px, py, r, dx, dy) {
    let x = px;
    let y = py;
    // 分步推进，避免高速度/大位移直接穿过墙体
    const steps = Math.max(1, Math.ceil((Math.abs(dx) + Math.abs(dy)) / 6));
    const sx = dx / steps;
    const sy = dy / steps;
    for (let i = 0; i < steps; i++) {
      if (sx !== 0) {
        const nx = x + sx;
        if (!this.circleHitsWall(nx, y, r)) x = nx;
      }
      if (sy !== 0) {
        const ny = y + sy;
        if (!this.circleHitsWall(x, ny, r)) y = ny;
      }
    }
    return { x, y };
  }

  lineBlocked(x1, y1, x2, y2) {
    const dist = Math.hypot(x2 - x1, y2 - y1);
    const steps = Math.max(2, Math.ceil(dist / 14));
    for (let i = 1; i < steps; i++) {
      const t = i / steps;
      if (this.isWallAt(x1 + (x2 - x1) * t, y1 + (y2 - y1) * t)) return true;
    }
    return false;
  }

  emitNoise(x, y, amount, kind, now) {
    if (amount <= 0) return;
    this.noises.push({ x, y, amount, kind, t: now, ttl: 1.6 });
    if (this.noises.length > 60) this.noises.shift();
  }

  pruneNoises(now) {
    if (!this.noises.length) return;
    this.noises = this.noises.filter((n) => now - n.t < n.ttl);
  }

  nearestDoor(px, py, maxDist) {
    let best = null;
    let bestD = maxDist;
    for (const door of this.doors.values()) {
      const cx = (door.tx + 0.5) * this.tile;
      const cy = (door.ty + 0.5) * this.tile;
      const d = Math.hypot(cx - px, cy - py);
      if (d < bestD) {
        bestD = d;
        best = { ...door, px: cx, py: cy, dist: d };
      }
    }
    return best;
  }

  toggleDoor(door) {
    const d = this.doors.get(`${door.tx},${door.ty}`);
    if (!d) return false;
    d.open = !d.open;
    return d.open;
  }

  nearestContainer(px, py, maxDist) {
    let best = null;
    let bestD = maxDist;
    for (const c of this.containers) {
      if (c.searched) continue;
      const d = Math.hypot(c.px - px, c.py - py);
      if (d < bestD) {
        bestD = d;
        best = { container: c, dist: d };
      }
    }
    return best;
  }

  inBase(px, py) {
    if (!this.baseRect) return false;
    const tx = px / this.tile;
    const ty = py / this.tile;
    const b = this.baseRect;
    return tx >= b.x && tx <= b.x + b.w && ty >= b.y && ty <= b.y + b.h;
  }

  searchContainer(container, ctx) {
    if (container.searched) return { items: [], alreadySearched: true };
    // 一次性：搜过即永久为空，不随读档/过天刷新
    container.searched = true;
    const rolled = rollContainer(container, ctx);
    return { items: rolled.items, rarity: rolled.rarity, alreadySearched: false };
  }

  addDecal(x, y, r, kind) {
    this.decals.push({ x, y, r, kind });
    if (this.decals.length > 80) this.decals.shift();
  }
}
