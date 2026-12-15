# 핀알래 (Finále) 기획 문서

> **핀알래 (Finále) | 내 금융 혜택, 알고 고를래.**  
> 사용자의 소비 패턴으로 카드별 예상 할인·적립 혜택을 계산해 추천하는 서비스의 MVP 기획 저장소.

**먼저 읽을 것:** [`plan/summary.md`](plan/summary.md) (기획 총정리). 기획 전체와 용어(0장), 담당·일정(9장), 남은 결정(10장)이 있다.

이 저장소가 기준 문서다. 노션(기획서·회의록·일정 DB)은 회의 기록과 요약을 두는 곳이고, ERDCloud는 그림용이다. 내용이 서로 다르면 이 저장소를 따른다.
앱 코드는 프론트엔드·백엔드 저장소에 따로 있다.

## PR을 올리기 전에 꼭 지킬 규칙 (팀원·AI 공통)

> **새 파일은 무조건 `_stage/`에 넣고, 이미 있는 파일은 제자리에서 직접 고친다.**

- **새 파일**(지금 `main`에 없는 경로의 파일): 어디에 둘지 알더라도 `_stage/<파일명>`으로 올린다. 아래 위치표의 폴더에 직접 만들지 않는다. 팀장이 리뷰하면서 **같은 PR 안에서** 제자리로 옮긴 뒤 머지하므로 `main`에는 `_stage/`가 남지 않는다.
- **기존 파일 수정**: `main`에 이미 있는 파일은 그 경로 그대로 고친다. `_stage/`에 사본을 만들지 않는다(사본을 올리면 diff가 안 보이고 같은 파일이 두 개가 된다).
- 기존 파일을 옮기거나 지워야 하면 직접 하지 말고 PR 설명에 적는다.
- 예외: 팀장 본인이나 팀장이 요청해 Claude가 올리는 PR은 팀장이 위치를 정한 것이므로 제자리에 바로 둔다.
- PR 제목·브랜치 이름은 아래 "작업 규칙"을 따른다.

## 폴더 구성

| 경로 | 내용 |
|:---|:---|
| `plan/summary.md` | **기획 총정리** (필수) |
| `plan/design.md` | 카드 추천 프로세스 및 혜택 계산 설계 (버전은 문서 머리말). 계산 규칙 세부·예시, 팀 결정 항목 번호(13장) (필수) |
| `plan/design-changelog.md` | 설계 문서가 어떤 결정으로 바뀌어 왔는지 |
| `plan/original/` | 팀원 초안 원본(v0.1), 12/6 작업 배분 제안 원본 (기록용) |
| `db/schema.sql` | **기준 DB 스키마** (PostgreSQL 16, 17테이블) |
| `db/seed_common_code.sql` | 공통 코드 seed (INSERT만) |
| `db/card_version_mapping.md` | 카드 JSON 필드 → `card_version` 칼럼 대응 (D4·I5 참고) |
| `card-data/schema/` | 카드 JSON Schema v0.4.1(최신, `is_airline` 필수)·v0.4·v0.3(이전 형식), 변경 내용 |
| `card-data/answer-key/` | 정답지 13장(LLM 추출 정확도 측정용, v0.4.1), 정답지 없는 카드들의 조건 메모 |
| `card-data/cards/` | 검수가 끝난 카드 JSON (v0.4.1). 이 폴더만 DB에 적재. 지금은 정답지 13장 (I3·I4) |
| `tools/calc/` | 참고용 Python 계산기와 예시 프로필 |
| `api/spec.md` | 백엔드 API 명세(D2): 엔드포인트, 요청·응답, 오류 코드, DB 대응 |
| `infra/` | 인프라 셋업(`setup.md`), 팀원용 기술·흐름도(`list.md`), 구성도(`architecture.drawio.png`) |
| `.github/` | PR 템플릿, CODEOWNERS |

## 문서 위치표 (참고)

새 파일이 최종적으로 놓일 자리다. 새 파일은 위 규칙대로 `_stage/`로 올리고, 팀장이 이 표를 보고 옮긴다. PR 설명에 "이 표의 어디쯤이라고 생각하는지"를 적어 주면 좋다.

| 문서 종류 | 위치 | 비고 |
|:---|:---|:---|
| 기획 총정리, 추천·계산 설계, 설계 변경 이력 | `plan/` | `summary.md`, `design.md`, `design-changelog.md`를 고친다. 새 파일을 만들지 않는다 |
| 팀원 초안·제안 원본(기록용) | `plan/original/` | 고치지 않고 그대로 보관 |
| DB 스키마, 공통 코드 seed, 카드 JSON → DB 대응표 | `db/` | 스키마는 `db/schema.sql` 한 파일만 고친다 |
| 카드 JSON Schema와 변경 내용 | `card-data/schema/` | 스키마 파일명만 버전을 붙인다 |
| 정답지, 카드 조건 메모 | `card-data/answer-key/` | |
| 검수가 끝난 카드 JSON | `card-data/cards/` | 파일명은 정답지처럼 `카드사-카드명.json` |
| 참고용 계산기·예시 프로필 | `tools/calc/` | |
| LLM 추출 스크립트 | `tools/extract/` (새로 만듦) | I3. 추출 결과(DRAFT)는 넣지 않는다 |
| API 명세 | `api/` | `api/spec.md`를 고친다(12/12 PR 20으로 처음 올림. 이전: 저장소 밖 문서) |
| 인프라·배포 문서 | `infra/` | `setup.md`, `list.md`, 구성도 |
| 회의록, 일정, 기획서 요약 | 노션 | 저장소에 넣지 않는다 |
| 화면 흐름·와이어프레임 | Paper (파일 "Finale Wireframe") | 저장소에 넣지 않는다. 12/13부터 Paper가 기준(이전: Figma, 지금은 옛 초안) |
| 카드 상품설명서 PDF | 각자 보관 | `.gitignore`로 막혀 있다 |

