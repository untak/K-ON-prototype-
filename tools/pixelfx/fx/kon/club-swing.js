import { Particles, Lights, P, Rng, fit, WHITE, ease, clamp } from "../../core/index.js";

// 위에서 아래로 내리긋는 굵은 초승달. 날이 아니라 몽둥이라 끝이 뭉툭하고, 바람 줄기 둘이 뒤따른다.
export const meta = {
  name: "육모방망이 휘두르기", desc: "A blunt baton sweeps over and down in front: a fat wood-green crescent with a white rim, two wind streaks behind it and chips off the end.",
  tags: ["melee", "kon", "directional", "one-shot"], size: [104, 112], origin: [44, 60], duration: 0.36, loop: false, fps: 30, bg: "ground",
  options: { palette: ["#0c2a18", "#1c6a3a", "#3aa85a", "#7ade7a", "#ccffb8", "#ffffff"], radius: 40, seed: 5 },
};

const A0 = -2.0, A1 = 0.75, SPAN = A1 - A0;

export function create(o) {
  const C = fit(o.palette, 6), R = new Rng(o.seed), ps = new Particles({ rng: R }), lights = new Lights(), S = o.radius;
  let t = 0, landed = false;
  // 머리(head)에서 꼬리로 갈수록 가늘고 어두워진다
  const crescent = (p, r, w, head, tail, age) => p.shade(-r - 2, -r - 2, r + 2, r + 2, (x, y, out) => {
    const v = (Math.atan2(y, x) - A0) / SPAN;
    if (v < tail || v > head) return;
    const u = (v - tail) / Math.max(head - tail, 0.01), width = w * Math.pow(u, 0.75) * (u > 0.93 ? 0.8 : 1), q = (r - Math.hypot(x, y)) / width;
    if (q < 0 || q > 1 || width < 0.8) return;
    const step = q * 2.6 + age * 2.2 + (1 - u) * 1.6;
    out.c = step < 0.9 ? WHITE : C[clamp(5 - Math.floor(step), 1, 5)];
    out.a = Math.min(1, u / 0.3);
  });
  return {
    update(dt) {
      t += dt;
      if (!landed && t > 0.07) {
        landed = true;
        const x = Math.cos(A1) * (S - 5), y = Math.sin(A1) * (S - 5);
        for (let i = 0; i < 9; i++) { const a = A1 + 1.3 + R.range(-0.7, 0.7), v = R.range(60, 170); ps.spawn(P.MOTE, x, y, Math.cos(a) * v, Math.sin(a) * v, R.range(0.1, 0.24), R.pick([C[4], C[3], C[2]]), 0.8); }
        lights.add(x, y, 22, C[3], 0.4, 0.16);
      }
      ps.update(dt); lights.update(dt);
    },
    draw(p) {
      const head = ease.outCubic(clamp((t + 0.02) / 0.09)), tail = ease.inOutQuad(clamp((t - 0.05) / 0.2)), age = clamp(t / 0.27);
      if (tail < 1) {
        crescent(p, S, 15 * (1 - tail * 0.5), head, tail, age);
        for (const [r, lag] of [[S * 0.52, 0.12], [S * 0.36, 0.2]]) crescent(p, r, 2.6, Math.max(head - lag, 0), Math.min(tail + 0.15, 1), 0.6);
      }
      ps.draw(p); lights.draw(p);
    },
  };
}
