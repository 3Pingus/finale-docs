# 카드 추천 MVP 기획서 v0.1 → v0.2 변경 내역

> 2026-12-08. 12/7 검수 의견을 반영한 수정본의 변경 요약  
> 수정본: `plan/finale_card_recommendation_mvp_v0.2.md` / 원본: `plan/finale_card_recommendation_mvp_v0.1_original.md`

## 꼭 고쳐야 할 것 (3건)

| 검수 지적 | 반영 내용 | 위치 |
|:---|:---|:---|
| 계산 순서가 8.2·12장과 맞지 않음 (한도가 결제수단·중복보다 먼저) | 순서를 "기본 조건 → 실적 구간 결정 → 적용할 혜택 확정(결제수단·evaluability 판정 포함) → 금액 계산 → 중복·우선순위 정리 → 한도(혜택별 → 공유 → 카드 전체) → 환산 → 합산·정렬"로 재작성. 2장 흐름, 5.2·5.3 예시에 단계 번호 표시, 12장에 주의 문구 추가 | 2장, 5.1~5.4, 12장 |
| 상세 추천 대상 카드 규칙 없음 | "간편 상위 N장 ∪ (기본 + 최대 추가 혜택) 상한값이 N위 기본 혜택보다 큰 카드" 규칙 추가. 카드 D 예시로 제외 사례 설명. 최대 추가 혜택 계산 정의(비중 100% 가정, 같은 엔진으로 계산) 추가 | 6.1, 6.2, 9.3 |
| 실적 "확인 필요" 시 적용 구간 미정 | 확실히 충족하는(L 이하) 최고 구간으로 순위 계산, 확인 필요 구간은 "실적 충족 시 최대 혜택"으로 별도 표시하는 규칙 추가. 카드 X 예시 포함 | 3.7 (신설) |

## 결정이 먼저 필요한 것 (2건)

| 검수 지적 | 반영 내용 | 위치 |
|:---|:---|:---|
| A안 확정 필요 | 1.1에 "문서 전체가 A안 전제"임을 명시, 가장 먼저 결정할 항목으로 표시 | 1.1, 9.1 |
| 기본 정렬 기준·연회비 예외 | 권장안: 기본 정렬은 월평균 순혜택, 총 혜택순 전환 제공, 동점 처리 규칙. 연회비 예외 표(브랜드별 연회비, 첫해 면제·캐시백, 미확인) 추가 | 6.3, 6.4, 9.4 |

## 보완하면 좋은 것 (5건)

| 검수 지적 | 반영 내용 | 위치 |
|:---|:---|:---|
| 포인트·마일리지 환산 기준·출처 없음 | `reward_program.krw_value` 한 곳에서 관리, 포인트 1원 권장, 마일 기준값과 출처는 팀이 정하도록 표시. 현재 DDL 임시값 1.0이 마일을 낮게 잡는 문제 명시 | 7.5 (신설) |
| `USER_ACTION` 표시 방식 없음 | 순위 합계에서 제외하고 금액과 필요한 행동을 별도 줄로 표시 | 7.4 (신설) |
| 업종 목록과 `category` 일치 확인 | 화면 10개 업종과 C DDL v0.2 SPEND 코드 대응표 추가. 5개는 1:1, 5개(마트·교통·주유·차량·통신·구독·문화·여가)는 1:N이라 하위 업종 혜택 계산이 안 되는 문제 지적, SPEND 코드 단위 입력 권장 | 3.2 |
| 기타 0원·업종 미선택 처리 | 입력 검증 표 추가 (0원, 음수, 합계 초과, 업종 미선택 시 전체를 기타로 처리 등) | 3.4 (신설) |
| `profile_payment`와 ERD 불일치 | 현재 ERD 대비 표로 정리. `usage_status` 칼럼 추가(미입력 구분), 비중은 `profile_payment_share` 별도 테이블, `recommendation`에 `mode`·`sort_basis` 추가 제안. ERD 담당자 협의 표시 | 8.5 |

## 그 밖의 변경

- 문서 머리에 버전(v0.2)과 **[팀 확정 필요]** 표기 규칙 추가, 13장에 팀 확정 필요 항목 12개를 권장안·결정 시한과 함께 모음
- 10장에 "1차 구현 전 선결정 항목" 5개 추가, 1차·2차 구현 목록을 새 규칙에 맞게 갱신
- 8.1에 엔진 입력(결제 건수, 정렬 기준, 결제수단 3상태)과 출력 값 목록 추가
- 8.3 스키마 기준을 v0.4(`calc.basis`)로 갱신
- 4.2 상세 추천 순서에 대상 카드 선정 단계와 "간편결제 사용 안 함" 선택지 추가
- 기존 3.4·3.5 번호가 3.5·3.6으로 밀림
- 비회원 추천은 "고려 가능"에서 "지원"으로 변경 (12/5 ERD 확정 사항: owner_token 기준 저장)

## 바꾸지 않은 것

- 간편 → 상세 전환 구조, 엔진 단일화, 미확인 혜택 미합산 원칙, 결제수단 조건별 계산 정책(4.3), 후순위 조건 목록(8.4)은 원본 그대로 유지

## v0.2.1 (12/8 팀 결정 반영)

