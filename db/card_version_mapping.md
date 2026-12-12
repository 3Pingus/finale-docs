# card_version 스키마 예시 (B 카드 묶음, 12/5 하이브리드 결정 기준)

한 행 = 상품설명서 1부를 LLM으로 추출하고 검수한 결과 1건. 같은 카드를 다시 추출하거나 설명서가 개정되면 새 행이 생긴다.
`card.current_version_id`가 지금 추천에 쓰는 행을 가리키고, `card_benefit`은 `version_id`로 이 테이블에 붙는다.

> **(12/12 전수 검사) 칼럼 이름·타입·제약은 `db/schema.sql`이 기준이다.** 이 표는 12/5 B 묶음 시안이라 기준 스키마와 다른 곳이 있다. 카드 JSON 필드 → 칼럼 대응은 그대로 쓰되, 적재기(I5)는 아래 차이를 `db/schema.sql` 쪽으로 맞춘다.
> - 검수 상태 칼럼 이름: 이 표 `status` → 기준 스키마 `review_status`(text, `CK_card_version_review_status`로 DRAFT·REVIEWED만)
> - `student_only`: 12/12 결정(설계 13장 29번)으로 기준 스키마도 이 표와 같이 NOT NULL·기본 false가 됨 (이전: 기준 스키마만 NULL 허용·기본값 없음, "어느 쪽으로 맞출지 미정")
> - 아래 "추가 제약"의 REVIEWED이면 `reviewer`·`reviewed_at` NOT NULL CHECK는 기준 스키마에 없음(서버에서 검사)
> - 문자열 타입: `schema_version`·`review_no`·`doc_basis_date`·`reviewer`는 기준 스키마에서 text
> - (12/12, 설계 13장 33번) 검수는 `finale-docs` PR에서 끝나고 적재기는 `card-data/cards/`의 검수 완료 JSON만 넣는다. 그래서 적재되는 행은 모두 `review_status = REVIEWED`이고 `extracted_json`(LLM 원본)은 MVP에서 비워 둔다(DRAFT 행이 생기지 않음)
> - (12/12, 설계 13장 34번) 기준 스키마에 `source_hash`(검수 완료 JSON 정규화 SHA-256) 칼럼이 추가됨. 이 표에는 없음. 적재기가 채우고 가장 최근 버전과 비교해 같으면 새 행을 만들지 않음. `card-data/cards/`에서 빠진 카드는 `card.current_version_id`를 NULL로 둠

## 칼럼

| 묶음 | 칼럼 | 타입 | 제약 | 설명 · 카드 JSON의 어디서 오는지 |
|---|---|---|---|---|
| 식별 | version_id | bigint | PK, identity | 버전 번호(대리 키) |
| 식별 | card_id | varchar(60) | NOT NULL, FK → card | `card_id` (예: shinhan-point-plan-plus) |
| 식별 | version_no | integer | NOT NULL, UNIQUE(card_id, version_no) | 카드별 1, 2, 3… |
| 식별 | schema_version | varchar(10) | NOT NULL | `schema_version` (예: 0.3) |
| 원본 문서 | doc_title | varchar(200) | NOT NULL | `source.doc_title` |
| 원본 문서 | source_url | text | NULL | `source.url` |
| 원본 문서 | source_file | varchar(200) | NULL | 받은 PDF 파일명 (`카드사_상품명.pdf`) |
| 원본 문서 | review_no | varchar(60) | NULL | `source.review_no` 심의필 번호. KB처럼 없으면 NULL |
| 원본 문서 | review_date | date | NULL | `source.review_date` |
| 원본 문서 | doc_basis_date | varchar(50) | NULL | `source.doc_basis_date` ("25년 3월 기준" 같은 글자 그대로) |
| 원본 문서 | launch_date | date | NULL | `source.launch_date` |
| 원본 문서 | service_guarantee_years | smallint | NULL | `source.service_guarantee_years` (3 또는 5) |
| 추천 전 필터 | min_age | smallint | NULL | `eligibility.min_age` |
| 추천 전 필터 | student_only | boolean | NOT NULL, 기본 false | `eligibility.student_only` |
| 추천 전 필터 | eligibility_note | text | NULL | `eligibility.note` |
| 목록 표시 | annual_fee_domestic | integer | NULL (그 브랜드 없음, 미확인 아님) | `annual_fee` 중 국내전용 최저 `total` |
| 목록 표시 | annual_fee_overseas | integer | NULL (그 브랜드 없음, 미확인 아님) | `annual_fee` 중 해외겸용 최저 `total` |
| JSONB | annual_fee_detail | jsonb | NOT NULL, CHECK(비어 있지 않은 배열, 모든 `total` 0 이상 숫자) | `annual_fee` 배열 그대로(브랜드별 기본·제휴·가족카드). 12/12: 연회비 미확인 카드는 적재하지 않음. 카드 JSON 스키마 v0.4도 `total` 0 이상(`minimum: 0`)으로 먼저 거름 |
| JSONB | rules | jsonb | NOT NULL | 카드 단위 계산 규칙. 아래 예시 참고 |
| JSONB | unmodeled | jsonb | NOT NULL, 기본 '[]' | `unmodeled` (계산에 안 넣고 화면에만 보여 줄 혜택) |
| 추출 기록 | extracted_json | jsonb | NULL | LLM이 뽑은 원본 JSON 전체. 정답지와 비교하는 정확도 측정용 |
| 추출 기록 | extraction_model | varchar(60) | NULL | 추출에 쓴 LLM·프롬프트 버전 |
| 추출 기록 | extracted_at | timestamptz | NULL | 추출 시각 |
| 검수 | status | varchar(10) | NOT NULL, CHECK IN ('DRAFT','REVIEWED'), 기본 'DRAFT' | `review.status`. 검수 상태는 이 칼럼에만 둠 |
| 검수 | reviewer | varchar(50) | NULL | `review.reviewer` |
| 검수 | reviewed_at | timestamptz | NULL | 검수 완료 시각 |
| 검수 | review_notes | text[] | NULL | `review.notes` |
| 공통 | created_at | timestamptz | NOT NULL, 기본 now() | |
| 공통 | updated_at | timestamptz | NOT NULL, 기본 now() | |

