import { Particles, Lights, P, Rng, fit, WHITE, TAU, ease, clamp, flare } from "../../core/index.js";
import { hoop } from "./_lib.js";

export const meta = {
  name: "별 합성", desc: "Merge: motes rush in, a white star flares, a gold column lifts through two rising rings and glints rain off.",
  tags: ["holy", "level-up", "kon", "one-shot"], size: [96, 136], origin: [48, 100], duration: 1, loop: false, fps: 30, bg: "ground",
  options: { palette: ["#5a3404", "#b8740c", "#f0b424", "#ffe066", "#fff6c4", "#ffffff"], seed: 27 },
};

export function create(o) {
  const C = fit(o.palette, 6), R = new Rng(o.seed), ps = new Particles({ rng: R }), lights = new Lights(), Y = -20;
  for (let i = 0; i < 14; i++) { const a = (i / 14) * TAU + R.range(-0.1, 0.1), r = R.range(26, 36); ps.spawn(P.STREAK, Math.cos(a) * r, Y + Math.sin(a) * r, -Math.cos(a) * r * 4.5, -Math.sin(a) * r * 4.5, 0.15, C[3], 1, R.range(0, 0.03)); }
  for (let i = 0; i < 20; i++) ps.spawn(P.STAR, R.range(-19, 19), R.range(-26, 4), R.range(-7, 7), R.range(-80, -25), R.range(0.3, 0.62), R.pick([C[4], C[3], WHITE]), R.range(0.8, 2.4), R.range(0.18, 0.38));
  let t = 0, lit = false;
  return {
    update(dt) { t += dt; if (!lit && t > 0.16) { lit = true; lights.add(0, Y, 48, C[2], 0.65, 0.55); } ps.update(dt); lights.update(dt); },
    draw(p) {
      const u = clamp((t - 0.16) / 0.5);
      if (u > 0 && u < 1) {
        const w = 14 * (1 - ease.inQuad(u)), top = Y - 58 * ease.outCubic(u);
        // 빛기둥: 점 찍기 대신 진짜 반투명으로 (끝이 뾰족한 붓 모양)
        for (let x = -Math.floor(w); x <= w; x++) { const e = Math.abs(x) / w, y0 = top + e * e * 26; for (let y = Math.floor(y0); y <= 2; y++) p.blend(x, y, e < 0.25 ? C[4] : e < 0.6 ? C[3] : C[2], (1 - u) * (1 - e * 0.5) * (0.25 + 0.55 * ((y - y0) / (2 - y0 + 1)))); }
        for (const d of [0, 0.22]) { const v = clamp((u - d) / 0.75); if (v <= 0 || v >= 1) continue; const r = 12 + 14 * ease.outCubic(v), y = 2 - 48 * ease.outCubic(v); hoop(p, 0, y, r, v, C, 0.32); }
      }
      const f = (t - 0.14) / 0.2; if (f > 0 && f < 1) flare(p, 0, Y, 30 * (1 - f * 0.4), 1 - f, C);
      if (f > 0 && f < 0.5) { p.circle(0, Y, 9 * (1 - f), C[4]); p.circle(0, Y, 7 * (1 - f), WHITE); }
      ps.draw(p); lights.draw(p);
    },
  };
}