- 1번 월평균 소비액의 의미: A안 확정 → 1.1, 9.1, 10장, 11장 문구를 확정으로 바꿈
- 2번 실적 "확인 필요" 시 적용 구간: 권장 규칙 그대로 확정 → 3.7 제목과 "확정 규칙"으로 표기
- 3번 정렬 기준: 월평균 순혜택 단일 정렬로 확정, 총 혜택순 전환 기능은 뺌 → 6.4(전환 제외 이유 추가), 9.4, 5.1 9단계, 7.1(총 혜택과 순혜택 함께 표시), 8.1 입력에서 정렬 기준 삭제, 8.5에서 `sort_basis` 칼럼 제안 삭제
- 13장 표에 "상태" 열 추가 (1~3번 12/8 확정, 나머지 미정). 6.3 연회비 예외 처리(4번)는 아직 미정으로 둠

## v0.2.2 (12/8 팀 결정 반영)

- 4번 연회비 예외 처리: 최대 연회비 기준으로 확정 → 6.3에 이유 추가, 브랜드별 연회비가 다르면 가장 높은 연회비로 계산하고 낮은 선택지는 카드 상세에 표시. 해외 혜택용 별도 연회비 예외는 삭제. 프로모션은 계산에서 빼고 배지로만 표시(기존과 같음). 9.4, 10장, 13장 4번 갱신

## v0.2.3 (12/8 팀 결정 반영)

- 연회비 프로모션(첫해 면제, 연회비 캐시백): 배지 표시도 하지 않고 MVP 범위에서 제외 → 6.3 표, 13장 4번 갱신, 10장 향후 확장에 추가

## v0.2.4 (12/8 팀 결정 반영)

- 5번 포인트·마일리지 환산: 모든 포인트와 항공 외 마일리지는 1원, 항공 마일리지는 1마일 15원으로 확정 → 7.5 재작성. C DDL seed의 `SKYPASS` 1.0 → 15.0 수정 필요(I2)
- 결과 화면을 일반 카드 / 항공 카드 탭으로 분리, 두 그룹은 따로 순위 → 7.6 신설, 2장·5.1·7.1·9.3(N 기준 탭별) 갱신
- 항공 카드 구분은 카드 단위, 상품설명서로 판단(추출 때 채우고 검수 때 확인) → 8.5에 `card.is_airline` 칼럼 추가 제안
- 포인트·마일리지 합산 여부는 추천 조건 입력에서 빼고 결과 화면 토글로 이동, 토글은 일반 카드 탭에만(항공 탭은 항상 합산) → 2장, 8.1, 8.5(`include_reward` 의미 재검토), 10장, 11장, 13장 5번 갱신

## v0.2.5 (12/8)

- `card.is_airline` 칼럼 추가 확정 → 8.5 표시. 검토 중 발견: `recommendation_item`의 `UNIQUE (recommendation_id, rank_order)`가 탭별 순위와 충돌 → `is_airline` 추가 후 UNIQUE 변경 제안을 8.5에 추가

## v0.2.6 (12/8 팀 결정 반영)

- 탭·토글별 순위 저장 방식: `recommendation_item.list_type`(GENERAL_WITH_REWARD / GENERAL_CASH_ONLY / AIRLINE) 추가, UNIQUE `(recommendation_id, list_type, rank_order)`로 확정 → 8.5, 7.6 갱신. 순위 번호 구간(1~10/11~20/21~30) 방식과 `recommendation_item.is_airline` 제안은 채택하지 않음

## v0.2.7 (12/8 전체 재검수)

12/8 결정 사항이 문서 전체에 일관되게 들어갔는지 다시 읽고 어긋난 곳을 고침.

- 순혜택 정렬이 덜 반영된 곳: 2장 결과 제공, 6.1 정렬 문장(예시는 연회비 0원 가정이라고 명시), 6.2·9.3 기준값 T("기본 혜택" → "기본 순혜택"), 11장
- `list_type`과 어긋난 곳: 7.5 "토글은 화면에서 순위만 다시 매긴다" → 미리 저장한 목록을 고름, 5.1 7·9단계를 세 목록 기준으로, 8.1에 세 목록 순위 반환 추가, 9.3·7.6 상세 추천 대상 기준을 "탭별"에서 "세 목록별 + 합집합"으로
- 빠져 있던 곳: 8.3 JSON 스키마에 `is_airline` 필드 추가 필요 명시, `annual_fee`는 최댓값 사용 명시, 7.3 상세 결과에도 탭·토글 적용, 10장 1차 구현에 `list_type` 저장과 `is_airline`·`SKYPASS` seed 작업 추가
- 오래된 문구: 8.5 머리말("확정된 것이 아니다"), 9장 머리말("모두 확정 전")을 확정/미정 구분으로 고침. `include_reward`는 `list_type`으로 대체되어 삭제 검토로 바꾸고 13장 10번에 추가
- 12장에 주의사항 2개 추가: 경계 카드의 항공 분류 기준, 항공 탭 빈 화면

## v0.2.8 (12/8 팀 결정 반영)

- 6번 화면 업종 단위: SPEND 코드 단위 입력, 화면은 묶음 제목으로 정리 확정 → 3.2, 10장, 13장
- 7번 입력 금액 상한: 월 1억 원 확정 → 3.4, 13장
- 8번 `USER_ACTION`: MVP 범위 밖, 계산·표시 모두 하지 않음(데이터의 evaluability 값은 유지) → 7.4 재작성, 2장·5.1·7.1·8.1·8.3에서 관련 문구 정리, 10장 향후 확장, 13장

## v0.2.9 (12/8 팀 결정 반영)

- 10번 확정: `profile_payment.usage_status` 추가(행 없음 = 미입력), `profile_payment_share` 별도 테이블, `recommendation.mode` 추가, `include_reward` 삭제 → 8.5, 10장, 13장. `mode`·`include_reward`는 1차 구현 전, `profile_payment` 관련은 2차 구현 전 반영

