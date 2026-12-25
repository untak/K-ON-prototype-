import { fit, TAU, Rng } from "../../core/index.js";
import { tongue } from "./_lib.js";

export const meta = {
  name: "불장판", desc: "A patch of ground on fire, seen from above: scorched blotch with glowing seams and uneven small flames standing on it.",
  tags: ["fire", "ground", "kon", "loop"], size: [64, 64], origin: [32, 34], duration: 0.8, loop: true, fps: 15, bg: "ground",
  options: { palette: ["#3a0a12", "#8a1420", "#e0341c", "#ff7a1e", "#ffc848", "#fff6cc"], seed: 6 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 6), R = new Rng(o.seed), ph = t / meta.duration, edge = (a) => 20 + 2.6 * Math.sin(a * 3 + 1) + 2 * Math.sin(a * 5 + 2.4);
  p.shade(-26, -26, 26, 26, (x, y, out) => {
    const r = Math.hypot(x, y), a = Math.atan2(y, x), e = edge(a); if (r > e) return;
    const seam = Math.abs(Math.sin(x * 0.42 + Math.sin(y * 0.33) * 1.7)) < 0.16 + 0.05 * Math.sin(ph * TAU + x);
    if (r > e - 1.4) { out.c = C[2]; out.a = 1; } else if (seam) { out.c = C[3]; out.a = 1; }
  });
  p.disc(0, 0, 20, C[0], 0.5);
  const F = Array.from({ length: 9 }, () => { const a = R.range(0, TAU), r = 17 * Math.sqrt(R.range(0.02, 1)); return { x: Math.cos(a) * r, y: Math.sin(a) * r, L: R.range(6, 14), w: R.range(1.8, 3.1), d: R.range(0, 1), n: R.range(0, 1) < 0.5 ? 1 : 2 }; }).sort((a, b) => a.y - b.y);
  for (const f of F) { const s = Math.sin((ph * f.n + f.d) * TAU); tongue(p, f.x, f.y, -Math.PI / 2 + s * 0.15, f.L * (0.8 + 0.25 * s), f.w, s * 0.5, C, 0.95); }
  p.glow(0, 0, 30, C[3], 0.35);
}
