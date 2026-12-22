import { fit, WHITE, TAU } from "../../core/index.js";

export const meta = {
  name: "도깨비불 투사체", desc: "A will-o'-wisp in flight: a white bead with a tail of three licking flames, facing right. Neutral, tinted in the engine.",
  tags: ["projectile", "kon", "loop"], size: [40, 24], origin: [28, 12], duration: 0.4, loop: true, fps: 30, bg: "ground",
  options: { palette: ["#3c3c44", "#80808c", "#c4c4d0", "#f0f0f8", "#ffffff"], seed: 1 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 5), ph = (t / meta.duration) * TAU;
  for (let x = 0; x <= 21; x += 0.5) {
    const u = x / 21, y = Math.sin(ph - x * 0.42) * u * 3.2, w = 4.2 * Math.pow(1 - u, 0.8) * (1 + 0.15 * Math.sin(ph * 2 - x));
    for (let e = -w; e <= w; e += 0.5) p.px(-x, y + e, Math.abs(e) > w * 0.62 ? C[1] : u > 0.55 ? C[2] : C[3]);
  }
  p.circle(0, 0, 4.2, C[2]); p.circle(0.5, 0, 3, WHITE);
  p.glow(0, 0, 11, C[2], 0.45); p.glow(-8, 0, 8, C[1], 0.25);
}