## v0.2.10 (12/8 재확인)

- 본문에는 미정으로 남아 있지만 13장 표에 빠져 있던 항목 4개를 추가(13~16번): `recommendation_item` 금액 저장 방식, 경계 카드의 항공 분류 기준, 화면 업종 묶음의 GROUP 코드 여부, `card.is_airline` 기본값
- 13장 제목을 "팀 결정 항목 요약"으로 바꾸고, 확정 여부는 13장 "상태" 열을 기준으로 한다고 머리말에 명시

## v0.2.11 (12/9 팀 결정 반영)

- 13번 `recommendation_item` 금액 칼럼 확정 → 8.5에 칼럼 표 추가, 5.1·8.1 문구 정리
  - `point_benefit`·`mileage_benefit`을 `reward_benefit`(원화 환산 합계)으로 통합
  - `total_benefit`을 `result_benefit`(목록 기준 월 최종 혜택)으로 이름 변경
  - `annual_fee_applied` 추가, `net_benefit`은 PostgreSQL 생성 칼럼(역정규화 위험 없이 DB가 계산)
- 남은 세부 사항은 13-1번(시나리오 값 JSONB 저장, 연회비 ÷ 12 반올림 방식)으로 분리

## v0.2.12 (12/9)

- 연회비 ÷ 12 반올림은 `round`로 확정 → 6.3, 8.5, 13장(13-1 확정, 시나리오 값 저장 위치는 13-2로 분리)

## v0.2.13 (12/9, 팀이 판단을 위임한 4건)

- 13-2 시나리오 값 저장: 새 JSONB 칼럼 `display_summary`(max_additional, tier_upside, prev_month 3개 키만) → 8.5
- 14 경계 카드 분류: 항공사 제휴 카드 또는 기본 적립이 항공 마일리지뿐이면 항공 카드, 선택형은 일반 카드(포인트 기준) → 7.6, 12장
- 15 화면 업종 묶음: MVP에서는 프론트 구성값으로만 두고 `category` GROUP 코드는 추가하지 않음 → 3.2
- 16 `card.is_airline`: 기본값 없이 NOT NULL → 8.5

## v0.2.14 (12/9 팀 결정 반영, D6)

- 17번 DB 세부 3건 확정 → 8.5에 "DB 세부 3건" 추가, 혜택 테이블 행 갱신, 13장에 17번 추가
  - `benefit_payment_method.condition_type`: INCLUDE / EXCLUDE CHECK
  - 대리키 ID는 bigint IDENTITY로 통일(문자열 card_id, profile UUID, 공통 코드 PK는 예외)
  - `card_benefit` CHECK: 허용값, kind·unit_type 짝, KRW ↔ reward_program_code, rule 객체, 빈 문자열 금지
- 확정된 ERD 변경 전체를 `erd/finale_mvp_pg16_full_v2.sql`(원본 유지)에 반영하고 PG16에서 검증, 공통 코드 seed는 `erd/C_common_code_ddl_v0.3.sql`(SKYPASS 15.0)

## v0.2.15 (12/10 팀 결정)

- 7번 입력 금액 상한: 1억 원 초과 시 "재확인 요청" → "입력 오류(진행 불가)"로 변경. 프론트에서 막고 서버도 400 오류 → 3.4, 13장
  - 이유: 재확인으로 잡으려던 오타는 대부분 1억 아래에서 생기고, 월 1억 초과 사용자는 서비스 대상이 아니며, "확인함" 상태를 프론트·API가 따로 다룰 필요가 없어짐

## v0.2.16 (12/10 팀 결정)

- 5번 환산값 변경: 항공 마일리지도 1마일 = 1원으로, 모든 포인트·마일리지 1:1 일괄(이전: 항공 마일 15원) → 7.5, 8.5, 10장, 13장
- 공통 코드 seed `erd/C_common_code_ddl_v0.4.sql`(SKYPASS 1.0) 추가. v0.3(15.0)은 이력으로 남김
- 일반/항공 탭 분리와 항공 탭 항상 합산은 그대로. 항공 카드는 항공 카드끼리만 비교하므로 환산값이 바뀌어도 일반 카드 순위에는 영향 없음

## v0.2.17 (12/10 팀 결정)

- 7번 입력 금액 상한을 DB에서도 막음: `profile.month_spend`·`profile_spend.pay_amount`에 1억 원 이하 CHECK(`CK_profile_month_spend_max`, `CK_profile_spend_amount_max`) → 3.4, 8.5, 13장. `erd/finale_mvp_pg16_full_v2.sql`에 추가하고 PG16에서 검증(1억은 통과, 1억 1원은 거부)
- 이유: 프론트·서버 400 검증을 거치지 않은 적재·이관에도 같은 규칙이 걸리도록, `card_benefit` CHECK처럼 DB를 마지막 방어선으로 둠

## v0.2.18 (12/12 팀 결정)

- 18번 추천 조건 저장 위치: 와이어프레임 ①-3의 추천 조건(신용/체크/전체, 연회비 조건, 기타 필터)을 저장할 칼럼이 어느 테이블에도 없었음 → `recommendation`에 `card_type`(CREDIT/CHECK/ALL, 기본 ALL), `no_annual_fee_only`(boolean, 기본 false), `extra_filters`(JSONB 객체, 기본 `{}`) 추가 → 2장, 3.8(신설), 8.1, 8.5, 10장, 13장
  - 이유: `profile`은 재사용하는 사람 정보이고 조건은 요청마다 바뀜. 결과(`recommendation_item`)가 그 조건으로 걸러지므로 같은 행에 있어야 재현 가능. `mode`와 같은 성격. 조건 재사용·프리셋 요구가 없어 별도 조건 테이블은 두지 않음
  - `db/schema.sql`에 칼럼·COMMENT·CHECK(`CK_recommendation_card_type`, `CK_recommendation_extra_filters`) 추가, PG16에서 검증(기본값 ALL/false/{}, `DEBIT`·`[]`·NULL 거부, 17테이블 유지)
