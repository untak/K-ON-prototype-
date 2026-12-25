import { fit, TAU } from "../../core/index.js";

export const meta = {
  name: "물웅덩이", desc: "A dark puddle seen from above: uneven rim, two ripples spreading off-centre, a drifting glint and bubbles.",
  tags: ["water", "ground", "kon", "loop"], size: [60, 60], origin: [30, 30], duration: 1.2, loop: true, fps: 15, bg: "ground",
  options: { palette: ["#0a2440", "#14508c", "#1c76bc", "#36a2e0", "#78ccf4", "#e4f8ff"], seed: 1 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 6), ph = t / meta.duration;
  const edge = (a) => 21 + 2.2 * Math.sin(a * 2 + 0.6) + 1.7 * Math.sin(a * 5 + 1.9 + Math.sin(ph * TAU) * 0.4);
  p.shade(-27, -27, 27, 27, (x, y, out) => {
    const r = Math.hypot(x, y), e = edge(Math.atan2(y, x)); if (r > e) return;
    out.a = 1; out.c = r > e - 1.2 ? C[4] : r > e - 3 ? C[2] : C[1];
    for (const [cx, cy, d, R] of [[-5, 3, 0, 17], [7, -6, 0.45, 12]]) { const u = (ph + d) % 1; if (Math.abs(Math.hypot(x - cx, y - cy) - R * u) < 0.7 && u < 0.85) out.c = u < 0.5 ? C[4] : C[3]; }
  });
  for (const [x, y, d] of [[-10, -7, 0.1], [9, 8, 0.5], [2, -12, 0.75]]) { const u = (ph + d) % 1; if (u < 0.55) p.ring(x, y, 1 + u * 2.6, 1, C[5]); }
  for (let i = 0; i < 6; i++) p.px(-11 + i + Math.sin(ph * TAU) * 1.5, -11 - i * 0.4, C[5]);
  p.glow(0, 0, 24, C[3], 0.22);
}
