# 횃불 길드

도트 영웅들을 이끌고 던전과 리그를 오가는 길드 경영 게임입니다. *Dungeons & Dynasties* 의 구조(길드 경영 + 자동 전투 탐험 + 승강 리그)를 분석해 만들었고, 이름·문구·세계관·그림·수치·코드는 모두 새로 만들었습니다.

- 분석 문서: [docs/01_분석_DungeonsAndDynasties.md](docs/01_분석_DungeonsAndDynasties.md)
- 엔진: Godot 4.7 이상 (4.7.2에서 시험함). 게임은 GDScript, 도구와 시험 실행은 파이썬.

## 실행

Godot에서 이 폴더의 `project.godot` 을 열고 실행하거나:

```sh
godot --path torch-guild --import   # 처음 한 번
godot --path torch-guild
```

## 노는 법

1. 화면 위 **지금 할 일** 한 줄을 따라가면 됩니다.
2. **탐험**에서 의뢰와 파티 4명을 고릅니다. 침수, 암흑, 저주, 혹한에 맞는 영웅이 유리합니다.
3. 방을 지날 때마다 **전진 / 야영 / 철수**를 고릅니다. 전멸하면 골드를 70% 잃고 영웅이 죽을 수 있습니다.
4. 7일마다 급여가 나가고 **리그 경기**가 열립니다. 상대도 같은 방을 지난 뒤 맞붙습니다.
5. 1년은 56일입니다. 1·2위는 승격, 7·8위는 강등입니다. 계약 갱신, 은퇴, 스승이 세대를 잇습니다.
6. 4주 연속 적자면 길드가 문을 닫습니다.

## 내 도트 그림 쓰기

```sh
pip install pillow
python3 tools/import_art.py <도트 게임 폴더>
```

이름이 같은 영웅 21종과 부엉곰, 해골 궁수, 포탑이 그 그림으로 바뀝니다. 원본은 읽기만 하고, 결과는 `local_art/` 에만 들어갑니다. 이 폴더는 `.gitignore` 에 있어 저장소에 올라가지 않습니다. 나머지 괴물은 임시 그림을 계속 씁니다.

## 웹에서 하기

```sh
python3 tools/pack_web.py                # build/torch-guild.html 하나로 묶는다 (웹 내보내기 템플릿 필요)
```

휴대폰은 가로로 돌려야 글자가 잘 보입니다.

## 구조

| 폴더 | 내용 |
|---|---|
| `core/` | 규칙. 화면을 모릅니다. `battle.gd`(정수 전투, 같은 시드 = 같은 결과), `delve.gd`(탐험), `world.gd`(길드·리그·저장) |
| `view/` | 화면. 규칙의 결과를 그리기만 합니다 |
| `data/` | 직업 21종, 괴물 15종, 지역, 시설, 특성, 사건 (JSON) |
| `tools/` | 임시 그림·소리 만들기, 도트 그림 변환, 균형 측정 |
| `tests/` | 규칙 시험, 자동 플레이, 화면 시험 |

## 시험

```sh
python3 tools/gd.py tests/test_core.gd   # 규칙
python3 tests/test_import.py             # 그림 변환 (흉내 낸 폴더로 시험)
python3 tools/balance.py 8 6             # 자동 플레이 8판 x 6년
python3 tools/gd.py tests/monkey.gd 1     # 화면 버튼을 무작위로 눌러 보기 (숫자는 시드)
godot --path . -s tests/tour.gd -- <폴더> # 실제 화면을 눌러 보며 사진 저장
```

## 권리

- `assets/placeholder`, `assets/sfx`: `tools/make_placeholder.py` 가 그린 원본입니다.
- `assets/fonts`: [Fusion Pixel Font](https://github.com/TakWolf/fusion-pixel-font) 2026.02.27, SIL OFL 1.1. 라이선스 파일을 함께 넣었습니다.
