# 핀알래 MVP API 명세 (D2) 초안

Dec 9, 2026 · @KSK

## 개요와 공통 규칙

MVP API는 엔드포인트 17개(사용자용 11개, 관리용 4개, 2차용 자리 2개)로 기획 총정리 9.5의 D2 범위 ①\~⑥을 모두 덮는다. 이 중 관리용 4개는 MVP에서 보류(12/12 결정)라 1차에 실제로 구현하는 것은 사용자용 11개와 501을 돌려주는 2차 자리 2개다. 기획서에는 API 정의가 없어서 이 문서는 `3Pingus/finale-docs` 저장소(12/12 기준, PR 11번까지)의 `plan/summary.md`(기획 총정리), `plan/design.md`(설계 문서 v0.2.28), `db/schema.sql`, `db/seed_common_code.sql`(seed v0.5), `card-data/answer-key`(정답지 13장)를 근거로 새로 잡은 초안이다.

| 구분 | 메서드 | 경로 | 용도 |
| :-- | :-- | :-- | :-- |
| 공통 코드 | GET | `/api/v1/codes` | 입력 화면용 업종·카드사·결제수단·포인트 종류 |
| 프로필 | POST | `/api/v1/profiles` | 프로필·소비 정보 저장 |
| 프로필 | GET | `/api/v1/profiles` | 내 프로필 목록 (저장한 프로필 화면) |
| 프로필 | GET | `/api/v1/profiles/{profileId}` | 프로필 하나 조회 |
| 프로필 | PUT | `/api/v1/profiles/{profileId}` | 프로필·소비 정보 수정 (전체 교체) |
| 프로필 | DELETE | `/api/v1/profiles/{profileId}` | 프로필과 그 추천 결과 삭제 |
| 추천 | POST | `/api/v1/recommendations` | 간편 추천 실행, 세 목록 계산·저장 |
| 추천 | GET | `/api/v1/recommendations/{recommendationId}` | 저장된 세 목록 조회 |
| 추천 | GET | `/api/v1/recommendations/{recommendationId}/cards/{cardId}` | 추천 안 카드 하나의 계산 근거 |
| 카드 | GET | `/api/v1/cards` | 카드 목록 |
| 카드 | GET | `/api/v1/cards/{cardId}` | 카드 상세 (현재 버전) |
| 관리 | POST | `/api/v1/admin/cards/import` | (MVP 보류) 카드 JSON 적재 (DRAFT 버전 생성) |
| 관리 | GET | `/api/v1/admin/card-versions` | (MVP 보류) 검수 대기 목록 |
| 관리 | GET | `/api/v1/admin/card-versions/{versionId}` | (MVP 보류) 버전 상세 (추출 원본 포함) |
| 관리 | POST | `/api/v1/admin/card-versions/{versionId}/review` | (MVP 보류) 검수 완료 처리 |
| 2차 자리 | GET | `/api/v1/recommendations/{recommendationId}/detailed-questions` | 상세 추천 질문 목록 (지금은 501) |
| 2차 자리 | POST | `/api/v1/recommendations/{recommendationId}/detailed` | 상세 추천 재계산 (지금은 501) |

쿠키 발급용 엔드포인트는 따로 없고, 서버 필터가 처리한다(아래 owner\_token).

### 공통 형식

- 베이스 경로는 `/api/v1`, 요청 본문(POST)과 응답 본문 모두 `application/json; charset=UTF-8`이다.
- JSON 필드 이름은 camelCase로 쓴다. DB의 snake\_case 칼럼과 `display_summary` 안의 키도 응답에서는 camelCase로 바꾼다(`max_additional` → `maxAdditional`).
- 금액은 모두 원 단위 정수(JSON number, Java `long`)이고, "월" 값은 한 달 기준이다. 소수는 환산 비율(`krwValue`)에만 쓴다.
- 시각은 ISO-8601 오프셋 포함 문자열이다(예: `2026-12-12T14:03:00+09:00`).
- 코드 값(업종, 카드 종류, 목록 종류 등)은 DB와 같은 대문자 문자열을 그대로 쓴다.

### owner\_token 쿠키

- 이름은 `finale_owner`, 값은 서버가 만드는 UUID v4다.
- 서버 필터가 모든 `/api/v1/**` 요청에서 쿠키를 확인하고, 없거나 형식이 틀리면 새로 발급해 `Set-Cookie`로 내려 준다. 프론트엔드는 발급 API를 따로 부르지 않는다.
- 속성: `HttpOnly; Secure; SameSite=Lax; Path=/; Max-Age=7776000`(90일, 12/12 결정). 로컬 개발에서만 `Secure`를 끈다.
- 쿠키가 붙은 요청(조회만 하는 카드 목록·상세, 공통 코드 포함)이 올 때마다 만료를 90일로 다시 늘린다(슬라이딩 만료). 같은 요청에서 그 `owner_token`의 프로필 전부의 `profile.last_used_at`도 갱신해, 쿠키와 서버 데이터의 보관 기간을 같게 맞춘다(설계 8.6, 아래 "데이터 보관과 자동 파기"). 두 갱신 모두 마지막 갱신 후 하루가 지났을 때만 하면 된다.
- 프로필·추천은 `owner_token`이 같은 것만 보인다. 다른 사람 것이면 403이 아니라 404를 돌려줘 존재 여부를 알리지 않는다.
- 프론트엔드와 API를 같은 출처(리버스 프록시로 `/api` 전달)에 두는 것을 전제로 한다. 출처(origin)가 갈리면 CORS `allowCredentials`와 프론트의 `credentials: 'include'`가 필요하고, 사이트(등록 도메인)까지 다르면 `SameSite=None`도 필요하다. 로컬 개발은 프론트 개발 서버의 프록시로 `/api`를 넘겨 같은 출처로 맞춘다.
- **데이터 보관과 자동 파기 (12/12 결정):** 서버에 저장한 프로필·추천은 **마지막 이용일로부터 90일** 동안 보관한다.
  - 기준은 사용자(쿠키 하나 = `owner_token` 하나) 단위다. 한 쿠키에 딸린 프로필과 그 추천 결과는 한 묶음으로 함께 연장되고 함께 파기된다. 예: 1일에 프로필 A, 20일에 B를 저장하고 50일에 A만 열어 봐도 A·B 모두 50일 기준으로 연장된다.
  - 스키마: `profile.last_used_at timestamptz NOT NULL DEFAULT now()`와 파기용 부분 인덱스 `IX_profile_last_used_guest`(`member_id IS NULL`인 행만)가 `db/schema.sql`에 반영돼 있다(설계 v0.2.27, 13장 31번). `created_time`은 저장 시각(응답의 `createdAt`, 목록 최신순 정렬)으로 그대로 둔다.
  - 갱신(백엔드 I7 몫): 쿠키가 붙은 모든 요청에서 `UPDATE profile SET last_used_at = now() WHERE owner_token = ? AND last_used_at < now() - interval '1 day'`를 실행한다. 하루 한 번까지만 쓰기가 일어나므로 실제 보관 기간은 90\~91일이다(설계 8.6).
  - 파기(인프라 몫, 백엔드 API 아님): 인프라 cron이 매일 03:00(KST)에 `DELETE FROM profile WHERE member_id IS NULL AND last_used_at < now() - interval '90 days'`를 실행한다. 회원 프로필(`member_id`가 있는 행)은 대상이 아니다. FK `ON DELETE CASCADE`로 `profile_spend`, `profile_payment`, `profile_payment_share`, `recommendation`, `recommendation_item`이 함께 지워진다. 파기 전용 DB 계정, 접속 정보 보관, 로그는 설계 8.6을 따른다. 쿠키는 브라우저가 먼저 지우므로 최대 하루 차이는 문제되지 않는다.
  - 즉시 삭제: 사용자는 `DELETE /api/v1/profiles/{profileId}`로 언제든 프로필 하나를 바로 지울 수 있다.
  - 개인정보 처리방침에는 "마지막 이용일로부터 90일 경과 후 자동 파기, 삭제 버튼으로 즉시 파기"로 적는다.

## 오류 응답

모든 오류는 HTTP 상태 코드와 아래 JSON 하나로 돌려준다. 프론트엔드는 `code`로 분기하고 `message`는 화면에 그대로 보여 줄 수 있는 한국어 문장으로 쓴다.

```json
{
  "code": "SPEND_SUM_EXCEEDED",
  "message": "업종별 소비액 합계가 월 소비액보다 50,000원 많습니다.",
  "fieldErrors": [
    { "field": "spends", "reason": "SUM_EXCEEDED", "message": "초과 금액 50,000원"}
  ],
  "details": { "excessAmount": 50000 },
  "traceId": "7f3c9a1e2b4d"
}
```

