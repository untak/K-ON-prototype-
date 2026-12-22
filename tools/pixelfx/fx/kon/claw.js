import { Particles, Lights, P, Rng, fit, WHITE, ease, clamp } from "../../core/index.js";
import { brush } from "./_lib.js";

export const meta = {
  name: "백호 발톱", desc: "The white tiger rakes: three staggered crescent cuts flash white with a cold steel edge and spit motes along the stroke.",
  tags: ["melee", "kon", "one-shot"], size: [96, 104], origin: [48, 52], duration: 0.33, loop: false, fps: 30, bg: "ground",
  options: { palette: ["#1a2238", "#44587c", "#7ea0c8", "#b8d4ee", "#eaf6ff", "#ffffff"], seed: 21 },
};

export function create(o) {
  const C = fit(o.palette, 6), R = new Rng(o.seed), ps = new Particles({ rng: R }), lights = new Lights();
  for (let i = 0; i < 12; i++) { const v = R.range(70, 180), a = 0.75 + R.range(-0.45, 0.45); ps.spawn(P.MOTE, R.range(-12, 12), R.range(-12, 12), Math.cos(a) * v, Math.sin(a) * v, R.range(0.12, 0.26), R.pick([C[4], C[3]]), 0.7, R.range(0.02, 0.08)); }
  lights.add(0, 0, 32, C[3], 0.45, 0.2);
  let t = 0;
  return {
    update(dt) { t += dt; ps.update(dt); lights.update(dt); },
    draw(p) {
      for (let i = 0; i < 3; i++) {
        const u = t - i * 0.018, h = ease.outCubic(clamp(u / 0.09)), tl = ease.inOutQuad(clamp((u - 0.05) / 0.18));
        if (u <= 0 || tl >= 1) continue;
        // 중심이 왼쪽 아래에 있는 큰 원의 호 -> 오른쪽 위에서 아래로 할퀸다
        const off = (i - 1) * 12;
        brush(p, -38 + off * 0.75, 17 - off * 0.75, 45, -1.22, 0.22, i === 1 ? 3.4 : 2.5, h, tl, (v, e) => (e > 0.45 ? C[2] : e < -0.65 ? C[3] : v > 0.35 ? WHITE : C[4]));
      }
      ps.draw(p); lights.draw(p);
    },
  };
}
