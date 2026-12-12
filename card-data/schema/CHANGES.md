# 카드 JSON 스키마 v0.4 변경 내용 (12/6 확정)

> 출처: 노션 "자료 조사" 페이지의 "스키마 v0.4 변경안 (12/6): 이용액 합계 기준 혜택" 절을 옮김 (12/9 기준).
> `card_benefit.schema.v0.4.json`은 v0.3 스키마에 아래 세 가지만 적용해 만든 파일이다.

## 바뀐 것 (v0.3 → v0.4)
1. `$defs.category` enum에서 `PREV_MONTH_SPEND`를 뺌. 공통 업종 코드(`category` 테이블)에도 넣지 않음.
2. `benefit.calc.basis` enum을 `PER_TX` / `CURRENT_MONTH_TOTAL` / `PREV_MONTH_TOTAL`로 바꿈. v0.2의 `MONTHLY_TOTAL`은 `CURRENT_MONTH_TOTAL`로 이름만 바뀜(기본값은 그대로 `PER_TX`).
3. `schema_version` enum에 `0.4` 추가.

## 바꾼 이유
- `PREV_MONTH_SPEND`는 "어느 업종에서 썼나"가 아니라 "얼마를 썼나"를 뜻하는 기준값이라 업종 코드와 성격이 다름. 업종 코드 사이에 있으면 프로필 업종 입력이나 `category_map`에서 업종처럼 잘못 쓰일 수 있음.
- 이용액 합계 기준 혜택은 전월·이번 달 기준이 섞여 있어 계산 방법 쪽(`calc.basis`)에 두는 것이 자연스러움.
- 50장 중 "전월실적 금액의 n%" 혜택은 0장. 이용액 합계 기준 혜택은 3장뿐.

## 해당 카드 3장 (50장 중)
| 카드 | 혜택 | calc.basis |
|---|---|---|
| 신한 Discount Plan+ | 전월 150만원 이상 3천원, 180만원 이상 5천원 캐시백 (구간별 정액) | `PREV_MONTH_TOTAL` |
| 신한 처음 | 이번 달 이용액이 월초에 정한 목표 ±5만원이면 5,000P | `CURRENT_MONTH_TOTAL` |
| BC 바로 에어마스터 | 이번 달 이용액 100만원당 200마일 | `CURRENT_MONTH_TOTAL` |

대상 범위(`targets`)는 실제 업종 범위로 쓴다. 보통 `ALL_DOMESTIC`이고, DB에서는 `benefit_target`에 그대로 들어간다.

## 예시: 신한 Discount Plan+ Monthly 리워드
```json
// v0.3
{"calc": {"method": "FIXED_PER_PERIOD", "amount_by_tier": {"T4": 3000, "T5": 5000}},
 "targets": [{"category": "PREV_MONTH_SPEND", "merchants": [], "channel": "ANY"}],
 "required_tiers": ["T4", "T5"]}

// v0.4
{"calc": {"method": "FIXED_PER_PERIOD", "basis": "PREV_MONTH_TOTAL",
          "amount_by_tier": {"T4": 3000, "T5": 5000}},
 "targets": [{"category": "ALL_DOMESTIC", "merchants": [], "channel": "ANY"}],
 "required_tiers": ["T4", "T5"]}
```

## 예시: BC 바로 에어마스터 "월 이용 100만원당 200마일"
```json
{"calc": {"method": "PER_UNIT_AMOUNT", "amount": 200, "per_amount": 1000000,
          "basis": "CURRENT_MONTH_TOTAL"}}
```

## 12/8~12/9 결정으로 남은 일 (D4·I3)
- **`is_airline` 필드 추가:** 카드 단위 boolean. → 12/12 `card_benefit.schema.v0.4.1.json`으로 반영(아래 "v0.4.1" 절). (이전: v0.4 스키마에 없어 D4에서 추가할 예정이었음) 기준: 항공사 제휴 카드로 소개되거나 기본 적립이 항공 마일리지뿐이면 `true`, 포인트·마일 선택형은 `false`. 정답지 13장 중에서는 `samsung-mileage-platinum-skypass`만 `true`.
- **환산값:** 12/10에 모든 포인트·마일리지를 1원으로 정했다(`SKYPASS` 포함, 12/8의 15원에서 변경). DB seed(`db/seed_common_code.sql`)가 기준이고, 카드 JSON의 `reward_units[].krw_value`는 참고값이다.
- **정답지 고치기:** 신한 Discount Plan+(`PREV_MONTH_SPEND` 사용)와 신한 처음(`ALL`로 표현)을 위 형식으로 고친다. 에어마스터는 정답지에 없으니 추출할 때 이 형식으로 쓴다. → 12/12 반영(아래 "v0.4.1" 절).
- **포인트 단위 표기:** 정답지의 `unit` 코드(`MYSHINHAN_P`, `SKYPASS_MILE` 등)는 DB의 `reward_program_code`와 다르다. 연결은 `reward_units[].program`으로 하며, 적재기(I5)는 `program` 값을 `reward_program_code`로 넣는다.

## 12/12 추가: `annual_fee[].total` 0 이상
- `card_benefit.schema.v0.4.json`의 `annual_fee.items.total`에 `minimum: 0`을 넣었다(`schema_version`은 그대로 0.4).
- 이유: 설계 13장 21번(연회비 미확인 카드는 적재하지 않음)을 DB CHECK(`CK_card_version_annual_fee_detail`)보다 앞선 추출·검수 단계에서 카드·값 단위로 걸러내기 위함. 음수 연회비는 DB에서도 막히지만, 검수할 때 바로 어느 카드의 어느 브랜드 값이 틀렸는지 보이게 한다.
- 정답지 13장은 모두 이 조건을 통과한다(전체 v0.4 검증 결과는 이전과 같음).