- `fieldErrors`는 입력 검증 오류에만 있고(그 밖의 오류에서는 키 자체가 빠진다), `field`는 요청 본문 경로다(예: `spends[2].amount`).
- `details`는 코드별 추가 값이고 없으면 빠진다.
- `traceId`는 로그 추적용으로, T3 모니터링의 요청 ID와 같은 값을 쓴다.

| HTTP | code | 언제 |
| :-- | :-- | :-- |
| 400 | `VALIDATION_FAILED` | 형식 오류, 필수값 누락, 음수, 없는 코드 값, 월 소비액이나 업종 금액이 1억 원 초과(메시지 "월 1억 원 이하로 입력해 주세요"), 금액이 있는 업종의 결제 건수가 0(메시지 "결제 건수를 1건 이상 입력해 주세요"), 나이가 1\~13(메시지 "만 14세 이상만 이용할 수 있어요") |
| 400 | `SPEND_SUM_EXCEEDED` | 업종 합계가 월 소비액 초과. `details.excessAmount` 포함 |
| 401 | `ADMIN_UNAUTHORIZED` | 관리용 API에 키가 없거나 틀림 (관리용 API, MVP 보류) |
| 404 | `PROFILE_NOT_FOUND` | 없는 프로필이거나 다른 사람의 프로필 |
| 404 | `RECOMMENDATION_NOT_FOUND` | 없는 추천이거나 다른 사람의 추천 |
| 404 | `CARD_NOT_FOUND` | 없는 카드이거나 검수 완료 버전이 없는 카드 |
| 409 | `VERSION_ALREADY_REVIEWED` | 이미 검수 완료된 버전을 다시 검수 (관리용 API, MVP 보류) |
| 422 | `CARD_IMPORT_INVALID` | 적재할 카드 JSON이 스키마·참조 검사 실패. `details.errors` 목록 포함 (관리용 API, MVP 보류. 적재 스크립트도 같은 검사 결과를 쓴다) |
| 500 | `INTERNAL_ERROR` | 그 밖의 서버 오류 |
| 501 | `NOT_IMPLEMENTED` | 상세 추천(2차) 자리 API |

## 공통 코드 API

`GET /api/v1/codes`는 입력·결과 화면에 필요한 공통 코드 네 종류를 한 번에 돌려준다. 업종·카드사·결제수단은 `is_active = true`인 행만, `sort_order` 순으로 담는다. 포인트 종류(reward\_program)는 두 칼럼이 없어 전체를 코드 순으로 담는다.

- 응답 헤더: `Cache-Control: public, max-age=3600`, `ETag`. seed가 바뀔 때만 값이 바뀌므로 프론트에서 캐시해도 된다.
- `categories`는 사용자가 금액을 넣는 `kind = SPEND`만 담는다. GROUP은 추천 엔진이, EXCLUSION은 카드의 실적·혜택 제외 조건이 쓰므로 여기서 뺀다. 이 코드들이 화면에 나오는 카드 상세와 계산 근거(`appliedConditions`)는 응답에 이름(`nameKo`)을 함께 담는다(열린 질문 10번, 12/12 결정).
- 화면의 묶음 제목 10개(음식점, 교통 등)와 묶음별 업종 구성은 기획 총정리 4.2에 따라 프론트 상수로 두고, `GET /api/v1/codes`는 내려 주지 않는다. 프론트는 상수의 업종 코드로 `categories`에서 이름을 찾아 화면을 그린다.
- `paymentMethods`는 `show_in_profile = true`인 것만 담는다(seed v0.5 기준 19개. `ANY_SIMPLE_PAY` 묶음 코드는 빠진다). 1차에서는 쓰지 않고 2차 상세 추천 입력용이다.
- `rewardPrograms`는 결과 화면의 환산 가정 표시에 쓴다.

```json
{
  "categories": [
    { "code": "CAFE", "nameKo": "카페", "parentCode": "ALL_DOMESTIC", "sortOrder": 10 },
    { "code": "RESTAURANT", "nameKo": "음식점", "parentCode": "ALL_DOMESTIC", "sortOrder": 11 }
  ],
  "issuers": [
    { "code": "SHINHAN", "nameKo": "신한카드", "sortOrder": 1 }
  ],
  "paymentMethods": [
    { "code": "NAVER_PAY", "nameKo": "네이버페이", "kind": "SIMPLE_PAY", "issuerCode": null, "sortOrder": 12 }
  ],
  "rewardPrograms": [
    { "code": "SKYPASS", "nameKo": "대한항공 스카이패스 마일", "rewardType": "MILEAGE", "krwValue": 1.0, "basis": "MVP 1:1 일괄 (12/10 확정, 이전 15원)" }
  ]
}
```

예시 값은 `db/seed_common_code.sql`(seed v0.5) 그대로다. SPEND 코드는 seed에서 모두 `parent_code = ALL_DOMESTIC`이다. 12/10부터 모든 포인트·마일리지의 `krwValue`는 1.0이다(설계 문서 7.5).

## 프로필 API

프로필은 `POST`로 만들고 `PUT`으로 고친다. 수정은 일부 필드만 보내는 방식이 아니라, 입력 화면의 값 전체를 다시 보내 통째로 바꾸는 방식이다.

### POST /api/v1/profiles

요청:

```json
{
  "age": 27,
  "isStudent": false,
  "monthSpend": 600000,
  "spends": [
    { "categoryCode": "CAFE", "amount": 80000, "count": 16 },
    { "categoryCode": "PUBLIC_TRANSIT", "amount": 70000, "count": 44 },
    { "categoryCode": "RESTAURANT", "amount": 120000, "count": 12 },
    { "categoryCode": "TELECOM_MOBILE", "amount": 45000, "count": 1 }
  ]
}
```

| 필드 | 타입 | 필수 | 규칙 |
| :-- | :-- | :-- | :-- |
| `age` | int | 예 | 0 또는 14 이상. 0은 미입력으로 보고 나이 조건을 확인하지 않는다(DB 주석 기준). 1\~13이면 `VALIDATION_FAILED`(메시지 "만 14세 이상만 이용할 수 있어요", 열린 질문 15번) |
| `isStudent` | boolean | 예 |  |
| `monthSpend` | long | 예 | 1 이상 1억 원(100,000,000) 이하. 1억 원을 넘거나 0원·빈칸이면 `VALIDATION_FAILED`. DB에도 같은 CHECK(`CK_profile_month_spend` 1 이상, `CK_profile_month_spend_max` 1억 원 이하)가 있다 |
| `spends[].categoryCode` | string | 예 | 활성 SPEND 코드. 같은 코드가 두 번 오면 `VALIDATION_FAILED` |
| `spends[].amount` | long | 예 | 0 이상 1억 원 이하(DB CHECK `CK_profile_spend_amount_max`). 0이면 그 업종을 저장하지 않는다(선택 해제로 처리) |
| `spends[].count` | int | 예 | 1 이상(12/12 결정, 열린 질문 4번). 금액이 0보다 큰 업종은 건수도 반드시 1 이상이어야 하고, 0이거나 비어 있으면 `VALIDATION_FAILED`. 건당 조건 혜택의 평균 결제액 = `amount ÷ count`에 쓴다 |

- `spends` 합계가 `monthSpend`를 넘으면 `SPEND_SUM_EXCEEDED`를 돌려주고 초과액을 `details.excessAmount`에 담는다.
- `spends`가 비어 있어도 저장한다. 이때 전액이 기타 소비액이 된다.
- 기타 소비액(`otherSpend`)은 저장하지 않고 응답할 때 `monthSpend − spends 합계`로 계산한다.
- 서버가 `profileId`(UUID)와 `createdAt`을 만들고, 쿠키의 `owner_token`을 함께 저장한다.

응답 `201 Created`, `Location: /api/v1/profiles/{profileId}`:

```json
{
  "profileId": "3b6f0d0e-8f63-4c1e-9d0b-2f5d6a7c1e44",
  "age": 27,
  "isStudent": false,
  "monthSpend": 600000,
  "otherSpend": 285000,
  "spends": [
    { "categoryCode": "CAFE", "nameKo": "카페", "amount": 80000, "count": 16 },
    { "categoryCode": "PUBLIC_TRANSIT", "nameKo": "대중교통", "amount": 70000, "count": 44 },
    { "categoryCode": "RESTAURANT", "nameKo": "음식점", "amount": 120000, "count": 12 },
    { "categoryCode": "TELECOM_MOBILE", "nameKo": "이동통신 요금", "amount": 45000, "count": 1 }
  ],
  "createdAt": "2026-12-12T14:03:00+09:00",
  "latestRecommendationId": null
}
```

