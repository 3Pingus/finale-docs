# 핀알래 (Finále) 기획 문서

> 내 금융 혜택, 알고 고를래. 사용자의 소비 패턴으로 카드별 예상 할인·적립 혜택을 계산해 추천하는 서비스의 MVP 기획 저장소.

**먼저 읽을 것:** [`plan/summary.md`](plan/summary.md) (기획 총정리). 기획 전체와 용어(0장), 담당·일정(9장), 남은 결정(10장)이 있다.

이 저장소가 기준 문서다. 노션(기획서·회의록·일정 DB)은 회의 기록과 요약을 두는 곳이고, ERDCloud는 그림용이다. 내용이 서로 다르면 이 저장소를 따른다.
앱 코드는 프론트엔드·백엔드 저장소에 따로 있다.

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
| `card-data/schema/` | 카드 JSON Schema v0.4(최신)·v0.3(정답지 형식), 변경 내용 |
| `card-data/answer-key/` | 정답지 13장(LLM 추출 정확도 측정용), 정답지 없는 카드들의 조건 메모 |
| `card-data/cards/` | 검수가 끝난 카드 JSON을 둘 곳 (I3·I4) |
| `tools/calc/` | 참고용 Python 계산기와 예시 프로필 |

## 작업 규칙

- 브랜치는 `main`과 짧은 작업 브랜치(`docs/<주제>`)만 쓴다. PR은 Squash and Merge로 넣고, 다른 사람이 최신 문서를 볼 수 있도록 되도록 그날 병합한다.
- 결정이 바뀌면 지우지 않고 "(12/10 변경, 이전: …)"처럼 이력을 남긴다. 결정 날짜와 근거는 노션 회의록에 둔다.
- 파일 이름에 버전을 붙이지 않는다(JSON Schema는 예외). 버전은 문서 머리말에 적고, 큰 결정 반영 때 태그를 단다.
- 스키마를 바꿀 때는 `db/schema.sql`을 먼저 고친다. 백엔드 저장소에는 같은 변경을 새 마이그레이션 파일로 넣고 PR에 이 저장소 커밋 링크를 단다.
- 카드 상품설명서 PDF는 넣지 않는다(`.gitignore`).

## 주의할 점

1. **정답지 13장은 v0.3 형식이다.** v0.4 스키마로는 `shinhan-discount-plan-plus.json` 1장이 `PREV_MONTH_SPEND` 때문에 실패한다. 신한 처음도 v0.4 형식(`calc.basis`)으로 고쳐야 한다. I3에서 고친다.
2. **`is_airline`은 아직 스키마와 정답지에 없다.** D4에서 v0.4 스키마에 필드를 추가하고 정답지에 값을 넣는다(13장 중 `samsung-mileage-platinum-skypass`만 `true`).
3. **환산값은 DB seed가 기준이다.** 12/10부터 모든 포인트·마일리지를 1원으로 환산한다. `db/seed_common_code.sql`, `tools/calc/reward_programs.json`, 카드 JSON의 `krw_value`가 모두 1.0이다.
4. **계산기는 참고용이다.** 추천 엔진(I6)은 총정리 5장 규칙대로 Java로 새로 만든다.
   - 실행: `cd tools/calc && python3 scripts/calc.py ../../card-data/answer-key sample_profiles_v03.json out.json`

## DB 만들기 (예)

```bash
createdb finale
psql -d finale -v ON_ERROR_STOP=1 -f db/schema.sql
psql -d finale -v ON_ERROR_STOP=1 -f db/seed_common_code.sql
```