## 12/12 추가: 중복 규칙·한도 근거가 없는 혜택의 추출·검수 규칙 (설계 13장 27번)
- 스키마 형식은 바꾸지 않았다(`schema_version` 0.4 그대로). `stacking.mode`, 혜택의 `limit_pools`, `evaluability`에 아래 규칙을 `description`으로만 적었다.
  - 중복 규칙에 설명서 근거가 없으면 `MAX_ONLY`, `stacking.raw_text`에 "명시 없음, 보수적 가정"
  - 혜택의 `limit_pools: []`(빈 배열 = 걸린 한도 없음)는 설명서에서 무제한을 확인했을 때만 쓰고 `raw_text`에 근거를 남긴다. 구간별로만 무제한이면 풀의 `cap_by_tier` 값을 `null`로 둔다(기존 표기)
  - 한도를 판단할 근거가 없으면 숫자를 지어내지 말고 그 혜택만 `evaluability: NOT_CALCULABLE`, `raw_text`에 "한도 명시 없음, 판단 근거 없음"
- 추출(I3) 프롬프트: 한도 문구를 못 찾으면 빈 배열 대신 `NOT_CALCULABLE`. 검수(I4) 검증: `raw_text`에 무제한 근거가 없는 빈 `limit_pools`, 비어 있는 `stacking.raw_text`에 경고.
- 정답지 반영(12/12): 신한 Mr.Life·현대 ZERO Edition3 `stacking.mode` `ADDITIVE` → `MAX_ONLY`, 우리 위비트래블 체크 `stacking.raw_text` 보완(모드는 이미 `MAX_ONLY`), 삼성 taptap O `SOCIAL_1`·`TRENDY_1` `raw_text`에 같은 패키지 문구의 "적립은 전월실적·한도 무관" 추가. 각 카드 `review.notes`에 이력을 남겼다. 참고용 계산기 결과는 변하지 않았다.
- **PDF 확인 대기(12/12 Linus 결정: 확인 전까지 값 유지):** `raw_text`에 무제한 근거가 없는데 `limit_pools`가 빈 혜택 4개. 신한 Mr.Life `INTAKE`(20%, 월 4회), 우리 위비트래블 `FEE_BRAND`·`FEE_SVC`(해외 수수료 면제), 현대 ZERO Up `PLUS`(10만 원 이상 1.6%). 설명서에서 무제한이 확인되면 `raw_text`에 근거를 덧붙이고, 근거가 없으면 `NOT_CALCULABLE`로 바꾼다. 정액·횟수 제한이 적힌 혜택(삼성 taptap O `MOVIE`, 신한 Discount Plan+ `AP_GROCERY`)과 이미 `NOT_CALCULABLE`인 KB 노리2 `LOUNGE`는 금액 상한이 횟수로 정해져 대상에서 뺐다.


## 12/12 추가: v0.4.1 (`is_airline` 필수)과 정답지 13장 변환
- `card_benefit.schema.v0.4.1.json` = v0.4 + 아래 세 가지. 나머지는 v0.4와 같다.
  1. 최상위 `is_airline`(boolean) 추가, `required`에 넣음. DB `card.is_airline`(기본값 없이 NOT NULL)으로 들어간다. 기준은 위 "`is_airline` 필드 추가" 항목.
  2. `schema_version` enum에 `0.4.1` 추가.
  3. `title`만 v0.4.1로 바꿈.
- v0.4.1 문서는 v0.4 스키마로는 검증에 실패한다(`is_airline`이 v0.4에 없어서). 앞으로 `card-data/cards/`와 정답지는 v0.4.1로 검증한다(`infra/setup.md` 4.2 CI).
- 정답지 13장 변환(설계 13장 34번): `answer-key/`를 고치고 같은 파일을 `card-data/cards/`에 올렸다. 두 폴더의 파일은 내용이 같다.
  - 모든 카드: `schema_version` `0.4.1`, `is_airline` 추가(`samsung-mileage-platinum-skypass`만 `true`), `review.status` `REVIEWED`, `review.reviewer` "김경찬"(정답지는 검수 완료로 봄, CI 적재 조건), `review.notes`에 이력 한 줄.
  - 신한 Discount Plan+ `MP_REWARD`: `targets` `PREV_MONTH_SPEND` → `ALL_DOMESTIC`, `calc.basis` `PREV_MONTH_TOTAL`(위 예시 그대로).
  - 신한 처음 `BONUS_PLAN`(계획소비 적립): `calc.basis` `CURRENT_MONTH_TOTAL`. 대상은 원문이 "이번 달 이용금액"이라 `ALL` 그대로 둠. `BONUS_INSTANT`(즉시결제 0.3%)는 금액 비율이라 기본값 `PER_TX` 그대로.
  - 오늘(12/12) 반영한 다른 결정(Mr.Life·ZERO Edition3 `MAX_ONLY`, 한도 근거 없는 4개 혜택 보류, `annual_fee[].total` 0 이상, `PHYSICAL_CARD` 없음, 결제수단 코드 = seed 20행)은 그대로다.
- 참고용 계산기(`tools/calc/scripts/calc.py`)는 `calc.basis`·`is_airline`·`schema_version`을 읽지 않아 고치지 않았다. 예시 프로필(`sample_profiles_v03.json`) 결과는 변환 전과 순위·금액이 같다.
