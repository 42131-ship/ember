// 程序化音频：不依赖任何音频素材，靠节奏区分“人 / 尸”
// 人类脚步 = 稳定节拍；丧尸脚步 = 破碎、拖曳、无拍子
export class AudioEngine {
  constructor() {
    this.ctx = null;
    this.master = null;
    this.noiseBuffer = null;
    this.enabled = true;
    this.ambienceNodes = null;
    this.visualEvents = [];
    this.visualEnabled = true;
    this.lastPulseAt = 0;
  }

  init() {
    if (this.ctx) return;
    const AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) return;
    this.ctx = new AC();
    this.master = this.ctx.createGain();
    this.master.gain.value = 0.65;
    this.master.connect(this.ctx.destination);

    const len = Math.floor(this.ctx.sampleRate * 0.6);
    const buf = this.ctx.createBuffer(1, len, this.ctx.sampleRate);
    const data = buf.getChannelData(0);
    for (let i = 0; i < len; i++) data[i] = Math.random() * 2 - 1;
    this.noiseBuffer = buf;
  }

  resume() {
    if (this.ctx && this.ctx.state === 'suspended') this.ctx.resume();
  }

  setEnabled(on) {
    this.enabled = on;
    if (this.master) this.master.gain.value = on ? 0.65 : 0;
  }

  now() {
    return this.ctx ? this.ctx.currentTime : 0;
  }

  noiseBurst({ dur = 0.12, freq = 900, q = 1.2, gain = 0.25, type = 'lowpass', pan = 0, delay = 0 }) {
    if (!this.ctx || !this.enabled) return;
    const t0 = this.ctx.currentTime + delay;
    const src = this.ctx.createBufferSource();
    src.buffer = this.noiseBuffer;
    const filter = this.ctx.createBiquadFilter();
    filter.type = type;
    filter.frequency.value = freq;
    filter.Q.value = q;
    const g = this.ctx.createGain();
    g.gain.setValueAtTime(0.0001, t0);
    g.gain.exponentialRampToValueAtTime(Math.max(0.0002, gain), t0 + 0.01);
    g.gain.exponentialRampToValueAtTime(0.0001, t0 + dur);
    const panner = this.ctx.createStereoPanner();
    panner.pan.value = Math.max(-1, Math.min(1, pan));
    src.connect(filter);
    filter.connect(g);
    g.connect(panner);
    panner.connect(this.master);
    src.start(t0);
    src.stop(t0 + dur + 0.02);
  }

  tone({ freq = 220, dur = 0.2, gain = 0.12, type = 'sine', pan = 0, delay = 0, slide = 0 }) {
    if (!this.ctx || !this.enabled) return;
    const t0 = this.ctx.currentTime + delay;
    const osc = this.ctx.createOscillator();
    osc.type = type;
    osc.frequency.setValueAtTime(freq, t0);
    if (slide) osc.frequency.exponentialRampToValueAtTime(Math.max(30, freq + slide), t0 + dur);
    const g = this.ctx.createGain();
    g.gain.setValueAtTime(0.0001, t0);
    g.gain.exponentialRampToValueAtTime(Math.max(0.0002, gain), t0 + 0.015);
    g.gain.exponentialRampToValueAtTime(0.0001, t0 + dur);
    const panner = this.ctx.createStereoPanner();
    panner.pan.value = Math.max(-1, Math.min(1, pan));
    osc.connect(g);
    g.connect(panner);
    panner.connect(this.master);
    osc.start(t0);
    osc.stop(t0 + dur + 0.03);
  }

  distParams(dist) {
    const d = Math.max(0, Math.min(1200, dist || 0));
    const falloff = Math.pow(Math.max(0, 1 - d / 900), 1.6);
    return { gain: falloff, freq: 380 + 2400 * (1 - d / 900) };
  }

  humanStep({ pan = 0, dist = 0, sprint = false }) {
    const { gain, freq } = this.distParams(dist);
    if (gain <= 0.02) return;
    const stepGain = (sprint ? 0.22 : 0.14) * gain;
    this.noiseBurst({ dur: 0.09, freq: Math.max(600, freq * 1.4), gain: stepGain, pan });
    this.tone({ freq: 96, dur: 0.07, gain: 0.07 * gain, type: 'sine', pan, delay: 0.005 });
    this.pulse('human', pan, gain);
  }

  zombieStep({ pan = 0, dist = 0, drag = false }) {
    const { gain, freq } = this.distParams(dist);
    if (gain <= 0.02) return;
    this.noiseBurst({ dur: drag ? 0.26 : 0.15, freq: Math.max(240, freq * 0.35), q: 0.7, gain: 0.16 * gain, pan, type: 'bandpass' });
    this.tone({ freq: 62, dur: drag ? 0.22 : 0.13, gain: 0.09 * gain, type: 'triangle', pan, slide: -18 });
    this.pulse('zombie', pan, gain);
  }

  swing() {
    this.noiseBurst({ dur: 0.16, freq: 1600, q: 0.9, gain: 0.1, type: 'highpass' });
  }

  hit() {
    this.noiseBurst({ dur: 0.1, freq: 420, q: 2.2, gain: 0.3, type: 'lowpass' });
    this.tone({ freq: 70, dur: 0.14, gain: 0.16, type: 'square', slide: -30 });
  }

  groan() {
    this.tone({ freq: 130, dur: 0.7, gain: 0.05, type: 'sawtooth', slide: -45 });
  }

  hurt() {
    this.noiseBurst({ dur: 0.2, freq: 700, gain: 0.18 });
    this.tone({ freq: 180, dur: 0.25, gain: 0.12, type: 'triangle', slide: -60 });
  }

  search() {
    this.noiseBurst({ dur: 0.28, freq: 2400, q: 0.8, gain: 0.12, type: 'bandpass' });
    this.noiseBurst({ dur: 0.18, freq: 1500, gain: 0.08, delay: 0.12 });
  }

  door() {
    this.tone({ freq: 240, dur: 0.5, gain: 0.08, type: 'sawtooth', slide: 120 });
    this.noiseBurst({ dur: 0.3, freq: 900, gain: 0.1, delay: 0.05 });
  }

  pickup() {
    this.tone({ freq: 620, dur: 0.1, gain: 0.07, type: 'sine', slide: 120 });
  }

  screamer() {
    this.tone({ freq: 900, dur: 0.9, gain: 0.1, type: 'sawtooth', slide: -500 });
  }

  heartbeat(strength) {
    if (!this.ctx || !this.enabled) return;
    const g = 0.05 + 0.14 * strength;
    this.tone({ freq: 58, dur: 0.12, gain: g, type: 'sine' });
    this.tone({ freq: 48, dur: 0.16, gain: g * 0.8, type: 'sine', delay: 0.17 });
  }

  startAmbience() {
    if (!this.ctx || this.ambienceNodes) return;
    const noise = this.ctx.createBufferSource();
    noise.buffer = this.noiseBuffer;
    noise.loop = true;
    const filter = this.ctx.createBiquadFilter();
    filter.type = 'lowpass';
    filter.frequency.value = 320;
    const g = this.ctx.createGain();
    g.gain.value = 0.035;
    noise.connect(filter);
    filter.connect(g);
    g.connect(this.master);
    noise.start();

    const drone = this.ctx.createOscillator();
    drone.type = 'sine';
    drone.frequency.value = 55;
    const dg = this.ctx.createGain();
    dg.gain.value = 0.02;
    drone.connect(dg);
    dg.connect(this.master);
    drone.start();

    this.ambienceNodes = { noise, g, drone, dg, filter };
  }

  setAmbienceNight(night) {
    if (!this.ambienceNodes || !this.ctx) return;
    const t = this.ctx.currentTime;
    this.ambienceNodes.g.gain.linearRampToValueAtTime(night ? 0.02 : 0.045, t + 1.5);
    this.ambienceNodes.filter.frequency.linearRampToValueAtTime(night ? 240 : 420, t + 1.5);
    this.ambienceNodes.dg.gain.linearRampToValueAtTime(night ? 0.03 : 0.015, t + 1.5);
  }

  // 可访问性：声音可视化事件（屏幕边缘方向脉冲）
  pulse(kind, pan, strength) {
    if (!this.visualEnabled) return;
    this.visualEvents.push({ kind, pan, strength, t: performance.now() });
    if (this.visualEvents.length > 40) this.visualEvents.shift();
  }

  pruneVisual(nowMs) {
    this.visualEvents = this.visualEvents.filter((e) => nowMs - e.t < 900);
  }
}