### GET /api/v1/profiles

내 `owner_token`의 프로필 목록을 최신순으로 돌려준다(저장한 프로필 화면). URL 쿼리 파라미터: `page`(0부터), `size`(기본 20, 최대 50). 예: `GET /api/v1/profiles?page=0&size=20`

```json
{
  "items": [
    { "profileId": "3b6f…", "monthSpend": 600000, "categoryCount": 2, "createdAt": "2026-12-12T14:03:00+09:00", "latestRecommendationId": 1024 }
  ],
  "page": 0, "size": 20, "totalCount": 1
}
```

### GET /api/v1/profiles/{profileId}

`POST` 응답과 같은 형태를 돌려준다. `latestRecommendationId`는 그 프로필로 만든 가장 최근 추천이고, 없으면 `null`이다.

### PUT /api/v1/profiles/{profileId}

요청 본문과 검증 규칙은 `POST`와 같다. 보낸 값으로 프로필을 통째로 바꾼다.

- `age`, `isStudent`, `monthSpend`를 새 값으로 바꾼다.
- `profile_spend`는 그 프로필의 기존 행을 모두 지우고 `spends`로 다시 넣는다. 요청에 없는 업종은 지워진다.
- `profileId`, `createdAt`, `owner_token`은 바뀌지 않는다.
- 그 프로필로 만든 기존 추천은 옛 소비 정보로 계산된 것이라 함께 지운다. 그래서 응답의 `latestRecommendationId`는 `null`이 되고, 프론트는 추천을 다시 요청한다(열린 질문 9번, 12/12 결정).
- **값이 같으면 아무것도 바꾸지 않는다 (12/12 결정):** 서버는 요청 값과 DB의 현재 값을 먼저 비교한다. 비교 대상은 `age`, `isStudent`, `monthSpend`, 그리고 `spends`(업종 코드로 정렬한 `categoryCode`·`amount`·`count` 목록, 금액 0인 업종은 뺀 뒤 비교). 모두 같으면 UPDATE·DELETE를 하지 않고 기존 추천도 지우지 않은 채 `200`과 현재 프로필을 돌려준다(`latestRecommendationId`도 그대로). 프론트가 실수로 `PUT`을 불러도 예전 추천이 지워지지 않게 하는 안전장치다.

응답 `200 OK`, 본문은 `POST` 응답과 같은 형태다. 남의 프로필이거나 없는 프로필이면 `404 PROFILE_NOT_FOUND`다.

**입력 수정 흐름 (결과 화면 → "입력 수정" → "추천받기")**

프론트는 "입력 수정"을 누를 때 `GET /profiles/{profileId}`(1·2번 화면)와 `GET /recommendations/{recommendationId}`의 `conditions`(3번 화면)로 폼을 채우고 원래 값을 보관한다. "추천받기" 때 1·2번 값이 달라졌는지 비교해 아래 둘 중 하나를 부른다. 프로필 id는 두 경우 모두 같으므로 id가 아니라 값을 비교한다.

| 경우 | 부르는 API | 프로필 | 예전 추천 | 새 추천 |
| :-- | :-- | :-- | :-- | :-- |
| 1·2번(나이·학생, 월 소비·업종)을 바꿈 | `PUT` → `POST /recommendations` | 내용 교체(id 그대로) | 삭제 | 생성 |
| 3번(추천 조건)만 바꿈 | `POST /recommendations`만 | 그대로 | 남음 | 생성 |

3번만 바꾼 경우 한 프로필에 추천이 여러 개 쌓이며, 화면은 `latestRecommendationId`가 가리키는 최신 추천을 보여 준다. 쌓인 추천은 프로필 삭제나 90일 자동 파기 때 함께 지워진다. 프론트가 값이 같은데 `PUT`을 불러도 위의 "값이 같으면 아무것도 바꾸지 않는다" 규칙 때문에 예전 추천은 지워지지 않는다.

### DELETE /api/v1/profiles/{profileId}

프로필을 지우고 204 No Content를 돌려준다. `profile_spend`, `profile_payment`, `profile_payment_share`, `recommendation`, 그리고 `recommendation`을 거쳐 `recommendation_item`이 FK `ON DELETE CASCADE`로 함께 지워진다(`db/schema.sql` 452\~460행). 서버는 `profile` 한 행만 DELETE하면 된다.

## 추천 API

추천 한 번 요청에 세 목록(`GENERAL_WITH_REWARD`, `GENERAL_CASH_ONLY`, `AIRLINE`)을 모두 계산해 저장하고, 응답에도 세 목록을 모두 담는다. 탭이나 합산 토글을 바꿀 때 프론트는 받은 목록을 바꿔 보여 줄 뿐 API를 다시 부르지 않는다.

### POST /api/v1/recommendations

요청:

```json
{
  "profileId": "3b6f0d0e-8f63-4c1e-9d0b-2f5d6a7c1e44",
  "conditions": {
    "cardType": "ALL",
    "annualFeeFreeOnly": false
  }
}
```

| 필드 | 타입 | 필수 | 규칙 |
| :-- | :-- | :-- | :-- |
| `profileId` | UUID | 예 | 내 `owner_token`의 프로필 |
| `conditions.cardType` | string | 예 | `CREDIT` / `CHECK` / `ALL` |
| `conditions.annualFeeFreeOnly` | boolean | 아니오 | 연회비 없는 카드만 보기(on/off). `true`면 계산에 쓰는 연회비(브랜드 중 최댓값)가 0원인 카드만 남긴다. 브랜드 하나라도 연회비가 있으면 빠진다. 없거나 `false`면 제한 없음. 금액 단위 상한은 받지 않는다(12/12 결정, 열린 질문 7번) |

처리 순서는 설계 문서 5.1과 같다. 대상 카드는 `card.current_version_id`가 가리키는 REVIEWED 버전뿐이다.

1. 후보 카드 거르기: 발급 자격(`card_version.min_age`는 NULL이면 나이 조건 없음, 프로필 나이 0이면 나이 조건 확인 안 함. `student_only`는 `NOT NULL DEFAULT false`라 `true`인 카드만 학생이 아니면 뺀다, 설계 13장 29번)과 요청의 `conditions`(`cardType`, `annualFeeFreeOnly`)에 맞지 않는 카드를 뺀다.
2. **엔진 계산:** 남은 카드로 세 목록을 만들고 순위를 매긴다.
3. 저장: `recommendation`(`mode = SIMPLE`, `recommendation_id`는 IDENTITY 자동 생성, 요청의 `conditions.cardType`은 `card_type`에, `conditions.annualFeeFreeOnly`는 `no_annual_fee_only`에 저장)과 `recommendation_item`을 한 트랜잭션으로 넣는다. 중간에 실패하면 둘 다 취소된다. `GET`으로 다시 열 때 응답의 `conditions`는 이 두 칼럼에서 만들므로, 예전 추천도 그때 고른 조건이 그대로 나온다. 입력 수정 화면에서 조건을 미리 채울 때는 그 프로필의 `latestRecommendationId` 추천에서 꺼낸다.

응답 `201 Created`, `Location: /api/v1/recommendations/{recommendationId}`:

```json
{
  "recommendationId": 1024,
  "profileId": "3b6f0d0e-8f63-4c1e-9d0b-2f5d6a7c1e44",
  "mode": "SIMPLE",
  "requestedAt": "2026-12-12T14:05:00+09:00",
  "conditions": { "cardType": "ALL", "annualFeeFreeOnly": false },
  "assumptions": {
    "singleCard": true,
    "sortBasis": "NET_BENEFIT",
    "rewardConversion": [
      { "programCode": "M_POINT", "nameKo": "현대카드 M포인트", "rewardType": "POINT", "krwValue": 1.0, "basis": "MVP 1:1 일괄" },
      { "programCode": "SKYPASS", "nameKo": "대한항공 스카이패스 마일", "rewardType": "MILEAGE", "krwValue": 1.0, "basis": "MVP 1:1 일괄 (12/10 확정, 이전 15원)" }
    ]
  },
  "lists": {
    "GENERAL_WITH_REWARD": [
      {
        "rank": 1,
        "card": { "cardId": "shinhan-mr-life", "name": "신한카드 Mr.Life", "issuerCode": "SHINHAN", "issuerName": "신한카드", "cardType": "CREDIT", "isAirline": false },
        "cardVersionId": 12,
        "krwBenefit": 3000,
        "rewardBenefit": 0,
        "resultBenefit": 3000,
        "annualFeeApplied": 18000,
        "monthlyAnnualFee": 1500,
        "netBenefit": 1500,
        "topCategories": ["TELECOM_MOBILE"],
        "displaySummary": {
          "maxAdditional": null,
          "tierUpside": 4500,
          "prevMonth": {
            "status": "UNCERTAIN",
            "appliedTier": 300000,
            "tiers": [
              { "minSpend": 300000, "status": "MET" },
              { "minSpend": 500000, "status": "UNCERTAIN" },
              { "minSpend": 1000000, "status": "NOT_MET" }
            ]
          }
        }
      }
    ],
    "GENERAL_CASH_ONLY": [],
    "AIRLINE": []
  }
}
```