- 19번 연회비 조건: "상관없음 / 1만 / 3만 / 5만 원" 선택지 → "연회비 없는 카드만" 온오프 토글(MVP 최소 범위). 필터이며 정렬 기준이 아님 → 2장, 3.8, 5.1, 12장, 13장
  - "연회비 0원"은 6.3의 적용 연회비(브랜드별 최댓값) 기준, 연회비 미확인 카드는 토글을 켜면 제외(v0.2.20에서 미확인 카드는 적재하지 않기로 바뀜). 일부 브랜드만 무료인 카드가 빠지는 한계는 MVP 범위 밖으로 두기로 함(12/12 팀 결정)
- (같은 날) `profile_spend.pay_amount`는 건당 금액이 아니라 업종별 월 소비액이라는 점을 8.5 표에 적고, `db/schema.sql`의 `pay_amount`·`pay_count`·`profile.month_spend` 주석을 정리(이전 주석: "결제건수당 금액", "n -> 금액 고려 x"). 스키마 구조 변경은 없음

## v0.2.19 (12/12 팀 결정)

- 20번 업종별 결제 건수: 필수 입력, 0이나 빈칸은 입력 오류 → 3.4, 8.5, 13장. `db/schema.sql`에서 `profile_spend.pay_count`의 DEFAULT 0을 지우고(NOT NULL 유지) `CK_profile_spend_count_min` (pay_count >= 1) 추가, PG16에서 검증(1 통과, 0·NULL·생략 거부)
  - 이유: 건당 평균 결제액(`pay_amount` ÷ `pay_count`)으로 건당 조건을 계산하므로 0이면 계산이 안 되고, 기본값 0이 있으면 건수를 빠뜨린 INSERT가 조용히 들어감
- 같은 날 `pay_amount`도 DEFAULT 0을 지우고 `CK_profile_spend_amount_min` (pay_amount >= 1) 추가. 3.4의 "금액 0원 업종은 선택 해제" 규칙을 DB에서도 지키도록 함 → 3.4, 8.5, 13장 20번

## v0.2.20 (12/12 팀 결정)

- 21번 연회비 미확인 카드: 카드 정보를 적재할 때 연회비가 확인되지 않은(null) 카드는 DB에 넣지 않음 → 3.8, 6.3, 8.5, 13장. 이전에는 "연회비 확인 필요" 표시 후 순혜택 정렬 맨 아래였음
  - `db/schema.sql`: `CK_card_version_annual_fee_detail`(비어 있지 않은 배열, 모든 항목 `total`이 0 이상 숫자), `CK_card_version_annual_fee_nonneg` 추가, 연회비 칼럼 주석 추가. `annual_fee_domestic`·`overseas`의 NULL은 "그 브랜드 없음"이라 NOT NULL로 바꾸지 않음. PG16 검증(정상 배열 통과, `[]`·`total` null·`total` 빠짐·음수·객체 거부)
  - 적재기(I5)도 같은 규칙으로 거부. 카드 JSON 스키마 v0.4는 이미 `annual_fee` 최소 1개·`total` 정수 필수라 스키마 변경 없음 → 같은 날 전수 검사 뒤 Linus 결정으로 `total`에 `minimum: 0` 추가(아래 "v0.2.21 보완")
  - 3.8의 "연회비 미확인 카드는 토글을 켜면 제외"는 생길 수 없는 경우가 되어 정리함

## v0.2.21 (12/12 팀 결정)

- 22번 추천 조건 기타 필터: 2차 개발로 연기, 1차 화면(①-3)에서 뺌 → 2장, 3.8, 8.1, 8.5, 10장, 13장 18·22번
  - `db/schema.sql`에서 `recommendation.extra_filters` 칼럼·COMMENT·`CK_recommendation_extra_filters` CHECK 삭제(머리말에 이력 남김). PG16 재검증
  - 이유: 값이 정해지지 않은 필터의 자리만 1차에 두면 쓰지 않는 칼럼이 생김. 2차에서 필터가 정해지면 그때 칼럼을 추가
  - v0.2.18의 "칼럼 3개 추가"는 이제 `card_type`·`no_annual_fee_only` 2개

### v0.2.21 보완 (12/12 전수 검사, 결정 변경 없음)

- 20번(결제 건수 필수)이 입력 흐름 설명에 빠져 있던 곳을 맞춤: 2장 2단계, 3.3(건수 입력 문단 추가), 10장 1차 구현 목록, 11장 결론
- 13장 19번에 "일부 브랜드만 무료인 카드가 빠지는 한계는 MVP 범위 밖"(3.8과 노션 사본에 이미 있음)을 함께 적음
- 총정리 11장 참고 문서의 설계 문서 버전을 v0.2.21로 고침(이전: v0.2.20)
- (같은 날 Linus 결정) 21번 보강: 카드 JSON 스키마 v0.4의 `annual_fee[].total`에 `minimum: 0` 추가. DB CHECK와 별개로 추출·검수(I3·I4) 단계에서 카드·값 단위로 먼저 걸러내기 위함 → 6.3, 13장 21번, 총정리 5.6, `db/card_version_mapping.md`, `card-data/schema/CHANGES.md`. 정답지 13장 모두 `annual_fee` 검증 통과(v0.4 전체 검증 결과는 이전과 같음: `shinhan-discount-plan-plus` 1장만 `PREV_MONTH_SPEND`로 실패)

