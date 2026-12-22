// K-ON 이펙트 공용 붓질. 전부 (0,0) = 맞은 지점(적 몸 중심)이 기준이고, 중력·바닥이 없다.
import { clamp, WHITE } from "../../core/index.js";

/** 끝으로 갈수록 가늘어지는 빛살. from..1 구간만 그려서 밖으로 빠져나가게 한다. */
export function ray(p, x, y, a, len, w, C, from = 0) {
  const c = Math.cos(a), s = Math.sin(a), n = C.length;
  for (let d = from * len; d <= len; d += 0.5) {
    const u = d / len, hw = w * Math.pow(1 - u, 1.4);
    const col = u < 0.3 ? WHITE : u < 0.65 ? C[n - 2] : C[n - 3];
    p.px(x + c * d, y + s * d, col);
    for (let o = 0.5; o <= hw; o += 0.5) for (const e of [-o, o]) p.px(x + c * d - s * e, y + s * d + c * e, col);
  }
}

/** 붓 획: a0에서 a1로 도는 호. head = 진행도, tail = 꼬리가 따라온 정도. 가운데가 굵고 양 끝이 뾰족하다. */
export function brush(p, x, y, r, a0, a1, w, head, tail, colorAt, sy = 1) {
  const steps = Math.ceil(Math.abs(a1 - a0) * r * 2);
  for (let i = 0; i <= steps; i++) {
    const u = i / steps;
    if (u > head || u < tail) continue;
    const v = (u - tail) / Math.max(0.001, head - tail), hw = w * Math.pow(Math.sin(Math.PI * clamp(v * 0.92 + 0.04)), 0.8) * (0.35 + 0.65 * v);
    const a = a0 + (a1 - a0) * u;
    for (let o = -hw; o <= hw; o += 0.5) p.px(x + Math.cos(a) * (r + o), y + Math.sin(a) * (r + o) * sy, colorAt(v, hw ? o / hw : 0));
  }
}

/** 단단한 고리: 점선으로 흐려지는 대신 두께가 줄고 색이 한 단계씩 어두워지다 끊어져 사라진다. u = 진행도 0..1 */
export function hoop(p, x, y, r, u, C, sy = 1) {
  if (u <= 0 || u >= 1) return;
  const n = C.length, col = u < 0.3 ? C[n - 1] : u < 0.6 ? C[n - 2] : C[n - 3], gap = u < 0.55 ? 0 : (u - 0.55) / 0.45, w = u < 0.3 ? 2 : 1;
  for (let a = 0; a < Math.PI * 2; a += 0.4 / r) {
    if (((a * 5) / (Math.PI * 2) + 0.13) % 1 < gap) continue;
    for (let k = 0; k < w; k++) p.px(x + Math.cos(a) * (r - k), y + Math.sin(a) * (r - k) * sy, col);
  }
}

/** 불꽃 혀: 뿌리가 둥글고 끝이 휘어 뾰족한 물방울. */
export function tongue(p, x, y, a, len, w, bend, C, heat) {
  const n = C.length, layers = [[1, 3], [0.68, 2], [0.38, 1]];
  for (const [k, back] of layers) {
    const col = C[clamp(Math.round((n - back) * heat), 1, n - 1)], L = len * (0.55 + 0.45 * k), W = w * k;
    for (let d = 0; d <= L; d += 0.5) {
      const u = d / L, b = a + bend * u * u, hw = W * (u < 0.22 ? Math.sqrt(u / 0.22) : Math.pow((1 - u) / 0.78, 1.15));
      const cx = x + Math.cos(b) * d, cy = y + Math.sin(b) * d;
      for (let o = -hw; o <= hw; o += 0.5) p.px(cx - Math.sin(b) * o, cy + Math.cos(b) * o, col);
    }
  }
}
