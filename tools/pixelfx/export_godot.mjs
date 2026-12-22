#!/usr/bin/env node
// PixelFX 이펙트를 Godot용 시트로 내보낸다. 목록은 effects.json (한 효과를 팔레트만 바꿔 여러 번 쓸 수 있다).
//
//   node tools/pixelfx/export_godot.mjs <pixelfx 체크아웃> [출력 이름만 골라서...]
//
// 결과: Resources/VFX/PixelFX/<이름>.png (색, 일반 합성) + <이름>_glow.png (빛, 가산 합성) + <이름>.json (재생 정보)
// PixelFxSprite.setup("<이름>")이 JSON까지 읽으므로 인스펙터에 값을 옮겨 적을 필요가 없다.
import { cpSync, existsSync, mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const here = dirname(fileURLToPath(import.meta.url)), out = resolve(here, "../../Resources/VFX/PixelFX");
const [checkout, ...only] = process.argv.slice(2);
if (!checkout || !existsSync(join(checkout, "tools/render.mjs"))) {
  console.error("사용: node tools/pixelfx/export_godot.mjs <pixelfx 체크아웃> [이름...]\n먼저: git clone https://github.com/patch-gg/pixelfx ../pixelfx");
  process.exit(1);
}
const lib = (f) => import(pathToFileURL(resolve(checkout, "tools/lib", f)).href);
cpSync(join(here, "fx"), resolve(checkout, "src/fx"), { recursive: true });
const { loadEffect, renderFrames } = await lib("fxlib.mjs"), { encodePNG } = await lib("png.mjs");
mkdirSync(out, { recursive: true });

for (const { id, out: name, opts } of JSON.parse(readFileSync(join(here, "effects.json"), "utf8"))) {
  if (only.length && !only.includes(name)) continue;
  const fx = await loadEffect(id), { w, h, fps, frames } = renderFrames(fx, { actor: false, options: opts });
  // 한 번짜리 이펙트는 끝에 남는 빈 프레임을 잘라 시트를 줄인다
  if (!fx.meta.loop) while (frames.length > 1 && !frames.at(-1).raw.some((c) => c >>> 24) && !frames.at(-1).light.some((l) => l & 0xffffff)) frames.pop();
  const n = frames.length, columns = Math.ceil(Math.sqrt((n * h) / w)), W = Math.min(columns, n) * w, H = Math.ceil(n / columns) * h;
  const color = new Uint8ClampedArray(W * H * 4), glow = new Uint8ClampedArray(W * H * 4);
  frames.forEach((f, i) => {
    const left = (i % columns) * w, top = Math.floor(i / columns) * h;
    for (let s = 0; s < w * h; s++) {
      const d = ((top + Math.floor(s / w)) * W + left + (s % w)) * 4, l = f.light[s];
      if (f.raw[s] >>> 24) color.set(f.clear.subarray(s * 4, s * 4 + 4), d);
      else if (l & 0xffffff) glow.set([l & 255, (l >>> 8) & 255, (l >>> 16) & 255, 255], d);
    }
  });
  writeFileSync(join(out, `${name}.png`), encodePNG(W, H, color));
  writeFileSync(join(out, `${name}_glow.png`), encodePNG(W, H, glow));
  writeFileSync(join(out, `${name}.json`), JSON.stringify({ id, fps, frames: n, columns: Math.min(columns, n), pivot: fx.meta.origin, loop: !!fx.meta.loop }) + "\n");
  console.log(`${id} -> ${name} (${n}프레임, ${W}x${H})`);
}