## v0.2.22 (12/12 팀 결정)

- 23번 "카드사 자체 앱" 결제수단: 코드는 카드사별로 따로 두고(`KB_PAY`, `SOL_PAY`, `WON_PAY`, `HANA_PAY`, `PAYBOOK`, `HYUNDAI_PAY`, `SAMSUNG_CARD_APP`) 화면에서만 묶음 → 4.2, 13장, 총정리 5.4
  - 화면 묶음은 `payment_method`에서 `kind = SIMPLE_PAY`이고 `issuer_code`가 있는 행으로 만든다. 카드 혜택 조건과 프로필 입력은 카드사별 코드로 저장
  - 이유: 확장성. 카드사·앱 페이가 늘어도 seed 행만 추가하면 되고, 정답지의 결제수단 조건도 이미 카드사별 코드(`KB_PAY`, `SOL_PAY`, `WON_PAY`, `PAYBOOK`)를 씀
  - 같은 날 `db/seed_common_code.sql` v0.5에서 빠져 있던 `payment_method` INSERT를 복원함(코드 값 변경 없음)

## v0.2.23 (12/12 팀 결정)

- 24번 실물카드 결제수단 코드: `PHYSICAL_CARD`를 없애고 "간편결제 사용 안 함"은 `profile_payment.usage_status = NOT_USED`로 통일 → 4.2, 13장, 총정리 5.4
  - `db/seed_common_code.sql` v0.5에서 `PHYSICAL_CARD` 행을 뺌(20행). `db/schema.sql`의 `CK_payment_method_kind`에서 `PHYSICAL` 허용값과 칼럼 주석을 고침. PG16 재검증
  - 이유: 카드 JSON 스키마·정답지·`benefit_payment_method` 어디에도 쓰이지 않는 프로필 전용 코드였고, 거의 모든 사용자가 실물카드를 써서 USED는 정보가 없음. 실물카드와 간편결제를 동시에 USED로 둘 수 있어 이 코드만으로는 "간편결제 안 씀"을 나타낼 수도 없었음
  - 실물카드 전용 혜택은 `exclude: [ANY_SIMPLE_PAY]`로 표현. 계산 엔진은 exclude의 `ANY_SIMPLE_PAY`도 간편결제 전체로 풀어야 함(참고용 `tools/calc`는 아직 include만 처리). 업종별 간편결제 전체 비중을 받는 방법은 I10에서 정함

## v0.2.24 (12/12 팀 결정)

- 25번 전월실적 구간별 판정 표시: `display_summary.prev_month`를 `{status, applied_tier, tiers[{min, status}]}`로 바꾸고 `upside_tier`를 뺌 → 3.7 5번, 7.1, 8.5, 13장, 총정리 5.2·8.2, `db/schema.sql` 칼럼 주석
  - 문제 제기: 상태가 카드당 하나라 구간이 여럿인 카드(정답지 13장 중 10장)를 표현하지 못함. 신한카드 처음(30만/50만/100만)에서 L = 45만·L+U = 105만이면 50만 원 구간도 확인 필요인데 `upside_tier`는 100만 원만 남김. 충족·미충족이 섞일 때 카드 `status`를 정하는 규칙도 없었음
  - 판정만 넣고 구간별 금액은 넣지 않음. 3.7 계산 규칙(미충족 구간은 계산 안 함, 확인 필요 구간은 가장 높은 구간만 `tier_upside`로)은 그대로. 비교한 다른 안: 확인 필요 구간마다 금액까지 저장(3.7 3번을 바꿔야 함), 판정 근거 금액 범위 `[L, L+U]`만 저장(판정 로직이 화면에도 생기고 12/9 "L·U 저장 안 함"과 충돌)
  - 카드 요약 `status`: 확인 필요 구간이 하나라도 있으면 UNCERTAIN, 아니면 적용 구간이 있으면 MET, 없으면 NOT_MET. 실적 조건 없는 기본 구간(`min` 1 이하)은 `tiers`·`applied_tier`에서 뺌. 전월실적 무관 카드는 `prev_month` null
  - DDL은 칼럼 주석만 바뀜(`CK_recommendation_item_display_summary`는 JSON 객체 검사 그대로, 내부 형식은 엔진·서버가 맞춤)

## v0.2.25 (12/12 팀 결정)

- 26번 최대 추가 혜택 세부 규칙 → 5.1 8단계, 6.1, 8.5, 12장, 13장, 총정리 5.4·8.2·9.5 I6
  - 업종마다 한도까지 적용한 금액이 가장 큰 결제수단 하나만 100%로 가정한다. 여러 결제수단 혜택을 모두 100%로 두면 같은 소비를 두 결제수단으로 동시에 결제한 셈이 되어 부풀려짐. 혜택률만 비교하면 한도가 아주 작은 결제수단이 뽑힐 수 있어 한도 적용 후 금액으로 비교
  - 1차(간편)는 결제수단 정보가 없어 모든 결제수단 혜택이 후보, 2차(상세)는 `NOT_USED` 결제수단을 뺌. `NOT_CALCULABLE` 혜택은 넣지 않음
  - `display_summary.max_additional`은 12/9 형태 그대로 1원 이상 금액 또는 `null`(없음). 객체(`{status, amount}` 등)나 별도 상태 키로 바꾸지 않음. 27번으로 "확인 불가"가 생기지 않아 상태가 "없음"·"있음" 둘뿐이기 때문
  - 비교한 다른 안: 카드 전체에서 가장 큰 결제수단 혜택 하나만 반영(업종마다 다른 결제수단을 쓰는 경우를 놓침), `maxAdditionalStatus`(NONE/AVAILABLE/UNKNOWN) 키 추가(27번 B안으로 UNKNOWN이 없어져 필요 없음)
