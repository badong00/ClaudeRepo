# 횃불 길드

단원의 급여와 신뢰, 죽음까지 책임지는 길드 경영 게임입니다. *Dungeons & Dynasties* 의 구조(길드 경영 + 자동 전투 원정 + 승강 리그)에 풋볼 매니저의 선수단 관리를 더했습니다. 이름·문구·세계관·그림·소리·수치·코드는 모두 새로 만들었습니다.

- 분석 문서: [Dungeons & Dynasties](docs/01_분석_DungeonsAndDynasties.md), [풋볼 매니저에서 가져온 것](docs/02_FM_시스템.md)
- 엔진: Godot 4.7 이상 (4.7.2에서 시험함). 게임은 GDScript, 도구와 시험 실행은 파이썬.

## 실행

Godot에서 이 폴더의 `project.godot` 을 열고 실행하거나:

```sh
godot --path torch-guild --import   # 처음 한 번
godot --path torch-guild
```

## 노는 법

1. 막히면 **오른쪽 위 버튼**을 누르세요. 늘 다음 할 일을 가리킵니다.
2. **업무함**의 편지에 답합니다. 답을 기다리는 편지가 있으면 하루가 넘어가지 않습니다.
3. **원정**에서 의뢰와 네 사람을 고릅니다. 침수, 암흑, 저주, 혹한에 맞는 단원이 유리합니다.
4. 문 앞에서 연설하고, 싸우는 동안 작전을 바꾸거나 **몰아쳐라 / 버텨라 / 침착하게**를 외칩니다. 방 사이에서는 전진, 야영, 철수를 고릅니다.
5. 7일마다 급여가 나가고 **리그 경기**가 열립니다. 상대 분석에서 노릴 사람을 정할 수 있습니다.
6. **분위기**를 살피세요. 출전 약속을 어기거나 급여가 박하면 신뢰가 무너지고, 재계약 때 떠납니다.
7. 1년은 56일입니다. 1·2위는 승격, 7·8위는 강등이고, 후원자가 과제를 매깁니다. 4주 연속 적자면 길드가 문을 닫습니다.

죽은 단원은 돌아오지 않습니다.

## 내 도트 그림 쓰기

```sh
pip install pillow
python3 tools/import_art.py <도트 게임 폴더>
```

이름이 같은 영웅 21종과 부엉곰, 해골 궁수, 포탑이 그 그림으로 바뀝니다. 원본은 읽기만 하고, 결과는 `local_art/` 에만 들어갑니다. 이 폴더는 `.gitignore` 에 있어 저장소에 올라가지 않습니다. 나머지 괴물은 이 게임의 그림을 계속 씁니다.

## 웹에서 하기

```sh
python3 tools/pack_web.py                # build/torch-guild.html 하나로 묶는다 (웹 내보내기 템플릿 필요)
```

휴대폰에서는 가로로 눕혀 하세요. 화면이 세로로 고정돼 있어도 게임이 옆으로 누워 꽉 차게 나옵니다.

## 구조

| 폴더 | 내용 |
|---|---|
| `core/` | 규칙. 화면을 모릅니다. `battle.gd`(정수 전투, 같은 시드 = 같은 결과), `delve.gd`(원정), `world.gd`(길드·리그·저장), `people.gd`(능력치·위계·만족), `club.gd`(편지·훈련·참모·후원자), `deal.gd`(협상) |
| `view/` | 화면. 규칙의 결과를 그리기만 합니다. `screens/`(메뉴 화면), `kit/`(버튼·표·그래프 부품), `fx.gd`(화면 전환) |
| `data/` | 직업 21종, 괴물 15종, 지역, 시설, 특성, 사건, 능력치와 훈련 (JSON) |
| `tools/` | 그림·소리 만들기, 도트 그림 변환, 웹 묶기, 균형 측정 |
| `tests/` | 규칙 시험, 자동 플레이, 화면 시험 |

## 시험

```sh
python3 tools/gd.py tests/test_core.gd   # 규칙
python3 tests/test_import.py             # 그림 변환 (흉내 낸 폴더로 시험)
python3 tests/test_text.py               # 화면 글자가 모두 글꼴에 있는지
python3 tools/balance.py 8 6             # 자동 플레이 8판 x 6년
python3 tools/gd.py tests/monkey.gd 1     # 화면 버튼을 무작위로 눌러 보기 (숫자는 시드)
GD_LIMIT=110 python3 tools/gd.py tests/sweep.gd 0 4   # 모든 화면의 단추를 하나씩 눌러 보기 (0~3 네 조각, 조각마다 약 90초)
godot --path . --fixed-fps 30 -s tests/tour.gd -- <폴더> menu   # 화면 사진 (title, menu, people, delve, match, year)
```

## 권리

- 그림(`assets/units`, `assets/scenes`, `assets/ui`): `tools/make_units.py`, `make_scenes.py`, `make_ui.py` 가 그린 원본입니다.
- 소리와 음악(`assets/sfx`): `tools/make_sound.py` 가 만든 원본입니다.
- 글꼴(`assets/fonts`): [Hahmlet](https://github.com/hyper-type/hahmlet), SIL OFL 1.1. 쓰는 글자만 남긴 부분 글꼴이며, 라이선스를 함께 넣었습니다.
