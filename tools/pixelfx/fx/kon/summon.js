import { Particles, Lights, P, Rng, fit, TAU, ease, clamp } from "../../core/index.js";
import { brush } from "./_lib.js";

export const meta = {
  name: "먹 소환진", desc: "One breath of the brush: an ink circle is swept on the floor in a single stroke, drips, glints jade and dries away.",
  tags: ["spawn", "ink", "kon", "one-shot"], size: [80, 56], origin: [40, 32], duration: 0.65, loop: false, fps: 30, bg: "ground",
  options: { palette: ["#0c1418", "#1c3a3c", "#2f8076", "#6ad8b8", "#d8fff0"], seed: 31 },
};

export function create(o) {
  const C = fit(o.palette, 5), R = new Rng(o.seed), ps = new Particles({ rng: R }), lights = new Lights();
  for (let i = 0; i < 12; i++) { const a = R.range(0, TAU); ps.spawn(P.STAR, Math.cos(a) * 21, Math.sin(a) * 10, Math.cos(a) * 9, R.range(-55, -18), R.range(0.2, 0.36), R.pick([C[3], C[4]]), R.range(0.7, 1.7), R.range(0.08, 0.24)); }
  for (let i = 0; i < 8; i++) { const a = (i / 8) * TAU; ps.spawn(P.DUST, Math.cos(a) * 15, Math.sin(a) * 7, Math.cos(a) * 60, Math.sin(a) * 26, R.range(0.25, 0.4), C[1], R.range(2.5, 4), 0.06); }
  lights.add(0, 0, 32, C[2], 0.5, 0.45);
  let t = 0;
  return {
    update(dt) { t += dt; ps.update(dt); lights.update(dt); },
    draw(p) {
      ps.draw(p, "back");
      const h = ease.outCubic(clamp(t / 0.2)), tl = ease.inQuad(clamp((t - 0.22) / 0.34));
      if (tl < 1) { brush(p, 0, 0, 23, -2.4, 3.7, 4.4, h, tl, (v, e) => (v > 0.93 ? C[4] : e > 0.5 ? C[3] : e > 0.1 ? C[2] : C[0]), 0.46); }
      ps.draw(p, "front"); lights.draw(p);
    },
  };
}
