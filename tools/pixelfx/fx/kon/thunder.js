import { Particles, Lights, P, Rng, fit, WHITE, TAU, ease, clamp } from "../../core/index.js";
import { hoop } from "./_lib.js";

export const meta = {
  name: "청룡 낙뢰", desc: "The azure dragon's bolt: a thick jagged stroke snaps down from above, re-strikes on a new path, and rings the floor with crawling arcs.",
  tags: ["lightning", "kon", "one-shot"], size: [88, 168], origin: [44, 144], duration: 0.5, loop: false, fps: 30, bg: "ground",
  options: { palette: ["#0a1440", "#1b3fa0", "#2f86ff", "#5fd0ff", "#c4f6ff", "#ffffff"], height: 140, seed: 11 },
};

const path = (R, h, sway) => {
  const pts = [[R.range(-10, 10), -h]]; let x = pts[0][0];
  for (let y = -h + R.range(12, 18); y < -9; y += R.range(11, 19)) { x = x * 0.75 + R.range(-sway, sway); pts.push([x, y]); }
  pts.push([0, 0]); return pts;
};
const stroke = (p, pts, w, c) => { for (let i = 1; i < pts.length; i++) p.beam(pts[i - 1][0], pts[i - 1][1], pts[i][0], pts[i][1], w, c); };

export function create(o) {
  const C = fit(o.palette, 6), R = new Rng(o.seed), ps = new Particles({ rng: R, sparks: [WHITE, C[4], C[3], C[2]] }), lights = new Lights();
  const bolts = [path(R, o.height, 13), path(R, o.height, 9)];
  const twigs = bolts.map((b) => b.slice(2, -2).filter((_, i) => i % 2 === 0).map(([x, y]) => { const s = R.sign(); return [[x, y], [x + s * R.range(6, 10), y + R.range(5, 9)], [x + s * R.range(12, 21), y + R.range(12, 22)]]; }));
  const arcs = Array.from({ length: 7 }, (_, i) => ({ a: (i / 7) * TAU + R.range(-0.2, 0.2), L: R.range(17, 30), k: R.range(-3.5, 3.5), d: R.range(0, 0.1) }));
  for (let i = 0; i < 12; i++) { const a = R.range(0, TAU), v = R.range(60, 170); ps.spawn(P.MOTE, 0, 0, Math.cos(a) * v, Math.sin(a) * v * 0.6, R.range(0.15, 0.35), R.pick([C[4], C[3]]), 0.8, R.range(0, 0.1)); }
  for (let i = 0; i < 5; i++) { const a = R.range(0, TAU); ps.spawn(P.STAR, Math.cos(a) * 10, Math.sin(a) * 7, 0, -14, R.range(0.25, 0.42), C[4], 1.4, R.range(0.06, 0.12)); }
  lights.add(0, 0, 42, C[3], 0.65, 0.4); lights.add(0, -60, 34, C[2], 0.35, 0.15);
  let t = 0;
  return {
    update(dt) { t += dt; ps.update(dt); lights.update(dt); },
    draw(p) {
      const u = clamp(t / 0.3);
      hoop(p, 0, 0, 9 + 21 * ease.outCubic(u), u, C, 0.45);
      for (const a of arcs) {
        const v = (t - a.d) / 0.2; if (v <= 0 || v >= 1) continue;
        const c = Math.cos(a.a), s = Math.sin(a.a) * 0.5, L = a.L * ease.outCubic(v), m = L * (0.4 + 0.3 * v), f = L * v * 0.8;
        p.line(c * f, s * f, c * m - s * a.k * 2, s * m + a.k, C[4]); p.line(c * m - s * a.k * 2, s * m + a.k, c * L, s * L, C[3]);
      }
      const i = t < 0.075 ? 0 : t > 0.1 && t < 0.18 ? 1 : -1;
      if (i >= 0) {
        const w = i ? 1.6 : 3;
        for (const tw of twigs[i]) { stroke(p, tw, 1.5, C[2]); stroke(p, tw, 0.5, C[4]); }
        stroke(p, bolts[i], w + 2.2, C[2]); stroke(p, bolts[i], w + 0.8, C[3]); stroke(p, bolts[i], w - 0.6, WHITE);
        for (const b of bolts[i]) p.glow(b[0], b[1], 13, C[3], 0.28);
        p.circle(0, 0, 7 - i * 2, C[4]); p.circle(0, 0, 5 - i * 2, WHITE);
      } else if (t > 0.18 && t < 0.29) for (const [x, y] of bolts[1]) { const k = 1 - (t - 0.18) / 0.11; p.line(x, y, x + 2, y + 7 * k, C[3], k); }
      ps.draw(p); lights.draw(p);
    },
  };
}
