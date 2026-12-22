# PixelFX 이펙트

`fx/kon/*.js`가 원본, `effects.json`이 내보낼 목록(색·크기 변형 포함)이다. 결과는 `Resources/VFX/PixelFX/`에 이펙트마다 세 파일로 나온다.

- `<이름>.png` 색, `<이름>_glow.png` 빛 (게임에서 가산 합성)
- `<이름>.json` 프레임 크기·개수·fps·중심점

## 고치는 순서
1. PixelFX를 프로젝트 **밖에** 받는다. Node만 있으면 된다.
```bash
git clone https://github.com/patch-gg/pixelfx ../pixelfx
```
2. `fx/kon/<이름>.js`나 `effects.json`을 고친다.
3. 내보낸다. 이름을 빼면 전부 다시 만든다.
```bash
node tools/pixelfx/export_godot.mjs ../pixelfx thunder
```

게임에서는 `PixelFxSprite.spawn(부모, &"이름", 위치)`로 재생한다. 빛 세기는 `Scripts/VFX/pixel_fx_sprite.gd`의 `GLOW_STRENGTH`.
