import { Particles, Lights, P, Rng, fit, WHITE, TAU, ease, clamp } from "../../core/index.js";
import { tongue, brush, hoop } from "./_lib.js";

export const meta = {
  name: "주작 화염", desc: "The vermilion bird opens its wings: two great brushed feather arcs sweep out, a corona of flame tongues follows, embers lift away.",
  tags: ["fire", "aoe", "kon", "one-shot"], size: [152, 136], origin: [76, 72], duration: 0.85, loop: false, fps: 30, bg: "ground",
  options: { palette: ["#3a0a12", "#8a1420", "#e0341c", "#ff7a1e", "#ffc848", "#fff6cc"], radius: 40, seed: 14 },
};

export function create(o) {
  const C = fit(o.palette, 6), R = new Rng(o.seed), ps = new Particles({ rng: R, sparks: [C[5], C[4], C[3], C[2]] }), lights = new Lights(), S = o.radius / 40;
  const fl = Array.from({ length: 18 }, (_, i) => ({ a: (i / 18) * TAU + R.range(-0.12, 0.12), L: R.range(17, 27) * S, w: R.range(4, 5.6) * S, d: R.range(0.02, 0.09), r: R.range(0.72, 1), b: R.sign() * R.range(0.5, 0.9) }));
  for (let i = 0; i < 24; i++) { const a = R.range(0, TAU), v = R.range(40, 130) * S; ps.spawn(P.EMBER, Math.cos(a) * 14, Math.sin(a) * 12, Math.cos(a) * v, Math.sin(a) * v - 12, R.range(0.3, 0.68), 0, i % 3 ? 1 : 2, R.range(0.04, 0.15)); }
  for (let i = 0; i < 8; i++) { const a = R.range(0, TAU); ps.spawn(P.VAPOUR, Math.cos(a) * 24 * S, Math.sin(a) * 20 * S, Math.cos(a) * 20, Math.sin(a) * 14 - 14, R.range(0.3, 0.5), C[1], R.range(5, 8) * S, 0.2); }
  lights.add(0, 0, 62 * S, C[3], 0.65, 0.5); lights.add(0, 0, 26 * S, C[5], 0.6, 0.14);
  let t = 0;
  return {
    update(dt) { t += dt; ps.update(dt); lights.update(dt); },
    draw(p) {
      ps.draw(p, "back");
      const u = clamp(t / 0.34);
      hoop(p, 0, 0, 6 + (o.radius + 4) * ease.outQuart(u), u, C, 0.86);
      for (const f of fl) {
        const v = clamp((t - f.d) / 0.44); if (v <= 0 || v >= 1) continue;
        const q = ease.outQuart(v), r = o.radius * 0.76 * q * f.r, k = 1 - ease.inCubic(v);
        tongue(p, Math.cos(f.a) * r, Math.sin(f.a) * r * 0.86, f.a, f.L * k, f.w * k, f.b, C, 1 - v * 0.65);
      }
      // 두 날개: 아래에서 위로 펼쳐지는 붓 획 세 겹
      for (let i = 0; i < 3; i++) for (const s of [1, -1]) {
        const h = ease.outCubic(clamp((t - i * 0.02) / 0.17)), tl = ease.inOutQuad(clamp((t - 0.1 - i * 0.02) / 0.24));
        if (tl < 1) brush(p, s * 5, 5, (33 - i * 9) * S, s > 0 ? 1.1 : Math.PI - 1.1, s > 0 ? -1.15 : Math.PI + 1.15, (4.2 - i) * S, h, tl, (v, e) => (v > 0.86 ? WHITE : e > 0.35 ? C[5] : e > -0.4 ? C[4] : C[3]), 0.95);
      }
      if (t < 0.1) { const k = 1 - t / 0.1; p.circle(0, 0, 11 * S * k + 2, C[4]); p.circle(0, 0, 9 * S * k, WHITE); }
      ps.draw(p, "front"); lights.draw(p);
    },
  };
}
