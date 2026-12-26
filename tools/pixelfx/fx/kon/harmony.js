import { create as taegeuk, meta as big } from "./taegeuk.js";

// 조화가 터진 기물 위의 작은 태극. 전투 중에 자주 나오므로 짧다.
export const meta = {
  ...big, name: "조화", desc: "A small, quick taegeuk that snaps shut over one piece and unwinds.",
  size: [100, 100], origin: [50, 50], duration: 0.7, options: { ...big.options, radius: 20, motes: 12, seed: 2 },
};

export const create = (o) => taegeuk({ ...o, duration: meta.duration });