- 27번 중복 규칙·한도 근거가 없는 혜택 → 5.1 3·5단계, 6.1, 8.3(추출·검수 규칙 표 신설), 12장, 13장, 총정리 5.1·5.3·7장·9.5 I3·I4
  - 추천 계산 때가 아니라 카드 검수(I4) 때 처리(B안). 중복 규칙 근거 없음 → `MAX_ONLY` + `raw_text` "명시 없음, 보수적 가정". 무제한을 설명서에서 확인했을 때만 `limit_pools: []`. 한도 근거 없음 → 그 혜택만 `evaluability: NOT_CALCULABLE`(한도 숫자를 지어내지 않음, 카드는 적재)
  - 추출(I3)은 한도 문구를 못 찾으면 `NOT_CALCULABLE`로 내고, 검수 검증은 근거 없는 빈 `limit_pools`에 경고. 기본값을 "모름" 쪽에 두어 실수해도 과소평가로 끝나게 함
  - 추천 API 미적용 이유 코드는 기존 `NOT_CALCULABLE`을 쓰고 `LIMIT_UNKNOWN`은 만들지 않음. 스키마·API 형식 변경 없음(카드 JSON 스키마 v0.4는 `description`만 보강)
  - 비교한 다른 안(A): 빈칸이 있어도 승인하고 엔진이 `LIMIT_UNKNOWN` 이유로 내보냄. 이유 코드와 엔진 분기가 늘고 근거 없는 데이터가 DB에 남아 B로 정함
  - 5.1 5단계의 "중복 규칙을 확인할 수 없으면 확정 금액에 넣지 않는다"와 6.1의 "확인 불가로 표시"는 이력으로 남기고 고침
- 정답지·계산기 후속 (같은 날)
  - 정답지: 신한 Mr.Life·현대 ZERO Edition3 `stacking.mode` `ADDITIVE` → `MAX_ONLY`, 우리 위비트래블 체크 `stacking.raw_text` 보완, 삼성 taptap O `SOCIAL_1`·`TRENDY_1` `raw_text`에 무제한 근거 추가. 세 카드 모두 같은 소비에 겹치는 혜택이 없어 계산 결과는 같음
  - `tools/calc/scripts/calc.py`: `NOT_CALCULABLE` 혜택을 금액에서 뺌(이전: `FIXED_PER_PERIOD`만 뺌), `stacking.mode`가 없을 때 기본값 `MAX_ONLY`(이전: `ADDITIVE`). 예시 프로필 2개 결과가 이전과 같음을 확인. 계산기는 간편/상세 모드와 최대 추가 혜택을 구현하지 않아 26번은 엔진(I6)에서 구현
  - `raw_text`에 무제한 근거가 없는 빈 `limit_pools` 혜택 4개(Mr.Life `INTAKE`, 위비트래블 `FEE_BRAND`·`FEE_SVC`, ZERO Up `PLUS`)는 Linus 결정으로 PDF 확인 전까지 값 유지(`card-data/schema/CHANGES.md`)

### v0.2.25 보완 (12/12 전수 검사 2차, 결정 변경 없음)

- 총정리: 6.2 표시 항목에 구간별 판정(25번) 추가, 7장·9.5 I6의 정답지·계산기 위치를 저장소 경로로(이전: 인수인계 zip), 9.2 2단계·D2~D5 일정을 노션 일정 DB와 같게 12/12까지로(12/12 Linus 조정, 이전 ~12/11)
- 설계 8.5 머리 문단에 seed v0.5(결제수단 20행 복원) 추가
- `db/schema.sql` 머리말의 seed 파일 이름을 저장소 경로로(이전 문구는 주석으로 남김). 스키마 구조 변경 없음, PG16 재실행 확인
- `db/card_version_mapping.md`: 12/5 시안이라 기준 스키마와 다른 칼럼(`status`/`review_status`, `student_only` NULL 허용 여부, reviewer CHECK, 문자열 타입)을 머리에 적고 `db/schema.sql`이 기준임을 명시
- `tools/calc/scripts/calc.py`: 연회비를 브랜드별 최솟값으로 빼던 것을 최댓값으로(6.3, 12/8 확정). 예시 프로필 2개 순위는 같고, 브랜드별 연회비가 다른 4장의 월 연회비만 바뀜(신한 처음·Mr.Life 1,250 → 1,500원, Point Plan+ 2,500 → 2,750원, 스카이패스 3,917 → 4,083원)

## v0.2.26 (12/12 팀 결정, 전수 검사 2차 질문 3건)

- 28번 `tier_upside` = 총액 → 3.7 3번·예시, 5.1 8단계, 8.5, 9.3, 13장, 총정리 5.2·8.2, `db/schema.sql` 칼럼 주석
  - 가장 높은 확인 필요 구간을 적용했을 때의 카드 월 총 혜택(구간과 무관한 혜택 포함, 연회비 빼기 전, 최대 추가 혜택 미포함, 그 행 `list_type` 기준). 추가분은 `tier_upside - result_benefit`
  - 같은 `display_summary` 안의 `max_additional`은 추가분이라 두 키의 기준이 다름을 8.5에 적음. 9.3 상한값의 "실적 충족 시 추가분"은 `tier_upside` − 기본 혜택으로 풀어 씀
  - 이전: 3.7 예시(카드 X)는 혜택이 하나뿐이라 총액과 추가분을 구분할 수 없었고, 9.3만 "추가분"이라 적혀 있었음
