# K-ON 프로토타입 (출구 방어)

입구에서 출구로 가는 요괴를 15칸에 놓은 기물로 막는 오토배틀 디펜스 시험판. 8자 길·30칸 판과 규칙이 다른 별도 시험판이라 가지(branch)를 나눠 둔다. Godot 4.7(GDScript), 기준 해상도 360×720(정수배 확대).

## 실행
Godot 4.7에서 `project.godot`을 열고 F5. 처음 열 때 리소스 임포트가 한 번 돈다.

- **새로 시작**: 3막 열여덟 구간. 막마다 전투 → 전투 → 이벤트 → 전투 → 보물 상점 → 보스(구미호 / 두억시니 / 목야유광). 막을 넘기면 생명력 30 회복. 전투마다 웨이브 3개, 끝나면 보물 3개 중 하나
- **후반 체험**: 화·저승·목 4에서 시작해 보물을 고르고 전투 11과 목야유광. 목야유광이 빠져나가면 끝

| 조작 (마우스·터치 같음) | |
|---|---|
| 상점 카드 짧게 / 길게 누르기 | 대기석(차면 빈칸)에 구매 / 설명 |
| 상점 카드 끌기 | 놓은 칸에 구매. 같은 1성 위에 놓으면 바로 합성 |
| 기물 끌기 | 배치 칸·대기석 사이 이동과 교환. 같은 기물·같은 별에 겹치면 합성. 아래쪽에 놓으면 판매. 전투 중에는 끄는 동안 느려진다 |
| 기물 누르기 | 능력치·스킬·사거리 |
| 위쪽 태그 줄 누르기 | 시너지 창, 주력 태그 3개 고르기와 바꾸기 (3·5단계는 주력만 켜진다. 전투 중 교체는 전투마다 1번) |
| 멈춤 | 전투를 멈추고 정보만 본다 (배치·구매·합성·판매·설화·웨이브 부르기는 막힌다) |
| 메뉴·처음 화면의 막대 | 이펙트 투명도 0~70% |
| Space / 1·2 / P (PC) | 전투 시작·다음 웨이브 부르기 / 배속 / 멈춤 |

합성 방식(직접/자동)은 처음 화면과 메뉴에서 바꾼다. 기본은 자동 합성이다.

보물의 등급별 성능 평가는 `docs/treasure_value.md`에 있다.

## 안드로이드 APK
Godot에서 Android 익스포트 템플릿, SDK, 서명 키를 설정한 뒤 만든다 (arm64 전용, 안드로이드 7.0 이상).
```bash
godot --headless --path . --export-release Android build/k-on-exit.apk
```

## 웹 (아이폰 시험용)
`build/web`에 만든다. 엔진 파일은 올리기 쉽게 두 조각으로 나눈다. 파일을 직접 열면 안 되고 웹 서버에 올려야 한다.
```bash
GODOT=godot tools/web/build.sh
```

## 폴더
| | |
|---|---|
| `Resources/Tables/*.csv` | 기물·스킬·적·전투·구간·상점 확률·시너지·보물·이벤트 수치. **밸런스는 여기만 고친다**. 적 체력·기물 공격력·엽전은 기준값 SH·SA·SC(`Config.csv`)의 배수로 적고, 의도를 `Intent`로 끝나는 열에 남긴다 |
| `Resources/Enemy` | 적 그림 |
| `Resources/Unit` | 기물 그림. `<Id>.png`(64×64, 왼쪽을 본 모습)를 넣으면 도형 대신 쓰고, `<Id>_weapon.png`(왼쪽 끝이 손잡이)가 있으면 손에 쥔다. 휘두르는 이펙트는 `Unit.csv`의 `AttackFx` |
| `Resources/Sounds`, `Scripts/Audio` | 배경 음악·효과음과 볼륨 설정 |
| `Resources/VFX/PixelFX` | PixelFX가 만든 시트. 직접 고치지 않는다 |
| `Scripts/Run` | 한 판의 규칙(상점·합성·시너지·음양)과 게임 흐름, 시험 기록 |
| `Scripts/Battle`, `Board`, `Unit`, `VFX`, `UI` | 전투, 보드, 기물 표시, 이펙트, 화면 |
| `tools/pixelfx` | 이펙트 원본 코드와 내보내기 ([설명](tools/pixelfx/README.md)) |
| `docs/devlog.md` | 작업 기록 (기능마다 4줄, 맨 아래에 추가) |

## 검사
규칙 테스트:
```bash
godot --headless --path . res://Scenes/Test/run_tests.tscn
```
봇 자동 플레이 (판 수, `RUN`+`tags`/`random` 또는 `TRIAL`+`idle`/`fire`/`both`):
```bash
godot --headless --path . res://Scenes/Test/run_tests.tscn -- 20 RUN tags
```
입력 시험 (`mouse` 또는 `touch`):
```bash
godot --path . res://Scenes/Test/capture.tscn -- <저장 폴더> input touch
```
단추로 한 판 끝까지 (`RUN` 또는 `TRIAL`):
```bash
godot --path . res://Scenes/Test/capture.tscn -- <저장 폴더> flow RUN
```

## 출처
- 이펙트 라이브러리: [PixelFX](https://github.com/patch-gg/pixelfx) (MIT)
- 배경 음악·효과음: 같은 제작자의 이전 프로젝트에서 가져옴 (효과음은 대부분 ElevenLabs로 생성)
- 글꼴: Noto Sans KR (SIL OFL 1.1, `asset/fonts/OFL.txt`)
