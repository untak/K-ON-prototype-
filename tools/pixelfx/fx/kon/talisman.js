import { Particles, Lights, P, Rng, fit, hex, WHITE, TAU, ease, clamp } from "../../core/index.js";

export const meta = {
  name: "부적 봉인", desc: "A yellow paper charm slaps on, its red seal strokes light up, a square ward ring snaps out, and the paper burns away from the bottom.",
  tags: ["holy", "debuff", "kon", "one-shot"], size: [72, 80], origin: [36, 40], duration: 0.8, loop: false, fps: 30, bg: "ground",
  options: { palette: ["#4a2408", "#a8620e", "#e8b43a", "#ffe08a", "#fff6cc"], seal: "#d42a1c", seed: 23 },
};

// 특정 글자가 아니라 부적처럼 보이는 추상 획
const GLYPH = ["..#..", "#####", "..#..", ".###.", "#.#.#", "..#..", ".#.#.", "#...#", "..#..", "..#.."];

export function create(o) {
  const C = fit(o.palette, 5), R = new Rng(o.seed), ps = new Particles({ rng: R, sparks: [C[4], C[3], C[2], C[1]] }), lights = new Lights(), W = 5, H = 10, SEAL = hex(o.seal), HOT = hex("#ff7a4a");
  for (let i = 0; i < 16; i++) ps.spawn(P.EMBER, R.range(-W, W), H - i * 1.3, R.range(-16, 16), R.range(-45, -15), R.range(0.18, 0.32), 0, i % 3 ? 1 : 2, 0.34 + i * 0.013);
  for (let i = 0; i < 8; i++) { const a = (i / 8) * TAU + 0.2; ps.spawn(P.MOTE, Math.cos(a) * 9, Math.sin(a) * 12, Math.cos(a) * 95, Math.sin(a) * 95, 0.18, C[3], 0.7, 0.05); }
  lights.add(0, 0, 32, C[2], 0.5, 0.5);
  let t = 0;
  return {
    update(dt) { t += dt; ps.update(dt); lights.update(dt); },
    draw(p) {
      const s = 1 + 0.9 * (1 - ease.outCubic(clamp(t / 0.08))), burn = clamp((t - 0.32) / 0.24), edge = H - burn * (2 * H + 3);
      const u = clamp((t - 0.06) / 0.24);
      if (u > 0 && u < 1) { // 네모 결계가 45도 돌아가며 퍼진다
        const r = 12 + 17 * ease.outCubic(u), a0 = 0.785 * ease.outCubic(u), pts = Array.from({ length: 5 }, (_, i) => [Math.cos(a0 + (i / 4) * TAU) * r, Math.sin(a0 + (i / 4) * TAU) * r]);
        p.polyline(pts, u < 0.4 ? C[4] : C[2], 1.1 - u);
      }
      if (burn < 1) for (let y = -H * s; y <= H * s; y++) for (let x = -W * s; x <= W * s; x++) {
        const v = y / s, jag = edge + Math.sin(x * 1.7) * 1.4; if (v > jag) continue;
        const rim = Math.abs(x) > W * s - 1 || Math.abs(y) > H * s - 1;
        const g = GLYPH[Math.floor(v / 1.7 + 5)]?.[Math.floor(x / s / 1.7 + 2.5)] === "#";
        p.px(x, y, t < 0.06 ? WHITE : burn > 0 && v > jag - 1.5 ? C[4] : burn > 0 && v > jag - 3 ? C[1] : rim ? C[1] : g ? (t < 0.2 ? HOT : SEAL) : x < -1 ? C[3] : C[2]);
      }
      ps.draw(p); lights.draw(p);
    },
  };
}
