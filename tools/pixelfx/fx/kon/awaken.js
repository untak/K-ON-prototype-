import { Particles, Lights, P, Rng, fit, WHITE, TAU, ease, clamp } from "../../core/index.js";
import { brush, hoop, ray } from "./_lib.js";

// 최고 단계가 켜지는 순간. 화면 전체에 2배로 깔리므로 180x320 안에 그린다. 엔진에서 태그 색으로 물들이는 무채색이다.
export const meta = {
  name: "각성", desc: "A build completes: motes rush in, a white flash, two uneven ink-brush rings sweep out past the screen, long rays of different lengths, sparks drift up.",
  tags: ["screen", "kon", "one-shot"], size: [180, 320], origin: [90, 131], duration: 1.6, loop: false, fps: 24, bg: "dark",
  options: { palette: ["#26242e", "#5c5a68", "#9c9aa8", "#d0ced8", "#f2f0f6", "#ffffff"], seed: 27 },
};

export function create(o) {
  const C = fit(o.palette, 6), R = new Rng(o.seed), ps = new Particles({ rng: R, sparks: [C[5], C[4], C[3], C[2]] }), lights = new Lights();
  const rays = Array.from({ length: 23 }, (_, i) => ({ a: (i / 23) * TAU + R.range(-0.17, 0.17), L: R.range(55, 175), w: R.range(0.6, 3.4), d: R.range(0.1, 0.24), k: R.range(0.4, 0.75) }));
  const rings = [{ r: 62, w: 6.5, a: 0.7, d: 0.1, s: 1.05 }, { r: 84, w: 3.2, a: 3.3, d: 0.16, s: 1.2 }, { r: 41, w: 2.4, a: 5.1, d: 0.2, s: 0.9 }];
  for (let i = 0; i < 46; i++) { const a = R.range(0, TAU), v = R.range(60, 330); ps.spawn(P.EMBER, Math.cos(a) * 9, Math.sin(a) * 9, Math.cos(a) * v, Math.sin(a) * v - 22, R.range(0.5, 1.25), 0, i % 4 ? 1 : 2, R.range(0.1, 0.2)); }
  for (let i = 0; i < 13; i++) { const a = R.range(0, TAU), r = R.range(25, 75); ps.spawn(P.VAPOUR, Math.cos(a) * r, Math.sin(a) * r, Math.cos(a) * 34, Math.sin(a) * 28 - 9, R.range(0.5, 0.95), C[1], R.range(9, 19), R.range(0.12, 0.3)); }
  let t = 0, lit = false;
  return {
    update(dt) { t += dt; ps.update(dt); lights.update(dt); if (!lit && t > 0.1) { lit = true; lights.add(0, 0, 118, C[4], 0.8, 0.8); lights.add(0, 0, 45, WHITE, 0.8, 0.3); } },
    draw(p) {
      ps.draw(p, "back");
      if (t < 0.12) for (const q of rays) { // 모여드는 빛
        const u = t / 0.12, r = q.L * 0.6 * (1 - u) + 5;
        for (let d = 0; d < 9; d += 0.5) p.px(Math.cos(q.a) * (r + d), Math.sin(q.a) * (r + d), d < 3 ? C[5] : C[3]);
      }
      for (const q of rays) {
        const v = clamp((t - q.d) / q.k); if (v <= 0 || v >= 1) continue;
        ray(p, Math.cos(q.a) * 14, Math.sin(q.a) * 14, q.a, q.L * ease.outQuart(clamp(v * 1.6)), q.w * (1 - v * 0.7), C, ease.inQuad(v));
      }
      for (const g of rings) {
        const u = clamp((t - g.d) / 0.85); if (u <= 0 || u >= 1) continue;
        const h = ease.outQuart(clamp(u * 1.9)), tl = ease.inQuad(clamp((u - 0.3) / 0.7)), r = g.r * (0.35 + 0.65 * ease.outExpo(u)) * g.s;
        brush(p, 0, 0, r, g.a, g.a + TAU * 0.93, g.w * (1 - u * 0.5), h, tl, (v, e) => (v > 0.93 ? WHITE : e > 0.35 ? C[5] : e > -0.45 ? C[4] : C[3]));
      }
      hoop(p, 0, 0, 12 + 125 * ease.outQuart(clamp((t - 0.1) / 0.55)), clamp((t - 0.1) / 0.55), C);
      if (t > 0.08 && t < 0.24) { const k = 1 - (t - 0.08) / 0.16; p.circle(0, 0, 34 * k, C[4]); p.circle(0, 0, 28 * k, WHITE); }
      ps.draw(p, "front"); lights.draw(p);
    },
  };
}
