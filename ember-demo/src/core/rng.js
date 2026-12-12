// 确定性随机：同一 seed 可复现，便于掉落审计与回归测试
export function mulberry32(seed) {
  let a = seed >>> 0;
  return function () {
    a = (a + 0x6d2b79f5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

export function hashString(str) {
  let h = 2166136261 >>> 0;
  for (let i = 0; i < str.length; i++) {
    h ^= str.charCodeAt(i);
    h = Math.imul(h, 16777619);
  }
  return h >>> 0;
}

export function weightedPick(rng, pairs) {
  let total = 0;
  for (const [, w] of pairs) total += Math.max(0, w);
  if (total <= 0) return pairs.length ? pairs[0][0] : null;
  let r = rng.next() * total;
  for (const [value, w] of pairs) {
    r -= Math.max(0, w);
    if (r <= 0) return value;
  }
  return pairs[pairs.length - 1][0];
}

export class Rng {
  constructor(seed) {
    this.seed = seed >>> 0;
    this.next = mulberry32(this.seed);
  }
  int(n) {
    return Math.floor(this.next() * n);
  }
  range(a, b) {
    return a + this.next() * (b - a);
  }
  pick(arr) {
    return arr[this.int(arr.length)];
  }
  weighted(pairs) {
    return weightedPick(this, pairs);
  }
  chance(p) {
    return this.next() < p;
  }
}
