import { Particles, Lights, P, Rng, fit, TAU, ease, clamp, WHITE } from "../../core/index.js";
import { hoop } from "./_lib.js";

export const meta = {
  name: "지진", desc: "The ground splits under the enemy: jagged gold-lit cracks of uneven length race out, dust puffs, grit jumps.",
  tags: ["earth", "impact", "kon", "one-shot"], size: [96, 96], origin: [48, 48], duration: 0.9, loop: false, fps: 30, bg: "ground",
  options: { palette: ["#2a1a10", "#5a3a20", "#a8742c", "#e6bc3c", "#ffe890", "#ffffff"], radius: 34, seed: 8 },
};

export function create(o) {
  const C = fit(o.palette, 6), R = new Rng(o.seed), ps = new Particles({ rng: R, sparks: [C[5], C[4], C[3], C[2]] }), lights = new Lights();
  const cracks = Array.from({ length: 7 }, (_, i) => {
    let a = (i / 7) * TAU + R.range(-0.3, 0.3), x = 0, y = 0; const pts = [[0, 0]], n = R.range(4, 8) | 0;
    for (let k = 0; k < n; k++) { a += R.range(-0.65, 0.65); const s = R.range(4, 7.5); x += Math.cos(a) * s; y += Math.sin(a) * s; if (Math.hypot(x, y) > o.radius) break; pts.push([x, y]); }
    return pts;
  });
  for (let i = 0; i < 11; i++) { const a = R.range(0, TAU), r = R.range(4, 22); ps.spawn(P.VAPOUR, Math.cos(a) * r, Math.sin(a) * r, Math.cos(a) * 26, Math.sin(a) * 20 - 10, R.range(0.35, 0.65), C[1], R.range(4, 8), R.range(0.02, 0.14)); }
  for (let i = 0; i < 16; i++) { const a = R.range(0, TAU), v = R.range(35, 125); ps.spawn(P.EMBER, Math.cos(a) * 7, Math.sin(a) * 7, Math.cos(a) * v, Math.sin(a) * v - 12, R.range(0.2, 0.5), 0, 1, R.range(0, 0.06)); }
  lights.add(0, 0, 40, C[3], 0.55, 0.45);
  let t = 0;
  return {
    update(dt) { t += dt; ps.update(dt); lights.update(dt); },
    draw(p) {
      const h = ease.outQuart(clamp(t / 0.16)), out = clamp((t - 0.3) / 0.42);
      for (const c of cracks) for (let i = 1; i < c.length; i++) {
        const u = i / c.length; if (u > h || u < out) continue;
        const [a, b] = [c[i - 1], c[i]], w = 1.7 * (1 - u) + 0.3;
        for (let d = 0; d <= 1; d += 0.08) { const x = a[0] + (b[0] - a[0]) * d, y = a[1] + (b[1] - a[1]) * d; for (let e = -w; e <= w; e += 0.5) { p.px(x + e, y + 1, C[0]); p.px(x, y + e, t < 0.12 ? WHITE : u < 0.5 ? C[4] : C[3]); } }
      }
      hoop(p, 0, 0, 5 + 34 * ease.outQuart(clamp(t / 0.4)), clamp(t / 0.4), C);
      if (t < 0.07) p.circle(0, 0, 8 * (1 - t / 0.07) + 2, WHITE);
      ps.draw(p); lights.draw(p);
    },
  };
}
