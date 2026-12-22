import { fit, TAU, sparkle, WHITE } from "../../core/index.js";

export const meta = {
  name: "황금 명당", desc: "A golden seat of power: light runs round the border of the tile, corner knots pulse and glints rise. Seamless.",
  tags: ["tile", "holy", "kon", "loop"], size: [72, 88], origin: [36, 52], duration: 2, loop: true, fps: 20, bg: "ground",
  options: { palette: ["#5a3404", "#b8740c", "#f0b424", "#ffe066", "#fff6c4"], half: 25, seed: 1 },
};

export function draw(p, t, o) {
  const C = fit(o.palette, 5), H = o.half, L = H * 8, k = t / meta.duration;
  const at = (d) => { d = ((d % L) + L) % L; const s = Math.floor(d / (H * 2)), r = d % (H * 2) - H; return s === 0 ? [r, -H] : s === 1 ? [H, r] : s === 2 ? [-r, H] : [-H, -r]; };
  for (let d = 0; d < L; d++) {
    const [x, y] = at(d), run = ((d / L - k) * 2 % 1 + 1) % 1, c = run > 0.93 ? WHITE : run > 0.75 ? C[4] : run > 0.45 ? C[3] : C[2];
    p.px(x, y, c); if (run > 0.6) p.glow(x, y, 4, C[2], 0.07);
  }
  const b = 0.5 + 0.5 * Math.sin(k * TAU * 2);
  for (const sx of [-1, 1]) for (const sy of [-1, 1]) { // 모서리 회문(번개무늬) 매듭
    for (const [x, y] of [[4, 4], [5, 4], [6, 4], [7, 4], [4, 5], [4, 6], [4, 7], [7, 5], [7, 6], [7, 7], [6, 7]]) p.px(sx * (H - x), sy * (H - y), b > 0.5 ? C[3] : C[2]);
    p.glow(sx * (H - 5), sy * (H - 5), 8, C[2], 0.15 + 0.2 * b);
  }
  for (let i = 0; i < 7; i++) {
    const u = (k + i / 7) % 1, x = Math.sin(i * 2.4) * 20 + Math.sin(u * TAU) * 2, y = 16 - u * 52, a = Math.sin(Math.PI * u);
    if (a > 0.15) sparkle(p, x, y, 2.6 * a, C[4], C[3]);
  }
}