- 숫자는 형식을 보여 주는 예시값이고, 실제 계산값이 아니다.
- `assumptions`는 결과 화면에 "이 결과는 이런 가정으로 계산했다"는 안내를 띄우는 데 쓴다(총정리 5.1·5.5, 설계 7.5가 이 표시를 요구). DB에 저장하지 않고 응답할 때 서버가 만든다.
  - `singleCard: true`: 추천 카드 한 장으로 월 소비를 모두 결제한다고 가정함(A안). 화면 문구 예: "월 소비를 이 카드 한 장으로 결제한다고 가정했어요"
  - `sortBasis: "NET_BENEFIT"`: 순위를 순혜택(혜택 − 월 연회비) 순으로 매김
  - `rewardConversion`: 포인트·마일리지를 원으로 바꾼 비율. `reward_program` 테이블을 읽어 채우며 `/codes`의 `rewardPrograms`와 내용이 같다. 화면 문구 예: "1포인트·1마일 = 1원으로 환산했어요"
  - 환산값은 응답할 때 새로 읽으므로, 나중에 `krw_value`를 바꾸면 옛 추천을 다시 열 때 계산 당시와 다른 값이 표시된다. MVP는 모두 1.0이라 문제없고, 값을 바꾸게 되면 계산 당시 값을 `recommendation`에 저장하는 칼럼을 추가한다.
- `resultBenefit`은 `GENERAL_CASH_ONLY`면 `krwBenefit`, 나머지 목록은 `krwBenefit + rewardBenefit`이다(DB CHECK와 같음).
- `monthlyAnnualFee = round(annualFeeApplied ÷ 12)`, `netBenefit = resultBenefit − monthlyAnnualFee`. `netBenefit`은 DB 생성 칼럼 값을 그대로 읽는다.
- 목록 안 정렬은 `netBenefit` 내림차순, 동점이면 기본 혜택이 큰 카드, 그다음 연회비가 낮은 카드 순이다. 서버가 `rank`를 매겨 보내므로 프론트는 다시 정렬하지 않는다.
- 조건에 맞는 카드는 개수 제한 없이 모두 담는다(최대 50장).
- `AIRLINE`이 빈 배열이면 프론트가 빈 탭 안내를 보여 준다. 체크카드 필터에서는 항상 비어 있다.
- `topCategories`는 그 카드의 `appliedConditions`에서 원화 환산 금액이 큰 업종 최대 3개다. DB에 따로 저장하지 않고 응답할 때 만든다.
- `displaySummary.prevMonth`(설계 8.5, 12/12 결정, 열린 질문 12번): 판정 값은 `MET`(예상 충족) / `UNCERTAIN`(확인 필요) / `NOT_MET`(예상 미충족)이다. `tiers`는 카드의 실적 구간마다 판정 하나씩, `minSpend` 오름차순이다. DB 키는 `min`이고 응답에서는 카드 상세의 `prevMonth.tiers[].minSpend`와 이름을 맞춰 `minSpend`로 내보낸다. 화면은 이 금액으로 카드 상세의 구간과 짝을 지어 구간별 혜택 내용을 붙인다. 구간별 혜택 금액은 넣지 않는다(금액은 가장 높은 확인 필요 구간의 `tierUpside` 하나뿐, 설계 3.7 그대로). 실적 조건이 없는 기본 구간(`minSpend` 1 이하, 예: Mr.Life의 1원 구간)은 넣지 않는다. `appliedTier`는 순위 계산에 쓴 구간(예상 충족 중 가장 높은 구간)의 금액, 없으면 `null`이다. 카드 요약 `status`는 결과 목록 배지용으로, `tiers`에 `UNCERTAIN`이 하나라도 있으면 `UNCERTAIN`, 없고 `appliedTier`가 있으면 `MET`, 둘 다 아니면 `NOT_MET`이다. 충족과 미충족이 섞이면 `MET`이고 상위 구간 미충족은 `tiers`로 보여 준다. 전월실적과 무관한 카드나 구간이 없는 카드는 `prevMonth`가 `null`이다. 이전의 `upsideTier`는 `tiers`로 알 수 있어 뺐다. `USER_ACTION` 혜택은 어떤 금액에도 넣지 않고 응답 어디에도 나오지 않는다.

  `displaySummary.maxAdditional`(최대 추가 혜택, 결제수단 조건): 숫자(1원 이상) 또는 `null`(없음)이다. 보류된 결제수단 혜택을 업종마다 가장 유리한 결제수단 하나만 100% 쓴다고 가정해 다시 계산한 값 − 기본 혜택이다(설계 6.1, 열린 질문 13번). 화면 문구 예: "결제수단에 따라 최대 ○원 추가".

  `displaySummary.tierUpside`(실적 충족 시 최대 혜택): 숫자 또는 `null`(확인 필요 구간 없음)이다. **추가분이 아니라 총액**이다(설계 3.7, 8.5, 13장 28번). 가장 높은 확인 필요 구간을 적용했을 때 그 카드의 월 총 혜택이고, 기준은 다음과 같다.
  - 구간과 무관한 혜택도 포함한다.
  - **연회비를 빼기 전** 금액이다. 그래서 `netBenefit`(순혜택)이 아니라 `resultBenefit`과 같은 기준이고, 둘을 비교하면 숫자가 맞지 않는다.
  - 최대 추가 혜택(`maxAdditional`)은 넣지 않는다.
  - **그 목록(`listType`) 기준**으로 계산한다. `GENERAL_CASH_ONLY`(원화만) 목록이면 원화 혜택만, 나머지 목록은 포인트·마일 환산액까지 더한다. 같은 카드라도 목록마다 값이 다를 수 있다.
  - 추가분이 필요하면 `tierUpside − resultBenefit`이다.

  예: 위 Mr.Life는 기본 혜택(`resultBenefit`) 3,000원, 50만 원 구간을 채우면 4,500원이므로 `tierUpside`는 4,500(추가분 1,500원)이다. 화면 문구 예: "전월 50만 원을 채우면 월 4,500원". 순혜택으로 보여 주려면 프론트가 `tierUpside − monthlyAnnualFee`로 계산한다.

### GET /api/v1/recommendations/{recommendationId}

저장된 추천을 `POST` 응답과 같은 형태로 돌려준다. 결과 화면 새로고침이나 저장한 프로필에서 다시 볼 때 쓴다. URL 쿼리 파라미터 `listType`(선택)을 주면 `lists`에 그 목록 하나만 담고, 없으면 세 목록을 모두 담는다. 예: `GET /api/v1/recommendations/1024?listType=AIRLINE`

### GET /api/v1/recommendations/{recommendationId}/cards/{cardId}

결과 화면에서 카드를 눌렀을 때, 이 사용자의 소비로 그 카드 혜택이 어떻게 계산됐는지(계산 근거)를 돌려준다.

- **URL 쿼리 파라미터 `listType`(기본 `GENERAL_WITH_REWARD`):** 같은 카드가 여러 목록에 들어가고 목록마다 계산 결과가 다르므로(예: 현대 M은 `GENERAL_WITH_REWARD`에서는 포인트 포함, `GENERAL_CASH_ONLY`에서는 원화 혜택만), 어느 목록의 결과인지 정한다. `recommendation_item`에서 `(recommendation_id, list_type, card_id)`로 한 행을 찾는다. 예: `GET /api/v1/recommendations/1024/cards/hyundai-m?listType=GENERAL_CASH_ONLY`
- **응답 형태:** `POST /api/v1/recommendations` 응답의 `lists.<목록>[]` 항목 하나(`rank`, `card`, `krwBenefit`, `rewardBenefit`, `resultBenefit`, `annualFeeApplied`, `monthlyAnnualFee`, `netBenefit`, `topCategories`, `displaySummary`)에 다음 두 필드를 더한 것이다.
  - `appliedConditions`: 적용된 혜택별 계산 근거(혜택 이름, 대상 업종, 적용 구간, 계산식, 걸린 한도와 깎인 금액). `recommendation_item.applied_conditions` JSONB에서 읽는다. 대상 업종 `categories`는 카드 상세와 같이 `{ "code", "nameKo" }` 목록이다(열린 질문 10번). `ALL_DOMESTIC`처럼 `/codes`에 없는 묶음 코드도 이름이 함께 온다.
  - `nonAppliedConditions`: 적용되지 않은 혜택과 그 이유(`reason` 코드, 조건 충족 시 금액). `recommendation_item.non_applied_conditions` JSONB에서 읽는다.
