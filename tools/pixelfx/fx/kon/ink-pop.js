import { Particles, Rng, P, fit, TAU, ease, clamp } from "../../core/index.js";
import { hoop } from "./_lib.js";

export const meta = {
  name: "잡귀 소멸", desc: "A small ghost bursts back into ink: a pale ring, a few blots flying apart, a curl of smoke.",
  tags: ["death", "ink", "kon", "one-shot"], size: [56, 56], origin: [28, 30], duration: 0.42, loop: false, fps: 30, bg: "ground",
  options: { palette: ["#14101e", "#342a4c", "#6e6090", "#b8accc", "#f0eaff"], seed: 35 },
};

export function create(o) {
  const C = fit(o.palette, 5), R = new Rng(o.seed), ps = new Particles({ rng: R });
  const blots = Array.from({ length: 8 }, (_, i) => ({ a: (i / 8) * TAU + R.range(-0.3, 0.3), d: R.range(10, 19), r: R.range(2.2, 4) }));
  for (let i = 0; i < 4; i++) ps.spawn(P.VAPOUR, R.range(-4, 4), R.range(-4, 4), R.range(-14, 14), R.range(-40, -14), R.range(0.25, 0.38), C[2], R.range(3, 4.5), 0.03);
  let t = 0;
  return {
    update(dt) { t += dt; ps.update(dt); },
    draw(p) {
      ps.draw(p);
      const u = clamp(t / 0.3), q = ease.outCubic(u);
      if (u >= 1) return;
      for (const [g, c] of [[0.9, C[3]], [0, C[1]]]) for (const b of blots) { const r = b.r * (1 - u); if (r > 0.4) p.circle(Math.cos(b.a) * b.d * q, Math.sin(b.a) * b.d * q, r + g * (1 - u), c); }
      hoop(p, 0, 0, 5 + 13 * q, u, C);
      if (t < 0.05) p.circle(0, 0, 6, C[4]);
    },
  };
}
