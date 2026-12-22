import { Particles, Lights, P, Rng, fit, WHITE, TAU, ease, clamp } from "../../core/index.js";
import { tongue } from "./_lib.js";

export const meta = {
  name: "여우불", desc: "Ghostly fox fire: curling tongues of flame spin open like a flower round a white heart, then pinch out into embers.",
  tags: ["fire", "kon", "one-shot"], size: [96, 96], origin: [48, 48], duration: 0.63, loop: false, fps: 30, bg: "ground",
  options: { palette: ["#07263a", "#0c5470", "#159cb4", "#46dcd8", "#b4fff0", "#ffffff"], petals: 6, radius: 20, seed: 5 },
};

export function create(o) {
  const C = fit(o.palette, 6), R = new Rng(o.seed), ps = new Particles({ rng: R, sparks: [C[4], C[3], C[2], C[1]] }), lights = new Lights();
  const petals = Array.from({ length: o.petals }, (_, i) => ({ a: (i / o.petals) * TAU + R.range(-0.2, 0.2), L: R.range(0.75, 1.1), d: R.range(0, 0.05), w: R.range(3.6, 5) * (o.radius / 20) }));
  for (let i = 0; i < 12; i++) {
    const a = R.range(0, TAU), v = R.range(25, 85) * (o.radius / 20);
    ps.spawn(P.EMBER, Math.cos(a) * 6, Math.sin(a) * 6, Math.cos(a) * v, Math.sin(a) * v, R.range(0.25, 0.5), 0, i % 3 ? 1 : 2, R.range(0.05, 0.13));
  }
  lights.add(0, 0, o.radius * 1.9, C[3], 0.6, 0.45);
  let t = 0;
  return {
    update(dt) { t += dt; ps.update(dt); lights.update(dt); },
    draw(p) {
      for (const f of petals) {
        const u = clamp((t - f.d) / 0.42);
        if (u <= 0 || u >= 1) continue;
        const out = ease.outQuart(u), a = f.a + out * 1.1, r = o.radius * 0.62 * out, fade = 1 - ease.inCubic(u);
        tongue(p, Math.cos(a) * r, Math.sin(a) * r, a + 0.1, o.radius * 1.05 * f.L * fade, f.w * 1.15 * fade, 1.15, C, 1 - u * 0.62);
      }
      if (t < 0.12) { const k = t / 0.12, r = o.radius * 0.42; p.circle(0, 0, r * (1 - k * 0.5) + 1.5, C[4]); p.circle(0, 0, r * (1 - k * 0.7), WHITE); }
      ps.draw(p); lights.draw(p);
    },
  };
}