- **카드 자체 정보는 이 API에 없다:** 연회비 선택지, 실적 조건 원문, 전체 혜택 목록처럼 사용자와 상관없는 카드 정보는 `GET /api/v1/cards/{cardId}`가 준다. 카드 상세 화면은 두 API를 함께 불러 합쳐 그린다.

```json
{
  "rank": 1,
  "card": { "cardId": "shinhan-mr-life", "name": "신한카드 Mr.Life", "issuerCode": "SHINHAN", "issuerName": "신한카드", "cardType": "CREDIT", "isAirline": false },
  "cardVersionId": 12,
  "krwBenefit": 3000,
  "rewardBenefit": 0,
  "resultBenefit": 3000,
  "annualFeeApplied": 18000,
  "monthlyAnnualFee": 1500,
  "netBenefit": 1500,
  "topCategories": ["TELECOM_MOBILE"],
  "displaySummary": {
    "maxAdditional": null,
    "tierUpside": 4500,
    "prevMonth": {
      "status": "UNCERTAIN",
      "appliedTier": 300000,
      "tiers": [
        { "minSpend": 300000, "status": "MET" },
        { "minSpend": 500000, "status": "UNCERTAIN" },
        { "minSpend": 1000000, "status": "NOT_MET" }
      ]
    }
  },
  "appliedConditions": [
    {
      "benefitCode": "BILL",
      "label": "공과금 10% 할인",
      "kind": "DISCOUNT",
      "categories": [{ "code": "TELECOM_MOBILE", "nameKo": "이동통신 요금" }],
      "tier": "T1",
      "rawAmount": 4500,
      "rawUnit": "KRW",
      "krwAmount": 3000,
      "formula": "45,000원 × 10% = 4,500원",
      "limit": { "scope": "POOL", "poolId": "BILL", "amount": 3000, "unit": "KRW" },
      "cutAmount": 1500
    }
  ],
  "nonAppliedConditions": [
    { "benefitCode": "BILL", "label": "공과금 10% 할인 (T2 구간)", "reason": "TIER_UNCERTAIN", "potentialKrw": 4500 },
    { "benefitCode": "ALLDAY", "label": "편의점·병원/약국·세탁비 10% 할인", "reason": "NEEDS_TX_DETAIL", "potentialKrw": null },
    { "benefitCode": "INTAKE", "label": "인테이크몰 20% 할인", "reason": "NO_MATCHING_SPEND", "potentialKrw": null }
  ]
}
```

`appliedConditions`·`nonAppliedConditions`는 `recommendation_item`의 `applied_conditions`·`non_applied_conditions` JSONB에 바로 위 JSON 예시의 형태 그대로 저장한다(형태는 D2에서 정하기로 한 것의 제안). `appliedConditions[].limit`은 그 혜택에 걸린 한도로, **한도에 걸려 깎였든 아니든 항상 넣는다**(카드 상세 화면의 "한도" 칸에 모든 줄이 표시되므로). `scope`는 `BENEFIT`(혜택 자체 한도) / `POOL`(여러 혜택이 나눠 쓰는 공유 한도) / `CARD`(카드 전체 한도), `amount`는 한도액, `unit`은 한도 단위(`KRW` 또는 포인트·마일 코드)다. 한도가 없는 혜택은 `limit`이 `null`이다. `cutAmount`는 한도 때문에 깎인 금액이고, 깎이지 않았으면 0이다. 한도 이름(예: "교통 통합")은 내려 주지 않는다. `nonAppliedConditions[].reason` 값은 다음 표와 같다.

| reason | 뜻 | `potentialKrw` |
| :-- | :-- | :-- |
| `TIER_UNCERTAIN` | 실적 구간이 "확인 필요" | 충족 시 금액 |
| `TIER_NOT_MET` | 실적 구간이 "예상 미충족" | `null` (계산하지 않음) |
| `PAYMENT_METHOD_REQUIRED` | 결제수단 조건부 혜택(간편 추천) | 비중 100% 가정 금액 |
| `NO_MATCHING_SPEND` | 입력한 업종 중 대상이 없음 | `null` |
| `OVERLAP_EXCLUDED` | 중복·우선순위 정리에서 빠짐 | `null` |
| `NEEDS_TX_DETAIL` | 가맹점·거래 세부 정보가 있어야 계산 가능 | `null` |
| `NOT_CALCULABLE` | MVP에서 계산하지 않는 조건. 카드 데이터에 한도 근거가 없어 검수에서 `evaluability: NOT_CALCULABLE`로 둔 혜택도 이 이유로 나온다(열린 질문 14번) | `null` |

### 상세 추천 자리 (2차, I10)

아래 두 API는 경로만 정해 두고 1차에서는 `501 NOT_IMPLEMENTED`를 돌려준다. I10을 진행하면 이 자리에 붙인다.

- `GET /api/v1/recommendations/{recommendationId}/detailed-questions`: 상세 추천 대상 카드와, 그 카드 계산에 필요한 (업종, 결제수단) 질문 목록.
- `POST /api/v1/recommendations/{recommendationId}/detailed`: 결제수단 사용 여부(`USED` / `NOT_USED`, 빠지면 미입력)와 업종별 비중을 받아 `profile_payment`·`profile_payment_share`에 저장하고, mode `DETAILED`인 새 추천을 만들어 같은 형태로 돌려준다.

## 카드 API와 관리용 API

> **관리용 API는 MVP에서 전부 보류 (12/12 결정).** 아래 `/api/v1/admin/**` 네 개(카드 적재, 검수 대기 목록, 버전 상세, 검수 완료)와 관리용 API 접근 제어는 1차에 구현하지 않는다. 카드 적재(I5)는 같은 서버 검사를 거치는 실행 스크립트로 하고, 검수(I4)는 DB를 직접 조회하고 SQL로 승인한다. 아래 내용은 나중에 API로 만들 때를 위한 참고로 남긴다.

사용자용 카드 API는 검수가 끝난 카드(`card.current_version_id`가 `REVIEWED` 버전을 가리킴)만 보여 준다. 관리용 API는 적재와 검수용이고, I9 검수 화면을 만들지 않으면 SQL로 대신해도 된다.

### GET /api/v1/cards

URL 쿼리 파라미터: `issuerCode`, `cardType`(`CREDIT` / `CHECK`), `isAirline`(boolean). 모두 생략 가능하고, 결과는 카드사 `sort_order`, 카드명 순이다. 50장뿐이라 페이지를 나누지 않는다. 예: `GET /api/v1/cards?cardType=CHECK&isAirline=false`

```json
{
  "items": [
    { "cardId": "shinhan-mr-life", "name": "신한카드 Mr.Life", "issuerCode": "SHINHAN", "issuerName": "신한카드", "cardType": "CREDIT", "isAirline": false, "annualFeeMax": 18000 }
  ]
}
```

### GET /api/v1/cards/{cardId}

카드 상세 화면에 필요한 현재 버전의 정보를 돌려준다. `USER_ACTION` 혜택은 빼고, `rule` JSONB 원본은 내보내지 않는다.

