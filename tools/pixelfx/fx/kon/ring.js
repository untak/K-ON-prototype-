import { Particles, Lights, P, Rng, fit, TAU, ease, clamp, WHITE } from "../../core/index.js";
import { hoop, brush } from "./_lib.js";

export const meta = {
  name: "울림", desc: "A blessing rings out over the eight neighbouring cells: an uneven brush ring and a thin hoop, with a few motes riding the edge.",
  tags: ["buff", "kon", "one-shot"], size: [168, 168], origin: [84, 84], duration: 0.7, loop: false, fps: 30, bg: "ground",
  options: { palette: ["#0c2a18", "#1c6a3a", "#3aa85a", "#7ade7a", "#ccffb8", "#ffffff"], radius: 68, seed: 3 },
};

export function create(o) {
  const C = fit(o.palette, 6), R = new Rng(o.seed), ps = new Particles({ rng: R, sparks: [C[5], C[4], C[3], C[2]] }), lights = new Lights();
  for (let i = 0; i < 15; i++) { const a = R.range(0, TAU), v = R.range(70, 165); ps.spawn(P.EMBER, Math.cos(a) * 10, Math.sin(a) * 10, Math.cos(a) * v, Math.sin(a) * v, R.range(0.25, 0.55), 0, 1, R.range(0, 0.08)); }
  lights.add(0, 0, 46, C[3], 0.4, 0.4);
  const a0 = R.range(0, TAU); let t = 0;
  return {
    update(dt) { t += dt; ps.update(dt); lights.update(dt); },
    draw(p) {
      const u = clamp(t / 0.55), r = o.radius * ease.outQuart(u);
      if (u < 1) brush(p, 0, 0, r * 0.93 + 3, a0, a0 + TAU * 0.86, 2.6 * (1 - u), clamp(u * 3), ease.inQuad(u), (v) => (v > 0.9 ? WHITE : v > 0.45 ? C[4] : C[3]));
      hoop(p, 0, 0, r + 3, u, C);
      ps.draw(p); lights.draw(p);
    },
  };
}
