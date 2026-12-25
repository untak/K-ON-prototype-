import { fit, TAU } from "../../core/index.js";
import { tongue } from "./_lib.js";

export const meta = {
  name: "화상", desc: "Flames clinging to a body: five tongues of different heights lick up from the feet, each on its own beat.",
  tags: ["fire", "status", "kon", "loop"], size: [48, 46], origin: [24, 37], duration: 0.8, loop: true, fps: 15, bg: "ground",
  options: { palette: ["#3a0a12", "#8a1420", "#e0341c", "#ff8a1e", "#ffd24a", "#fff6cc"], seed: 1 },
};
const T = [[-11, 0, 13, 3.4, 0.1, 1], [-5, 2, 21, 4.4, 0.45, 2], [2, 3, 15, 4, 0.8, 1], [7, 1, 24, 4.2, 0.27, 1], [12, 0, 11, 2.8, 0.62, 2]];

export function draw(p, t, o) {
  const C = fit(o.palette, 6), ph = t / meta.duration;
  for (const [x, y, L, w, d, n] of T) {
    const s = Math.sin((ph * n + d) * TAU), q = Math.sin((ph * (3 - n) + d * 1.7) * TAU);
    tongue(p, x + q * 0.8, y, -Math.PI / 2 + s * 0.14, L * (0.78 + 0.24 * q), w, s * 0.5, C, 0.92);
  }
  for (const [x, d] of [[-8, 0.2], [4, 0.55], [10, 0.86]]) { const u = (ph + d) % 1; p.px(x + Math.sin((u * 2 + d) * TAU) * 2, -12 - u * 20, u < 0.6 ? C[4] : C[3]); }
  p.glow(0, -8, 17, C[3], 0.4 + 0.06 * Math.sin(ph * TAU));
}