```json
{
  "cardId": "shinhan-mr-life",
  "name": "신한카드 Mr.Life",
  "issuerCode": "SHINHAN",
  "cardType": "CREDIT",
  "isAirline": false,
  "versionId": 12,
  "annualFee": {
    "applied": 18000,
    "options": [
      { "brand": "S&", "overseas": true, "total": 15000 },
      { "brand": "VISA", "overseas": true, "total": 18000 }
    ]
  },
  "eligibility": { "minAge": null, "studentOnly": false, "note": null },
  "prevMonth": {
    "tiers": [
      { "tierId": "T0", "minSpend": 1 },
      { "tierId": "T1", "minSpend": 300000 },
      { "tierId": "T2", "minSpend": 500000 },
      { "tierId": "T3", "minSpend": 1000000 }
    ],
    "exclusions": [
      { "code": "CASH_ADVANCE", "nameKo": "현금서비스" },
      { "code": "CARD_LOAN", "nameKo": "카드론" },
      { "code": "ANNUAL_FEE", "nameKo": "연회비" },
      { "code": "FEES_INTEREST", "nameKo": "각종 수수료·이자" },
      { "code": "GIFT_PREPAID_CARD", "nameKo": "상품권·선불카드" },
      { "code": "CANCELLED_TX", "nameKo": "취소 거래" }
    ],
    "rawText": "장·단기 카드 대출/연회비/각종수수료/이자/기프트카드 구매금액/선불카드 충전금액/거래취소금액은 전월 이용금액에서 제외"
  },
  "benefits": [
    {
      "benefitCode": "BILL",
      "label": "공과금 10% 할인",
      "kind": "DISCOUNT",
      "unitType": "KRW",
      "rewardProgramCode": null,
      "evaluability": "CALCULABLE",
      "categories": [
        { "code": "UTILITY_ELEC", "nameKo": "전기 요금" },
        { "code": "UTILITY_GAS", "nameKo": "도시가스 요금" },
        { "code": "TELECOM_MOBILE", "nameKo": "이동통신 요금" },
        { "code": "TELECOM_INTERNET", "nameKo": "인터넷 요금" }
      ],
      "paymentMethods": [],
      "requiredTiers": ["T1", "T2", "T3"],
      "rawText": "전기요금·도시가스요금·SKT/LG U+/KT 통신요금 … 10% 할인"
    }
  ],
  "unmodeled": ["…"],
  "source": { "docTitle": "…", "docBasisDate": "2026-11", "sourceUrl": "https://…" }
}
```

- `annualFee.applied`는 계산에 쓰는 최댓값이고, `options`는 카드 상세의 "더 낮은 선택지" 표시에 쓴다(`card_version.annual_fee_detail`). 같은 카드라도 브랜드(VISA, 국내 전용 등)마다 연회비가 다를 수 있는데, 추천 계산은 순혜택을 부풀리지 않도록 가장 높은 연회비로 하고, 카드 상세에는 더 싼 브랜드를 함께 알려 준다(총정리 5.6, 설계 6.3). 브랜드는 사용자가 카드사에 발급을 신청할 때 고르는 것이고, 핀알래 화면에서 고르는 기능은 없다(안내 문구만 표시). 예: Mr.Life는 S& 15,000원, VISA 18,000원이라 `applied`는 18,000원이고, 화면에는 "S& 브랜드로 발급하면 연회비 15,000원"을 표시한다.
- `paymentMethods`는 `benefit_payment_method`에서 `{ "code": "NAVER_PAY", "conditionType": "INCLUDE" }` 형태로 채운다.

  업종·제외 조건 코드는 이름과 함께 `{ "code": "CASH_ADVANCE", "nameKo": "현금서비스" }` 형태로 준다(열린 질문 10번, 12/12 결정). 대상은 `prevMonth.exclusions`와 `benefits[].categories`다. 서버가 `category` 테이블을 조인해 `name_ko`를 채우므로, 프론트는 `/codes`에 없는 묶음 코드(`ALL`, `ALL_DOMESTIC`, `OVERSEAS`)와 실적 제외 코드(`CASH_ADVANCE` 등 14개)도 받은 이름을 그대로 보여 주면 된다. 예: "국내 전체 0.5% 적립" 혜택은 `categories`가 `[{ "code": "ALL_DOMESTIC", "nameKo": "국내 전체" }]`이다.
- `prevMonth`와 `unmodeled`는 `card_version.rules`·`unmodeled`에서 화면에 필요한 값만 골라 만든다. 정확한 필드는 D4 적재 규칙이 정해지면 맞춘다.

### 관리용 API 접근 제어

- 모든 `/api/v1/admin/**` 요청은 `X-Admin-Key` 헤더가 필요하다. 값은 환경 변수(운영은 P1의 시크릿 저장소)로 넣고, 틀리면 `401 ADMIN_UNAUTHORIZED`다.
- 운영 환경에서는 관리용 경로를 리버스 프록시에서 팀 IP로만 열거나 아예 막는 것을 권장한다. 로그인 기능이 MVP 범위 밖이라 이 방식으로 둔다.

### POST /api/v1/admin/cards/import

카드 JSON(스키마 v0.4 + `is_airline`) 한 장을 받아 검사하고, 새 `card_version`을 `DRAFT`로 만든다. 카드가 처음이면 `card` 행도 만든다. URL 쿼리 파라미터 `dryRun=true`면 검사만 하고 저장하지 않는다.

- 서버 검사(I5, 총정리 9.5 I5): 하나라도 걸리면 아무것도 넣지 않는다.
  - **JSON Schema 검증:** `card-data/schema/card_benefit.schema.v0.4.json` 형식에 맞는지(필수 키, 타입).
  - **`is_airline` 누락:** `card.is_airline`은 기본값 없는 NOT NULL이라 값이 없으면 거부한다.
  - **JSON 안에서 이름으로 가리킨 값이 실제로 정의돼 있는지:** 카드 JSON은 구간(`tiers`)과 한도 묶음(`limit_pools`)을 위쪽에 한 번 정의하고, 혜택에서는 그 id만 적어 가리킨다. 예: Mr.Life는 `limit_pools`에 `{ "id": "BILL", "cap_by_tier": { "T1": 3000, ... } }`를 정의하고, "공과금 10% 할인" 혜택에는 `"limit_pools": ["BILL"]`, `"required_tiers": ["T1", "T2", "T3"]`만 적는다. 혜택에 `BILL2`처럼 정의되지 않은 id가 있으면 Schema 검증은 통과하지만 엔진이 한도를 찾지 못하므로, 적재 때 `"없는 한도 풀 id: BILL2"`로 거부한다. JSON 내부에서 하는 FK 검사라고 보면 된다.
  - **`unit` 변환:** JSON의 `unit`(예: `KRW`, `SKYPASS_MILE`)을 DB 칼럼 `unit_type`과 `reward_program_code`(예: `SKYPASS`)로 나눠 바꾼다(총정리 8.3). 바꿀 수 없는 값이면 거부한다.
  - **공통 코드 존재 여부:** 업종·카드사·결제수단 코드가 공통 코드 테이블에 있는지. DB FK도 막지만, 미리 잡아 어느 위치의 어떤 코드인지 알려 준다.
  - **연회비 누락:** 연회비(`annual_fee`)가 비어 있거나 금액이 없는 브랜드가 있으면 거부한다. `recommendation_item.annual_fee_applied`가 NOT NULL이라 연회비를 모르면 순혜택을 계산할 수 없기 때문이다(열린 질문 3번, 12/12 결정). 연회비가 없는 카드는 0원으로 넣어야 통과한다.
- 성공: `201 Created`, `{ "cardId": "shinhan-mr-life", "versionId": 13, "versionNo": 2, "reviewStatus": "DRAFT", "benefitCount": 6 }`. (`benefitCount`는 `card_benefit`에 들어간 혜택 수. Mr.Life 정답지의 `benefits`는 6개)
- 실패: `422 CARD_IMPORT_INVALID`, `details.errors`에 `{ "path": "$.benefits[3].limit_pools[0]", "message": "없는 한도 풀 id: CVS2" }` 목록.

### GET /api/v1/admin/card-versions

> I9 검수 화면을 만들 때만 필요. I9는 "관리용 검수 화면(선택, 없으면 SQL로 대체)"이다(총정리 9장 작업 표). 화면을 만들지 않으면 검수자는 DB에서 `card_version`을 직접 조회하고, 이 API는 구현하지 않는다.

URL 쿼리 파라미터: `reviewStatus`(`DRAFT` / `REVIEWED`), `issuerCode`. 항목은 `versionId`, `cardId`, `name`, `versionNo`, `reviewStatus`, `extractionModel`, `extractedAt`, `reviewer`, `reviewedAt`이다.

### GET /api/v1/admin/card-versions/{versionId}

> **I9 검수 화면을 만들 때만 필요.** 화면이 없으면 검수자가 DB에서 `card_version`(`extracted_json`, `review_notes` 등)을 직접 조회해 원문과 대조한다.

카드 상세와 같은 내용에 검수용 값(`extractedJson` 원본, `reviewNotes`, `rawText` 전체, `rule` 원본)을 더해 돌려준다.

### POST /api/v1/admin/card-versions/{versionId}/review

> **I9 검수 화면을 만들 때만 필요.** 화면이 없으면 같은 일을 SQL로 한다. ① `card_version`의 `review_status`를 `REVIEWED`로, `reviewer`·`reviewed_at`·`review_notes`를 채우는 UPDATE, ② `card.current_version_id`를 이 버전으로 바꾸는 UPDATE. 두 문장은 한 트랜잭션으로 실행한다.