추가 제약
- CHECK: `status = 'REVIEWED'`이면 `reviewer`, `reviewed_at`이 NOT NULL
- `card.current_version_id`는 REVIEWED인 행만 가리켜야 함 → CHECK로 못 막으니 서버에서 검사
- `card`와 `card_version`이 서로 참조하므로, `card`를 `current_version_id = NULL`로 먼저 넣고 버전을 넣은 뒤 채움

## rules(JSONB)에 들어가는 것

카드 JSON에서 아래 키만 모아 넣는다. 혜택(`benefits`)은 `card_benefit` 테이블로, 발급 자격·연회비·출처는 위 칼럼으로 빠진다.

- `prev_month_spend` (전월실적 기준, 실적 제외 항목)
- `tiers` (전월실적 구간)
- `limit_pools` (한도 묶음)
- `options` (택1 선택형 혜택)
- `global_benefit_exclusions`, `stacking`
- `reward_units` (참고값. 계산은 `reward_program` 표 기준)

신한 Point Plan+ 예시(일부 생략)

```json
{
  "prev_month_spend": {"applies": true, "basis": "전월 1일~말일 일시불+할부",
                       "excluded": ["CASH_ADVANCE", "CARD_LOAN", "TAX", "APT_FEE"]},
  "tiers": [{"id": "T0", "min": 0, "max": 400000},
            {"id": "T1", "min": 400000, "max": 800000},
            {"id": "T2", "min": 800000, "max": 1200000},
            {"id": "T3", "min": 1200000, "max": null}],
  "limit_pools": [{"id": "DAILY", "period": "MONTH", "unit": "MYSHINHAN_P",
                   "cap_by_tier": {"T1": 10000, "T2": 30000, "T3": 50000},
                   "cap_by_month": {"5": {"T1": 20000, "T2": 40000, "T3": 60000}}}],
  "options": [],
  "global_benefit_exclusions": ["INTEREST_FREE_INSTALLMENT", "POINT_PAID_PORTION"],
  "stacking": {"mode": "ADDITIVE"}
}
```

같은 카드의 행 값 예: version_no 1, schema_version '0.3', doc_title '신한카드 Point Plan+ 상품안내장', review_no '제2024-C1a-07648호', review_date 2024-07-01, launch_date 2024-06-20, service_guarantee_years 3, student_only false, annual_fee_domestic 30000, annual_fee_overseas 33000, status 'DRAFT'

## (12/6 추가) 이용액 합계 기준 혜택: card_benefit.rule의 calc.basis

`PREV_MONTH_SPEND`를 업종 코드에서 빼고, "얼마를 기준으로 계산하나"를 `card_benefit.rule` 안의 `calc.basis`로 표현한다. 테이블 구조는 그대로이고, `benefit_target`에는 실제 대상 범위(보통 `ALL_DOMESTIC`)를 넣는다.

| calc.basis | 뜻 | 해당 카드(50장 중) |
|---|---|---|
| `PER_TX` (기본값) | 거래 한 건마다 계산 | 대부분 |
| `CURRENT_MONTH_TOTAL` | 이번 달 이용액 합계로 계산 | 신한 처음(당월 목표 대비), BC 바로 에어마스터(당월 100만원당) |
| `PREV_MONTH_TOTAL` | 전월 이용 실적 합계로 계산 | 신한 Discount Plan+(전월 구간별 정액) |

예시 1. BC 바로 에어마스터 "월 이용 100만원당 200마일"

```json
{"calc": {"method": "PER_UNIT_AMOUNT", "amount": 200, "per_amount": 1000000,
          "basis": "CURRENT_MONTH_TOTAL"}}
```

예시 2. 전월 실적 구간별 정액 (금액은 설명용, 실제 값은 설명서에서 확인)

```json
{"calc": {"method": "FIXED_PER_PERIOD", "basis": "PREV_MONTH_TOTAL",
          "amount_by_tier": {"T1": 5000, "T2": 10000, "T3": 15000}},
 "required_tiers": ["T1", "T2", "T3"]}
```