위 표에 없는 종류의 문서가 들어오면 팀장이 옮기면서 표에 한 줄을 추가한다.

## 작업 규칙

### 브랜치

- `main` 하나와 짧은 작업 브랜치만 쓴다. 사람과 Claude 모두 같은 규칙을 따른다(`claude/…` 같은 이름은 쓰지 않는다).
- 작업 브랜치 이름은 `접두어/주제`로 짓는다. 주제는 영어 소문자와 `-`로 짧게 쓴다.

| 접두어 | 바꾸는 것 | 예 |
|:---|:---|:---|
| `docs/` | 기획·설계 문서, README, API 명세 등 문서 | `docs/annual-fee-toggle` |
| `schema/` | `db/` SQL | `schema/profile-spend-check` |
| `data/` | `card-data/` 카드 JSON·정답지·JSON Schema | `data/shinhan-mr-life` |
| `tools/` | `tools/` 계산기 | `tools/calc-annual-fee` |

- 여러 종류를 함께 바꾸면 주로 바꾸는 쪽 접두어를 쓴다.
- 머지한 브랜치는 지운다.

### 커밋·PR 제목

- `접두어: 한 줄 한국어 요약` 형식으로 쓴다. 접두어는 브랜치와 같다(`docs:`, `schema:`, `data:`, `tools:`).
- 설계 문서 버전이 바뀌면 제목 끝에 `(v0.2.xx)`를 붙인다.
- 예: `schema: profile_spend.pay_count 1 이상 CHECK (v0.2.19)`, `data: 신한 Mr.Life 정답지 한도 근거 추가`
- PR은 Squash and Merge로 넣는다. `main`에 남는 커밋 제목은 PR 제목(커밋이 하나뿐인 PR은 그 커밋 제목)이므로 둘 다 이 형식으로 쓴다.

### PR과 머지

- 오탈자 한 글자라도 `main`에 직접 커밋하지 않고 PR로 올린다. 오탈자·링크 수정처럼 내용이 바뀌지 않는 PR은 리뷰 없이 셀프 머지해도 된다(`_stage/`에 새 파일이 있는 PR은 제외).
- 내용이 바뀌는 PR은 PR 템플릿(무엇을/왜, 관련 결정 번호, 설계 버전, 노션 반영 여부)을 채운다. 리뷰어는 `.github/CODEOWNERS`에 따라 팀장이 자동으로 지정된다.
- 머지는 **Squash and Merge만** 쓴다. 다른 사람이 최신 문서를 볼 수 있도록 되도록 그날 병합한다.

### 버전과 태그

- 파일 이름에 버전을 붙이지 않는다(JSON Schema는 예외). 버전은 문서 머리말에 적는다.
- 설계 문서 버전이 바뀐 PR을 머지하면 그 squash 커밋에 `design-v0.2.xx` 태그를 단다. 한 PR에 버전이 둘 이상 올라가면 같은 커밋에 각각 단다. `design-v0.2.17`부터 달려 있다(v0.2.22·v0.2.23은 같은 커밋).

```bash
git switch main && git pull
git tag -a design-v0.2.29 -m "설계 v0.2.29"
git push origin design-v0.2.29
```

### 그 밖에

- 결정이 바뀌면 지우지 않고 "(12/10 변경, 이전: …)"처럼 이력을 남긴다. 결정 날짜와 근거는 노션 회의록에 둔다.
- 스키마를 바꿀 때는 `db/schema.sql`을 먼저 고친다. 백엔드 저장소에는 같은 변경을 새 마이그레이션 파일로 넣고 PR에 이 저장소 커밋 링크를 단다.
- 카드 상품설명서 PDF는 넣지 않는다(`.gitignore`).

## 주의할 점

1. **정답지 13장은 v0.4.1 형식이고 `card-data/cards/`에도 같은 파일이 있다(12/12).** 정답지를 고치면 `cards/`의 같은 파일도 같은 PR에서 고친다(설계 13장 34번). `answer-key/`는 LLM 정확도 측정 기준, `cards/`는 적재 대상이다. (이전: v0.3 형식이라 `shinhan-discount-plan-plus.json`이 v0.4 검증에 실패했음)
2. **`is_airline`은 스키마 v0.4.1의 필수 필드다(12/12).** 13장 중 `samsung-mileage-platinum-skypass`만 `true`. 새 카드 JSON은 v0.4.1로 검증한다(`check-jsonschema --schemafile card-data/schema/card_benefit.schema.v0.4.1.json card-data/cards/*.json`).
3. **환산값은 DB seed가 기준이다.** 12/10부터 모든 포인트·마일리지를 1원으로 환산한다. `db/seed_common_code.sql`, `tools/calc/reward_programs.json`, 카드 JSON의 `krw_value`가 모두 1.0이다.
4. **계산기는 참고용이다.** 추천 엔진(I6)은 총정리 5장 규칙대로 Java로 새로 만든다.
   - 실행: `cd tools/calc && python3 scripts/calc.py ../../card-data/answer-key sample_profiles_v03.json out.json`

## DB 만들기 (예)

```bash
createdb finale
psql -d finale -v ON_ERROR_STOP=1 -f db/schema.sql
psql -d finale -v ON_ERROR_STOP=1 -f db/seed_common_code.sql
```
