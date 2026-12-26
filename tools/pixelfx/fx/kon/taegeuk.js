import { Particles, Lights, P, Rng, fit, WHITE, TAU, ease, clamp } from "../../core/index.js";
import { brush, hoop } from "./_lib.js";

// 음과 양의 기운이 양쪽에서 돌며 모여 태극을 이루고, 흰 빛과 함께 두 획으로 풀려 나간다. 조화(harmony.js)가 작은 크기로 함께 쓴다.
export const meta = {
  name: "태극", desc: "Yin and yang strokes spiral in, lock into a spinning taegeuk, flash, and unwind into two sweeping brush arcs with sun and moon motes.",
  tags: ["screen", "kon", "one-shot"], size: [220, 220], origin: [110, 110], duration: 1.3, loop: false, fps: 30, bg: "dark",
  options: { yang: ["#5a1a08", "#a8401a", "#f08a2a", "#ffd24a", "#fff0b0", "#ffffff"], yin: ["#0c1040", "#1e2a7a", "#3a52c8", "#6a8cff", "#b8ccff", "#ffffff"], radius: 46, motes: 34, seed: 5 },
};

export function create(o) {
  const A = fit(o.yang, 6), B = fit(o.yin, 6), R = new Rng(o.seed), r0 = o.radius, end = o.duration ?? 1.3;
  const hot = new Particles({ rng: R, sparks: [A[5], A[4], A[3], A[2]] }), cold = new Particles({ rng: R, sparks: [B[5], B[4], B[3], B[2]] }), lights = new Lights();
  const lock = 0.2 * end, burst = 0.55 * end;
  for (let i = 0; i < o.motes; i++) {
    const a = R.range(0, TAU), v = R.range(1.2, 3.4) * r0;
    (i % 2 ? hot : cold).spawn(P.EMBER, Math.cos(a) * r0 * 0.7, Math.sin(a) * r0 * 0.7, Math.cos(a) * v, Math.sin(a) * v, R.range(0.18, 0.32) * end, 0, 1, burst + R.range(0, 0.06));
  }
  let t = 0, lit = 0;
  return {
    update(dt) {
      t += dt; hot.update(dt); cold.update(dt); lights.update(dt);
      if (lit < 1 && t > lock) { lit = 1; lights.add(-r0 * 0.4, 0, r0 * 1.3, A[3], 0.45, 0.5 * end); lights.add(r0 * 0.4, 0, r0 * 1.3, B[3], 0.45, 0.5 * end); }
      if (lit < 2 && t > burst) { lit = 2; lights.add(0, 0, r0 * 1.8, WHITE, 0.7, 0.25 * end); }
    },
    draw(p) {
      if (t >= end - 0.02) return;
      const spin = -1.2 + 7.5 * ease.outQuad(clamp(t / end));
      if (t < lock) { // 두 기운이 돌며 모인다
        const u = t / lock, r = r0 * (2 - ease.outQuad(u));
        for (const [C, off] of [[A, 0], [B, Math.PI]]) brush(p, 0, 0, r, spin + off - 1.9, spin + off, r0 * 0.16, 1, 0.15, (v) => (v > 0.85 ? WHITE : v > 0.5 ? C[4] : C[3]));
      } else if (t < burst) {
        const grow = ease.outQuart(clamp((t - lock) / (burst - lock) * 2)), r = r0 * (1.18 - 0.18 * grow), c = Math.cos(spin), s = Math.sin(spin), white = t < lock + 0.05;
        p.shade(-r - 1, -r - 1, r + 1, r + 1, (x, y, out) => {
          const d = Math.hypot(x, y); if (d > r) { out.a = 0; return; }
          const X = x * c + y * s, Y = -x * s + y * c, h = r / 2, du = Math.hypot(X, Y + h), dl = Math.hypot(X, Y - h);
          let yang = du < h ? true : dl < h ? false : X > 0;
          if (du < r * 0.13) yang = false; else if (dl < r * 0.13) yang = true;
          if (white) return WHITE;
          const C = yang ? A : B, lit = Math.hypot(x + r * 0.35, y + r * 0.4), edge = d > r - 2 ? 5 : d > r - 4 ? 4 : 0;
          return C[edge || (lit < r * 0.42 ? 4 : lit > r * 1.12 ? 2 : 3)];
        });
      } else {
        const u = clamp((t - burst) / (end - burst)), h = ease.outQuart(clamp(u * 1.6)), tl = ease.inQuad(u), r = r0 * (1 + 0.95 * ease.outExpo(u));
        if (u < 0.16) p.circle(0, 0, r0 * (1 - u * 4), WHITE);
        for (const [C, off] of [[A, 0], [B, Math.PI]]) brush(p, 0, 0, r, spin + off, spin + off + 2.8, r0 * 0.17 * (1 - u * 0.6), h, tl, (v, e) => (v > 0.92 ? WHITE : e > 0.3 ? C[4] : e > -0.5 ? C[3] : C[2]));
        hoop(p, 0, 0, r0 * (0.8 + 1.3 * ease.outQuart(u)), u, u < 0.5 ? A : B);
      }
      hot.draw(p); cold.draw(p); lights.draw(p);
    },
  };
}