- 29번 `card_version.student_only` `boolean NOT NULL DEFAULT false` → `db/schema.sql`, 8.5, 총정리 8.3, `db/card_version_mapping.md` 머리 메모
  - 논의는 됐으나 기준 스키마에 반영이 빠져 있던 것(전수 검사 2차에서 발견). 카드 JSON 스키마 `eligibility.student_only` 기본값 false, B 묶음 시안과 맞춤
- 30번 `profile.month_spend` 1 이상 CHECK(`CK_profile_month_spend`, 이전 0 이상) → `db/schema.sql`, 3.4, 8.5, 총정리 4.3·8.3
  - 3.4 "월 소비액 0원이면 진행 불가"와 DB 제약을 맞춤
- PG16 재실행: 스키마·seed 실행 OK, `month_spend` 0 거부·1 통과, `student_only` 생략 시 false·NULL 거부 확인

## v0.2.27 (12/12 팀 결정, 비회원 데이터 보관 90일)

- 31번 비회원 데이터 보관 90일 → 8.6(신설), 1장, 13장, 총정리 2·8.5(신설)·9.2 D2·I7·9.5 D2·I7, `db/schema.sql`
  - 팀이 정한 "비회원 데이터 90일 보관"이 저장소에 빠져 있었음(API 명세 대조 중 팀원 지적). 기준은 마지막 사용일(사용할 때마다 연장), 생성일 아님
  - `profile.last_used_at timestamptz NOT NULL DEFAULT now()` 추가, 파기 조회용 부분 인덱스 `IX_profile_last_used_guest (last_used_at) WHERE member_id IS NULL`
  - "사용" = owner_token으로 프로필을 읽거나 쓰는 요청. `last_used_at`은 하루 한 번까지만 갱신. 쿠키 만료 90일, 같은 요청 때 연장(총정리 9.5 D2의 "쿠키 만료 기간은 D2에서 정함(미정)"을 정리)
  - 파기: 백엔드 스케줄러 매일 03:00(KST), 비회원 프로필만. 회원 프로필 보관 기간은 로그인 기능 때 정함
  - 연쇄 삭제: profile 하위 FK 5개가 이미 모두 ON DELETE CASCADE라 변경 없음
- PG16 재실행: 스키마·seed 실행 OK, `last_used_at` 생략 시 now() 채움, 90일 지난 비회원 프로필 삭제 시 `profile_spend`·`profile_payment`·`profile_payment_share`·`recommendation`·`recommendation_item` 행 함께 삭제, 89일 지난 비회원·200일 지난 회원 프로필과 카드 행은 남음, 삭제 쿼리가 `IX_profile_last_used_guest` 사용, 하루 1회 갱신 쿼리가 두 번째 호출에서 0행

## v0.2.28 (12/12 Linus 결정, 31번 세부 변경)

- 31번 "사용" 기준 → 8.6, 13장, 총정리 8.5·9.2 D2·9.5 D2·I7, `db/schema.sql` 주석
  - 조회만 해도 사용으로 봄: 유효한 `owner_token` 쿠키가 붙은 모든 요청(카드 목록·상세, 공통 코드 조회 포함)
  - 갱신 단위를 프로필 하나에서 그 토큰의 프로필 전부로(`WHERE owner_token = ?`), 하루 1회 갱신은 유지
  - 이전(v0.2.27): 프로필을 읽거나 쓰는 요청만, 카드·공통 코드 조회는 제외
- 31번 파기 실행 방식 → 8.6, 13장, 총정리 8.5·9.2 I1·I7·P1·9.5 D5·I1·I7·P1, `db/schema.sql` 인덱스 주석
  - 백엔드 스케줄러(`@Scheduled`, I7) → 인프라 cron(정윤상). 인프라 담당이 개발 단계부터 CI/CD 되는 개발 서버를 만들 예정이라 그쪽에서 운영
  - cron 구성 시 지킬 것: 파기 전용 DB 계정(`profile` SELECT·DELETE만), 접속 정보는 `.pgpass`/시크릿 저장소, UTC 서버면 `0 18 * * *`, 지운 행 수 로그·실패 알림, 개발·운영 서버 각각
- 적용 대상(비회원만)은 그대로
- PG16 확인: 파기 전용 계정(`profile` SELECT·DELETE만)으로 DELETE 시 하위 테이블 연쇄 삭제 성공, 토큰 단위 하루 1회 갱신으로 91일 지난 같은 토큰 프로필이 살아나고 다른 토큰의 95일 프로필만 삭제

## v0.2.29 (12/12 Linus 결정, D5 인프라 구성 확정)

- 32번 인프라 구성(D5) → 8.6, 13장, 총정리 머리말·1장·8.5·9.2 D5·T3·P1·9.5 D5·I1·T3·P1·10.2·인수인계 파일 목록, README 폴더 표·위치표
  - PR 14로 들어온 `infra/setup.md`(v1.7)·`infra/list.md`·`infra/architecture.drawio.png`를 기준으로 확정. 인프라 기획은 인프라 담당이 정한다(12/12 Linus)
  - 총정리 9.5 "D5에서 정할 것 (미정)"을 확정 내용으로 바꿈: Flyway, RDS PG16 1대·DB 2개, EC2 `t3.small` 3대, GitHub Actions(OIDC)·ECR·SSM Run Command, S3 + CloudFront, SSM Parameter Store, 도메인 구매 안 함, Alloy·Prometheus·Loki·Grafana + CloudWatch, Discord 알림
  - 31번 파기 cron: 실행 위치를 앱 EC2(dev·prod) 호스트 cron으로, 접속 정보를 SSM Parameter Store로 구체화(이전: `.pgpass`나 D5에서 정하는 시크릿 저장소). 로그는 Loki, 실패 알림은 Discord `#finale-alerts`
  - P1 "도메인" → 구매 안 함(CloudFront 기본 주소)
