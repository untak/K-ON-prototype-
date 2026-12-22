import { Particles, Lights, P, Rng, fit, WHITE, TAU, ease, clamp } from "../../core/index.js";
import { ray, hoop } from "./_lib.js";

export const meta = {
  name: "도깨비 방망이 적중", desc: "A blunt club blow: a lopsided eight-ray pop, a snapped ring and gold chips thrown out.",
  tags: ["impact", "kon", "one-shot"], size: [88, 88], origin: [44, 44], duration: 0.4, loop: false, fps: 30, bg: "ground",
  options: { palette: ["#3a1608", "#8c3a10", "#e07018", "#ffb52e", "#ffe27a", "#ffffff"], power: 1, seed: 3 },
};

export function create(o) {
  const C = fit(o.palette, 6), R = new Rng(o.seed), ps = new Particles({ rng: R, sparks: [WHITE, C[4], C[3], C[2]] }), lights = new Lights(), S = o.power;
  const rays = Array.from({ length: 8 }, (_, i) => ({ a: (i / 8) * TAU + R.range(-0.15, 0.15) + 0.2, L: i % 2 ? R.range(10, 14) : R.range(19, 25), w: i % 2 ? 1.2 : 2.2 }));
  for (let i = 0; i < 11; i++) {
    const a = R.range(0, TAU), v = R.range(90, 190);
    ps.spawn(P.MOTE, Math.cos(a) * 4, Math.sin(a) * 4, Math.cos(a) * v, Math.sin(a) * v * S, R.range(0.12, 0.28), R.pick([C[4], C[3], C[2]]), 0.8);
  }
  for (let i = 0; i < 4; i++) { const a = R.range(0, TAU); ps.spawn(P.STAR, Math.cos(a) * 9, Math.sin(a) * 9, Math.cos(a) * 45, Math.sin(a) * 45, R.range(0.22, 0.38), C[4], 1.5, 0.03); }
  lights.add(0, 0, 32, C[3], 0.55, 0.22);
  let t = 0;
  return {
    update(dt) { t += dt; ps.update(dt); lights.update(dt); },
    draw(p) {
      const u = t / 0.2;
      hoop(p, 0, 0, 6 + 17 * S * ease.outCubic(clamp(u)), u, C);
      if (t < 0.13) for (const r of rays) ray(p, 0, 0, r.a, S * r.L * (0.8 + 0.4 * ease.outCubic(t / 0.13)), r.w * (1 - t / 0.16), C, (t / 0.13) * 0.75);
      if (t < 0.07) { p.circle(0, 0, 7 * S - t * 40, C[4]); p.circle(0, 0, 5.4 * S - t * 40, WHITE); }
      ps.draw(p); lights.draw(p);
    },
  };
}
