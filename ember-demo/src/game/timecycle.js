// 昼夜：四时段，只改写参数，不新增“生存数值”
export function phaseAt(t01, cfg) {
  const phases = cfg.phases;
  const t = Math.max(0, Math.min(1, t01));
  for (let i = 0; i < phases.length; i++) {
    if (t <= phases[i].to) {
      const from = i === 0 ? 0 : phases[i - 1].to;
      const span = Math.max(1e-6, phases[i].to - from);
      return {
        index: i,
        id: phases[i].id,
        name: phases[i].name,
        light: phases[i].light,
        threat: phases[i].threat,
        progress: (t - from) / span,
        t
      };
    }
  }
  const last = phases[phases.length - 1];
  return { index: phases.length - 1, id: last.id, name: last.name, light: last.light, threat: last.threat, progress: 1, t };
}

export function isNight(phase) {
  return phase.id === 'night';
}

export function isDusk(phase) {
  return phase.id === 'dusk';
}

export function formatClock(t01) {
  const totalMin = Math.floor(((t01 % 1) + 1) % 1 * 24 * 60);
  const hh = String(Math.floor(totalMin / 60)).padStart(2, '0');
  const mm = String(totalMin % 60).padStart(2, '0');
  return `${hh}:${mm}`;
}
