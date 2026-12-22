import { Particles, Lights, P, Rng, fit, WHITE, TAU, ease, clamp } from "../../core/index.js";
import { hoop } from "./_lib.js";

export const meta = {
  name: "현무 빙갑", desc: "The black tortoise's shell stamped in ice: hexagon plates snap open outward one ring at a time, hold, crack and drift off as flakes.",
  tags: ["ice", "aoe", "kon", "one-shot"], size: [136, 128], origin: [68, 64], duration: 0.88, loop: false, fps: 30, bg: "ground",
  options: { palette: ["#0c1c40", "#1c4c8c", "#3a94d8", "#86d8ff", "#dcf8ff", "#ffffff"], cell: 13, seed: 17 },
};

const hexPts = (x, y, r) => Array.from({ length: 7 }, (_, i) => [x + Math.cos((i / 6) * TAU + TAU / 12) * r, y + Math.sin((i / 6) * TAU + TAU / 12) * r * 0.9]);

export function create(o) {
  const C = fit(o.palette, 6), R = new Rng(o.seed), ps = new Particles({ rng: R }), lights = new Lights(), plates = [], c = o.cell;
  for (let q = -2; q <= 2; q++) for (let r = -2; r <= 2; r++) {
    const ring = Math.max(Math.abs(q), Math.abs(r), Math.abs(q + r));
    if (ring > 2 || (ring === 2 && R.chance(0.12))) continue;
    plates.push({ x: c * Math.sqrt(3) * (q + r / 2), y: c * 1.5 * r * 0.9, d: ring * 0.045 + R.range(0, 0.02), e: 0.4 + R.range(0, 0.2) - ring * 0.04, ring });
  }
  for (const h of plates) for (let i = 0; i < 2; i++) ps.spawn(P.FLAKE, h.x + R.range(-6, 6), h.y + R.range(-6, 6), h.x * 0.9 + R.range(-14, 14), h.y * 0.9 + R.range(-20, 4), R.range(0.2, 0.32), R.pick([C[4], C[3], WHITE]), R.range(0.8, 2), h.e);
  for (let i = 0; i < 6; i++) { const a = R.range(0, TAU); ps.spawn(P.VAPOUR, Math.cos(a) * 20, Math.sin(a) * 17, Math.cos(a) * 26, Math.sin(a) * 20, R.range(0.4, 0.65), C[3], R.range(5, 8), 0.05); }
  lights.add(0, 0, 58, C[2], 0.6, 0.65); lights.add(0, 0, 24, C[4], 0.6, 0.13);
  let t = 0;
  return {
    update(dt) { t += dt; ps.update(dt); lights.update(dt); },
    draw(p) {
      ps.draw(p, "back");
      for (const h of plates) {
        const u = t - h.d; if (u < 0 || t > h.e + 0.1) continue;
        const pop = ease.outBack(clamp(u / 0.1)), out = clamp((t - h.e) / 0.1), pts = hexPts(h.x, h.y, (c - 1.2) * pop * (1 - out * 0.35));
        const fresh = u < 0.06;
        if (out < 0.5) p.poly(pts.slice(0, 6), fresh ? C[4] : C[1], fresh ? 1 : 0.5);
        p.polyline(pts, fresh ? WHITE : h.ring === 2 ? C[2] : C[3], 1 - out);
        if (!fresh) { // 등딱지 안쪽 무늬 + 왼쪽 위 모서리 반사광
          p.polyline(hexPts(h.x, h.y, (c - 6) * pop), C[2], 0.9 - out);
          p.line(pts[2][0], pts[2][1], pts[3][0], pts[3][1], C[4], 1 - out); p.line(pts[3][0], pts[3][1], pts[4][0], pts[4][1], WHITE, 1 - out);
        }
      }
      const u = clamp(t / 0.3);
      hoop(p, 0, 0, 6 + 46 * ease.outQuart(u), u, C, 0.9);
      ps.draw(p, "front"); lights.draw(p);
    },
  };
}