- 기존 기획과 맞물려 팀 확인이 필요한 항목(카드 검수·적재 경로 등)은 이 버전에서 고치지 않음
- 같은 PR에서 `infra/setup.md` v1.8·`infra/list.md`를 README 규칙에 맞춤(브랜치 접두어 4개, API 명세 `api/`, `tools/extract/`), README 위치표에 `tools/extract/`

## v0.2.30 (12/12 Linus 결정, 카드 검수·적재 경로)

- 33번 카드 검수·적재 경로 → 8.3(문단 신설), 13장, 총정리 9.2 I9·9.3·9.5 D2·I4·I5·I9, `infra/setup.md` 4.8·8장, `db/card_version_mapping.md` 머리 메모
  - 인프라 문서(PR 14) 방식 채택: 검수는 `finale-docs` PR(`card-data/cards/` 머지 = 승인), 적재는 배포 때 적재기가 `cards.ref` 시점 파일을 반영
  - DRAFT는 저장소·DB에 넣지 않음 → `card_version`은 모두 REVIEWED, `extracted_json`은 MVP에서 비워 둠(스키마는 그대로). LLM 정확도는 정답지 13장으로만 측정
  - 관리용 카드 적재·검수 API(D2 ⑥)와 관리용 검수 화면(I9) 삭제. D2 "관리용 API 접근 제어 방법"도 정할 것에서 뺌
  - 이전: DB 안에서 DRAFT → REVIEWED로 검수하는 구조(관리용 API·I9 선택)가 열려 있었음
- `card_version.source_hash` 칼럼과 "`current_version_id` NULL이면 추천 제외" 규칙(`infra/setup.md` 4.8 ①②)은 아직 정하지 않음

## v0.2.31 (12/12 Linus 결정, 카드 버전 판단·빠진 카드 처리)

- 34번 → 5.1 1단계, 8.3 검수·적재 문단, 13장, 총정리 8.3·9.5 I5·I6, `db/schema.sql`, `infra/setup.md` 4.8 ①②·8장
  - `card_version.source_hash text NULL` + `CK_card_version_source_hash`(NULL 또는 64자리 소문자 16진수). 적재기가 가장 최근 `version_no` 행과 비교해 같으면 건너뛰고 다르면 새 버전. 수동 적재 행만 NULL
  - `card.current_version_id` NULL = 추천 대상·카드 목록 제외(칼럼 추가 없음, 주석만). `card-data/cards/`에서 빠진 카드는 지우지 않고 NULL. 다시 들어와 최근 버전과 같으면 `current_version_id`만 되돌림
  - `extracted_json` 주석: MVP에서 비워 둠(33번)
  - 정답지 13장(12/12 Linus 결정): I3에서 v0.4.1로 고친 뒤 `card-data/cards/`에도 같은 파일 이름으로 올림(적재기 첫 실행 전). `answer-key/`는 정확도 측정 기준으로 유지, 정답지를 고치면 `cards/`도 같은 PR에서 고침 → 설계 8.3·13장 34번, 총정리 9.4 대응 1·9.5 I3·I5, `infra/setup.md` 4.8
  - 기존 규칙과 대조: 카드 종류·연회비 토글·발급 자격 필터(5.1 1단계)는 현재 버전 기준 그대로, 연회비 미확인 적재 거부(21번)는 적재기 전체 롤백과 함께 동작, REVIEWED만 가리키는 규칙과 맞음, 저장된 추천 결과는 버전 ID로 유지, 90일 파기는 카드 쪽을 건드리지 않음, 참고용 계산기는 DB를 쓰지 않아 영향 없음
  - 이전: `infra/setup.md` 4.8 ①② 제안, "I5 때 강석경과 정함"
- PG16 확인: 스키마·seed 실행 OK(17테이블), 해시 64자리 소문자 통과·짧은 값·대문자 거부·NULL 허용, `current_version_id`를 NULL로 바꿔도 그 버전을 가리키는 `recommendation_item` 유지, 비회원 90일 파기 후에도 `card_version` 유지

## v0.2.32 (12/12 Linus 결정, 만 14세 미만 입력)

- 35번 → 3.4 입력 검증 표(행 추가), 13장, 총정리 4.1·4.3·9.5 D3
  - 나이 1~13이면 입력 오류: 프론트 검증 + 서버 400 `VALIDATION_FAILED`("만 14세 이상만 이용할 수 있어요"), 저장 안 함. 나이 0(미입력)은 허용, 입력 화면에 "만 14세 이상" 안내(D3)
  - 근거: 개인정보 보호법 제22조의2 제1항. MVP에 법정대리인 동의 절차가 없어 받지 않음
  - DB CHECK(`CK_profile_age` 0 이상)는 그대로. 서버 검증이 1차 방어선이고 미입력(0)은 DB로도 걸러지지 않음. 필요하면 별도 PR로 `profile_age = 0 OR profile_age >= 14`
  - 출처: D2 API 명세 초안(강석경, PR 15) 열린 질문 15번
  - 이전: 나이 하한 없음