요청 `{ "reviewer": "강석경", "notes": ["p.3 한도 원문 대조 완료"] }`. 버전을 `REVIEWED`로 바꾸고 `reviewed_at`을 기록한 뒤, `card.current_version_id`를 이 버전으로 옮긴다. 응답 `200`, 바뀐 버전 요약. 이미 `REVIEWED`면 `409 VERSION_ALREADY_REVIEWED`다.

## DB 대응과 열린 질문

이 명세는 `db/schema.sql`을 최대한 바꾸지 않게 잡았다. 12/12 저장소 기준으로 결정된 열린 질문 중 1번(추천 조건 `card_type`·`no_annual_fee_only`), 2번(`pay_amount` 주석), 3번(연회비 CHECK), 4번(`pay_count` 1 이상 CHECK), 6번(`profile.last_used_at`, PR 10·11번), 12번(`display_summary` 주석)은 모두 반영돼 있어, 이 명세 때문에 스키마에 더 반영할 것은 없다.

| API 값 | DB | 메모 |
| :-- | :-- | :-- |
| `profileId`, `age`, `isStudent`, `monthSpend`, `createdAt` | `profile` | `owner_token`은 쿠키에서, `member_id`는 MVP에서 항상 null. 새 칼럼 `last_used_at`은 응답에 내보내지 않고 자동 파기에만 쓴다 |
| `spends[]` | `profile_spend` (`category_code`, `pay_amount`, `pay_count`) | 금액 0인 업종은 행을 만들지 않음 |
| `recommendationId`, `mode`, `requestedAt`, `conditions` | `recommendation` | `conditions.cardType`은 `card_type`, `conditions.annualFeeFreeOnly`는 `no_annual_fee_only` 칼럼에 저장 (1번, 12/12 결정) |
| `lists.*[]` | `recommendation_item` | `list_type`·`rank_order`로 나눔. `net_benefit`은 INSERT에서 뺌 |
| `displaySummary` | `recommendation_item.display_summary` | DB 키는 snake\_case, 응답은 camelCase |
| `appliedConditions`, `nonAppliedConditions` | 같은 이름 JSONB | 형태는 추천 API 절의 제안 |

