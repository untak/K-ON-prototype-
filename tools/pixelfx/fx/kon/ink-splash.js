import { Particles, Lights, P, Rng, fit, TAU, ease, clamp } from "../../core/index.js";
import { brush } from "./_lib.js";

export const meta = {
  name: "먹물 튐", desc: "A lash of cursed ink: two brush strokes whip round, a blot bursts with a cold violet rim and droplets run off.",
  tags: ["shadow", "ink", "kon", "one-shot"], size: [88, 80], origin: [44, 40], duration: 0.6, loop: false, fps: 30, bg: "ground",
  options: { palette: ["#0a0812", "#1d1630", "#3b2a66", "#6d4cc0", "#ae8cff", "#ece2ff"], radius: 16, seed: 8 },
};

export function create(o) {
  const C = fit(o.palette, 6), R = new Rng(o.seed), S = o.radius / 16, ps = new Particles({ rng: R }), lights = new Lights();
  const lobes = Array.from({ length: 9 }, (_, i) => ({ a: (i / 9) * TAU + R.range(-0.25, 0.25), d: R.range(6, 12) * S, r: R.range(3, 5.2) * S }));
  const drops = Array.from({ length: 11 }, () => ({ a: R.range(0, TAU), d: R.range(17, 30) * S, r: R.range(0.8, 2.3), e: R.range(0.3, 0.52) }));
  for (let i = 0; i < 7; i++) { const a = R.range(0, TAU); ps.spawn(P.VAPOUR, Math.cos(a) * 7, Math.sin(a) * 7, Math.cos(a) * 34, Math.sin(a) * 34 - 6, R.range(0.3, 0.5), C[2], R.range(3, 5) * S, 0.05); }
  lights.add(0, 0, 26 * S, C[3], 0.6, 0.3);
  let t = 0;
  return {
    update(dt) { t += dt; ps.update(dt); lights.update(dt); },
    draw(p) {
      ps.draw(p);
      const g = ease.outQuart(clamp(t / 0.13)), k = 1 - ease.inQuad(clamp((t - 0.13) / 0.33));
      if (k > 0.02) {
        // 밝은 테두리 -> 먹 순서로 칠해 어두운 바닥에서도 모양이 읽힌다
        for (const [grow, col] of [[1.2, C[3]], [0, C[0]]]) {
          p.circle(0, 0, 7 * S * g * k + grow, col);
          for (const l of lobes) p.circle(Math.cos(l.a) * l.d * g, Math.sin(l.a) * l.d * g, l.r * k + grow, col);
        }
        for (const l of lobes) if (l.a < 0.3 || l.a > 3.6) p.circle(Math.cos(l.a) * l.d * g - 1, Math.sin(l.a) * l.d * g - 1, l.r * k * 0.4, C[2]);
      }
      for (const d of drops) {
        const u = clamp(t / d.e); if (u >= 1) continue;
        const r = d.d * ease.outCubic(u), rr = d.r * (1 - u * 0.7), x = Math.cos(d.a) * r, y = Math.sin(d.a) * r;
        p.line(x * 0.82, y * 0.82, x, y, C[3], 1 - u); p.circle(x, y, rr + 0.6, C[3]); p.circle(x, y, rr, C[1]);
      }
      const h = ease.outCubic(clamp(t / 0.15)), tl = ease.inOutQuad(clamp((t - 0.07) / 0.22));
      if (tl < 1) for (const s of [0, Math.PI]) brush(p, 0, 0, 21 * S, s - 0.6, s + 2.1, 2.6 * S, h, tl, (v, e) => (v > 0.8 ? C[5] : Math.abs(e) > 0.6 ? C[3] : C[4]), 0.8);
      lights.draw(p);
    },
  };
}
