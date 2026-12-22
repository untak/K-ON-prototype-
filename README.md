# K-ON 프로토타입

순환 트랙 위의 요괴를 막는 1스테이지 오토배틀 디펜스 프로토타입. Godot 4.7(GDScript), 세로 720×1280.

## 실행
Godot 4.7에서 `project.godot`을 열고 F5. 처음 열 때 리소스 임포트가 한 번 돈다.

| 조작 | |
|---|---|
| 카드 누르기 | 구매 (자동 배치, 같은 기물 3개면 ★ 승급) |
| 기물 드래그 | 이동·교환. 상점에 놓으면 판매 |
| 기물 누르기 | 능력치·사거리 |
| Space / 1·2·3 / R | 전투 시작 / 배속 / 전투 재시작 |

오른쪽 위 **실험실**에서 규칙을 바꿔 비교한다: 보드 1개·2개, 새로고침 비용, 전투 중 이동, 황금 타일 강제 등장.

## 폴더
| | |
|---|---|
| `Resources/Tables/*.csv` | 기물·적·웨이브·상점 확률·시너지·타일 수치. **밸런스는 여기만 고친다** |
| `Resources/Unit`, `Resources/Enemy` | 임시 스프라이트. 같은 파일 이름으로 덮어쓰면 교체된다 |
| `Resources/Sounds`, `Scripts/Audio` | 배경 음악·효과음과 볼륨 설정 |
| `Resources/VFX/PixelFX` | PixelFX가 만든 시트. 직접 고치지 않는다 |
| `Scripts/Run` | 한 판의 규칙(상점·합성·타일·저장점)과 게임 흐름 |
| `Scripts/Battle`, `Board`, `Unit`, `VFX`, `UI` | 전투, 보드, 기물 표시, 이펙트, 화면 |
| `tools/pixelfx` | 이펙트 원본 코드와 내보내기 ([설명](tools/pixelfx/README.md)) |
| `docs/devlog.md` | 작업 기록 (기능마다 4줄, 맨 아래에 추가) |

## 검사
규칙 테스트:
```bash
godot --headless --path . res://Scenes/Test/run_tests.tscn
```
봇 자동 플레이 (판 수, 보드 수, `smart` 또는 `casual`):
```bash
godot --headless --path . res://Scenes/Test/run_tests.tscn -- 20 1 smart
```
마우스 입력 테스트 (스크린샷도 저장):
```bash
godot --path . res://Scenes/Test/capture.tscn -- <저장 폴더> input
```

## 출처
- 이펙트 라이브러리: [PixelFX](https://github.com/patch-gg/pixelfx) (MIT)
- 배경 음악·효과음: 같은 제작자의 이전 프로젝트에서 가져옴 (효과음은 대부분 ElevenLabs로 생성)
- 글꼴: Noto Sans KR (SIL OFL 1.1, `asset/fonts/OFL.txt`)