- [ ] **1. 추천 조건 저장 (12/12 결정, 해결):** 추천 조건(신용/체크, 연회비 없는 카드만)은 `profile`이 아니라 `recommendation`에 저장한다. 조건은 사용자의 고정 정보가 아니라 "이번 추천을 어떻게 걸렀나"이고, 같은 프로필로 조건을 바꿔 여러 번 추천받을 수 있어서 추천마다 자기 조건을 가져야 예전 결과를 열었을 때 맞는 조건이 보인다. 저장 방식은 팀 스키마(설계 v0.2.18)대로 칼럼 두 개다: `recommendation.card_type varchar(10) DEFAULT 'ALL' NOT NULL`, `recommendation.no_annual_fee_only boolean DEFAULT false NOT NULL`(`db/schema.sql` 반영 완료). API는 요청·응답에서 `conditions` 객체(`cardType`, `annualFeeFreeOnly`)로 묶어 주고받고, 서버가 두 칼럼으로 나눠 넣고 다시 묶어 돌려준다. 입력 수정 시 조건 미리 채우기와 2차 "기존 추천 조건 유지"는 가장 최근 추천의 두 칼럼을 쓴다.
- [ ] **2. `profile_spend.pay_amount`의 뜻 (12/12 결정, 해결):** 기획(총정리 4.1)대로 `pay_amount`에는 업종별 월 소비액(한 달 총액)을 저장한다. 예: 카페에 한 달 10번 총 45,000원이면 `pay_amount` = 45,000, `pay_count` = 10. 건당 평균은 엔진이 `amount ÷ count`로 구한다(총정리 5.3 4단계 "건당 조건은 업종별 평균 결제액 기준"). 칼럼 구조는 그대로이고, `pay_amount`·`pay_count` 주석 정리는 `db/schema.sql`에 반영됐다(12/12).
- [ ] **3. 연회비 미확인 카드 (12/12 결정, 해결):** 연회비를 알 수 없는 카드는 들여오지 않는다. 카드 적재(I5) 서버 검사에서 연회비가 비어 있으면 거부하고, 검수(I4)에서 설명서를 보고 채운 뒤 다시 적재한다. DB도 `CK_card_version_annual_fee_detail`(비어 있지 않은 배열, 모든 브랜드 `total` 0 이상)로 막고, 카드 JSON 스키마도 `annual_fee[].total` 0 이상으로 검수 단계에서 먼저 거른다. 연회비가 없는 카드(예: 체크카드)는 "모름"이 아니라 0원으로 넣는다. 그래서 `recommendation_item.annual_fee_applied`의 `NOT NULL`과 `net_benefit` 생성 칼럼은 그대로 두고, API의 `annualFeeApplied`·`monthlyAnnualFee`·`netBenefit`은 항상 숫자다. 기획 총정리 5.6도 12/12에 "맨 아래에 둔다"에서 "적재하지 않는다"로 바뀌었다.
- [ ] **4. 결제 건수 0 (12/12 결정, 해결):** 건수는 필수로 받는다. 금액이 0보다 큰 업종은 `spends[].count`가 1 이상이어야 하고, 0이면 400 `VALIDATION_FAILED`("결제 건수를 1건 이상 입력해 주세요")로 거부한다. DB도 `CK_profile_spend_count_min`(1 이상)으로 막는다. 그래서 엔진은 평균 결제액(`amount ÷ count`)을 항상 구할 수 있고, 건수를 몰라서 건당 조건 혜택을 빼는 경우는 없다. 건당 조건 혜택 예: 신한 Point Plan+ "국내 건당 금액별 0.7\~3%", "주말 음식점·배달앱 건당 2만 원 이상 1천P", KB 노리2 체크 "배달 1,000원"(설계 5.1 4단계). 화면(D3)도 건수를 필수 입력으로 받아야 한다.
- [ ] **5. "기타 추천 필터" (12/12 결정, 해결):** 1차 추천 조건은 카드 종류(`cardType`: `CREDIT` / `CHECK` / `ALL`)와 연회비 조건(`annualFeeFreeOnly`: 연회비 없는 카드만 on/off, 7번) 두 개만 받는다. 기획(총정리 4.4, 설계 3.8)에 이름만 있고 항목이 정의되지 않은 "기타 필터"는 1차 범위에서 뺀다(설계 13장 22번, 팀 스키마에서도 `recommendation.extra_filters` 칼럼을 뺐다). 2차에서 필요해지면 API는 `conditions`에 키를 추가하고, DB는 `recommendation`에 칼럼을 추가한다(추천 조건이 칼럼 두 개라 JSONB처럼 키만 늘릴 수는 없다). 화면(D3)도 1차에는 기타 필터를 두지 않는다.
- [ ] **6. 쿠키·관리 키 값 (12/12 결정, 해결):** `finale_owner` 쿠키는 90일 슬라이딩 만료로 하고, 서버 데이터도 마지막 이용일로부터 90일 뒤 자동 파기해 기간을 맞춘다(사용자 단위, `profile.last_used_at` 추가. "owner\_token 쿠키" 절의 "데이터 보관과 자동 파기" 참고). 근거: 팀원이 정리한 법적·운영 리스크 초안의 개인정보 보유 기간·파기 권고. 관리용 API는 MVP에서 전부 보류하므로 `X-Admin-Key`는 지금 정하지 않는다.
- [ ] **7. 연회비 필터의 비교 기준 (12/12 결정, 해결):** 연회비 필터는 금액 상한이 아니라 "연회비 없는 카드만 보기" on/off로 받는다. 필드를 `maxAnnualFee`(금액)에서 `annualFeeFreeOnly`(boolean)로 바꿨다. 비교는 계산 기준(총정리 5.6)과 같이 브랜드 중 최댓값으로 한다. 즉 모든 브랜드의 연회비가 0원인 카드만 남고, 브랜드 하나라도 연회비가 있으면 빠진다. 그래서 필터를 켜면 화면의 연회비는 항상 0원이다. 정답지 예: KB 노리2 체크, 우리 위비트래블 체크는 0원이라 남고, 나머지 11장은 빠진다.
- [ ] **8. 월 1억 원 초과 입력 (12/10 팀 확정, 해결):** 월 소비액이나 업종 금액이 1억 원을 넘으면 저장하지 않고 400 `VALIDATION_FAILED`로 돌려준다. 재확인 흐름(`largeAmountConfirmed`, `LARGE_AMOUNT_UNCONFIRMED`)은 명세에서 뺐다. 근거: 설계 문서 v0.2.17 3.4·13장 7번, 기획 총정리 4.3, `db/schema.sql`의 1억 원 이하 CHECK 두 개.
- [ ] **9. 프로필 수정 시 기존 추천 처리 (12/12 결정, 해결):** `PUT`으로 프로필 값(나이·학생, 월 소비·업종)이 바뀌면 그 프로필의 기존 추천을 함께 지운다. 계산 당시 입력값 스냅샷 칼럼은 만들지 않는다(기획에 수정 전후 비교 화면이 없음). 요청 값이 DB와 같으면 서버는 아무것도 바꾸지 않고 추천도 지우지 않는다. 추천 조건(3번 화면)만 바꾸면 프로필은 그대로 두고 같은 `profileId`로 `POST /recommendations`만 부르며, 예전 추천은 남는다. 자세한 흐름은 `PUT` 절의 "입력 수정 흐름" 표.
- [ ] **10. 카드 상세의 GROUP·EXCLUSION 코드 이름 (12/12 결정, 해결):** 카드 상세의 `prevMonth.exclusions`(예: `CASH_ADVANCE`)와 `ALL`·`ALL_DOMESTIC` 대상 혜택의 업종 코드는 `/codes`에 없는 코드라 프론트가 이름을 알 수 없었다. 기획 총정리 6장은 카드 상세에 "실적 인정·제외 조건"을 보여 주도록 한다. 결정: 응답에서 코드와 이름을 함께 준다(`{ "code": "CASH_ADVANCE", "nameKo": "현금서비스" }`). 적용 범위는 카드 상세의 `prevMonth.exclusions`·`benefits[].categories`와 추천 안 카드 API의 `appliedConditions[].categories`다. 필드 이름을 `categoryCodes`에서 `categories`로 바꿨다. `/codes`는 그대로 SPEND만 담는다.
- [ ] **11. 결제수단 seed 누락 (12/12 해결):** `db/seed_common_code.sql`(v0.4)에 `payment_method` INSERT가 빠져 있던 문제는 seed v0.5에서 복원됐다(20행, 설계 v0.2.23). `PHYSICAL_CARD`는 삭제됐고(설계 13장 24번), 카드사 앱 결제는 카드사별 코드 7개(`KB_PAY`, `SOL_PAY` 등)로 두고 화면에서만 "카드사 자체 앱"으로 묶는다(13장 23번). `/codes`의 `paymentMethods` 설명을 seed v0.5에 맞췄다.
- [ ] **12. 전월실적 `status`를 고르는 규칙 (12/12 결정, 해결):** 카드 한 장에 실적 구간이 여러 개면 구간마다 판정이 다를 수 있는데 `status`는 카드당 한 칸이라 대표값 규칙이 없었다. 결정(설계 v0.2.24, 13장 25번): `display_summary.prev_month`에 구간별 판정 배열 `tiers`(`min`, `status`)를 추가하고 `upside_tier`는 뺀다. 판정만 넣고 금액은 넣지 않아 설계 3.7 계산 규칙은 그대로다. 카드 요약 `status`는 확인 필요가 하나라도 있으면 `UNCERTAIN`, 없고 적용 구간이 있으면 `MET`, 아니면 `NOT_MET`. 실적 조건 없는 기본 구간은 배열에서 빼고, 전월실적과 무관한 카드는 `prev_month`가 `null`이다. 응답 형태는 추천 API의 `displaySummary.prevMonth` 설명 참고. 화면 문구는 D3에서 정한다.
- [ ] **13. 최대 추가 혜택(`maxAdditional`)의 세부 규칙 (12/12 결정, 해결):** 설계 6.1은 "보류된 결제수단 조건부 혜택을 비중 100%로 가정하고 엔진 3\~7단계를 다시 돌린 값 − 기본 혜택"으로 정했다. 정해지지 않았던 두 가지의 결정(설계 v0.2.25, 13장 26번): ① 한 카드에 결제수단 혜택이 여러 개면(예: 네이버페이 5%, 카카오페이 3%) 업종마다 가장 유리한 결제수단 하나만 100%로 가정한다. 같은 소비를 두 결제수단으로 동시에 결제한 셈이 되는 부풀림을 막고, 업종마다 다른 페이에 혜택이 붙는 카드도 제대로 평가한다. 고를 때는 "업종 금액 × 혜택률"이 아니라 한도까지 적용한 금액으로 비교한다. 1차 간편 추천은 결제수단 정보를 받지 않아 모든 결제수단 혜택이 후보이고, 2차에서 "사용 안 함"(`NOT_USED`)으로 답한 결제수단은 후보에서 뺀다. `NOT_CALCULABLE` 혜택은 넣지 않는다. ② 14번을 B로 정해 "확인 불가"가 생기지 않으므로 `maxAdditional`은 지금 형태 그대로 둔다: 숫자(1원 이상) 또는 `null`(없음, 또는 다시 계산해도 늘지 않음). 상태 키나 객체는 더하지 않는다.
- [ ] **14. 중복 규칙·한도를 알 수 없는 혜택의 처리 (12/12 결정, 해결):** 이전 설계 6.1은 "중복 규칙이나 공유 한도를 확인할 수 없는 혜택은 확인 불가로 표시"하라고 했다. 결정(설계 v0.2.25, 13장 27번, 8.3 추출·검수 규칙 표): **카드 검수 때 처리(B)**하고, 새 reason 코드(`LIMIT_UNKNOWN`)는 만들지 않는다. 연회비 미확인 카드를 적재하지 않기로 한 3번과 같은 원칙(빈칸은 데이터 단계에서 막는다)이다. 카드 JSON 스키마(v0.4)의 기존 칸으로 구분하므로 스키마 형식과 API는 바뀌지 않는다(스키마는 `description`만 보강). 검수 규칙: (1) 중복 규칙(`stacking.mode`)에 근거가 없으면 `MAX_ONLY`로 두고 `stacking.raw_text`에 "명시 없음, 보수적 가정"을 남긴다. (2) 설명서에서 한도가 없음을 확인했을 때만 혜택의 `limit_pools`를 빈 배열 `[]`로 두고 정상 계산한다(풀 안 특정 구간만 무제한이면 `cap_by_tier` 값 `null`). (3) 한도를 판단할 근거가 없으면 숫자를 지어내지 않고 그 혜택만 `evaluability: NOT_CALCULABLE`로 둔다. 엔진은 금액에서 빼고, 추천 API는 `nonAppliedConditions`에 기존 `NOT_CALCULABLE` 이유로 내보낸다. 장치: 추출(I3)은 한도 문구를 못 찾으면 빈 배열 대신 `NOT_CALCULABLE`로 내고, 검수(I4)는 근거 없는 빈 `limit_pools`와 비어 있는 `stacking.raw_text`에 경고를 띄운다. 정답지 반영(12/12 완료): 신한 Mr.Life·현대 ZERO Edition3 `ADDITIVE` → `MAX_ONLY`, 우리 위비트래블 체크 `stacking.raw_text` 보완. 남은 일: 무제한 근거 없이 `limit_pools`가 빈 혜택 4개(Mr.Life `INTAKE`, 위비트래블 `FEE_BRAND`·`FEE_SVC`, ZERO Up `PLUS`)는 PDF 확인 전까지 값을 유지한다(`card-data/schema/CHANGES.md`).
- [ ] 15\. 만 14세 미만 입력 (12/12 결정, 해결): 개인정보보호법은 만 14세 미만 아동의 개인정보를 처리할 때 법정대리인 동의를 요구한다. MVP는 이 동의 절차를 두지 않으므로 만 14세 미만은 받지 않는다(팀원이 정리한 법적·운영 리스크 초안의 권고). 프로필 `POST`·`PUT`에서 `age`가 1\~13이면 400 `VALIDATION_FAILED`("만 14세 이상만 이용할 수 있어요")로 거부하고 저장하지 않는다. `age` 0(미입력)은 지금처럼 받는다. 프론트 입력 검증도 같은 규칙으로 막는다. API 서버 검증으로만 처리하고 DB CHECK(`CK_profile_age`, 0 이상)는 바꾸지 않는다. DB에서도 막으려면 `CHECK (profile_age = 0 OR profile_age >= 14)`로 바꾸는 팀 PR이 필요하다. 나이를 비워 두는 사용자는 걸러지지 않으므로, 화면에 "만 14세 이상만 이용할 수 있습니다" 안내를 함께 두는 것을 권장한다.
