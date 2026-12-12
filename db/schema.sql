-- =====================================================================
-- 핀알래 MVP 통합 DDL v2 (PostgreSQL 16 실행용) · 2026-12-09
-- 기준: finale_mvp_pg16_full.sql (12/6 팀 최종 16테이블) + 12/8~12/9 확정 변경 + D6 DB 세부 3건
--   [ERD 변경] card.is_airline / recommendation.mode, include_reward 삭제 /
--              recommendation_item: list_type, reward_benefit(포인트·마일 통합), result_benefit(total_benefit 이름 변경),
--              annual_fee_applied, net_benefit(생성 칼럼), display_summary, UNIQUE(recommendation_id, list_type, rank_order) /
--              profile_payment.usage_status / profile_payment_share(신규)
--   [D6] ① benefit_payment_method.condition_type CHECK (INCLUDE, EXCLUDE)
--        ② 대리키 ID는 모두 bigint GENERATED ALWAYS AS IDENTITY
--           (예외: card.card_id 문자열 슬러그, profile.profile_id UUID, 공통 코드 문자열 PK — 기존 결정 유지)
--        ③ card_benefit CHECK 제약 (허용값, kind·unit_type 짝, 원화 ↔ reward_program_code, rule 형태)
--   [12/10] profile.month_spend·profile_spend.pay_amount 1억 원 이하 CHECK 추가 (입력 상한, 13장 7번)
--   [12/12] recommendation에 추천 조건 칼럼 추가: card_type(CREDIT/CHECK/ALL), no_annual_fee_only(연회비 없는 카드만 토글),
--           extra_filters(기타 필터 JSONB, 값 미확정) (설계 문서 3.8, 13장 18·19번)
--   [12/12] 기타 필터 2차로 연기: recommendation.extra_filters 칼럼·COMMENT·CK_recommendation_extra_filters 삭제 (설계 v0.2.21, 13장 22번)
--   [12/12] profile_spend.pay_amount·pay_count, profile.month_spend 주석 정리 (pay_amount는 건당 금액이 아니라 업종별 월 소비액)
--   [12/12] profile_spend.pay_count 필수: DEFAULT 0 삭제, NOT NULL 유지, CK_profile_spend_count_min (pay_count >= 1) 추가 (설계 문서 3.4, 13장 20번)
--   [12/12] profile_spend.pay_amount도 DEFAULT 0 삭제, CK_profile_spend_amount_min (pay_amount >= 1) 추가 (금액 0원 업종은 선택 해제라 행을 만들지 않음)
--   [12/12] 연회비 미확인 카드는 적재하지 않음: CK_card_version_annual_fee_detail (비어 있지 않은 배열, 모든 항목 total이 0 이상 숫자),
--           CK_card_version_annual_fee_nonneg (국내전용·해외겸용 연회비 0 이상) (설계 문서 6.3, 13장 21번)
--   [12/12] payment_method.kind 허용값에서 PHYSICAL 삭제 (PHYSICAL_CARD 코드 없앰, "간편결제 안 씀"은 profile_payment.usage_status = NOT_USED, 설계 13장 24번)
--   [12/12] display_summary 주석에 max_additional 값 형태(1원 이상 금액 또는 null) 명시. 칼럼·CHECK 변경 없음 (설계 v0.2.25, 13장 26번)
--   [12/12] card_version.student_only: DEFAULT NULL·NULL 허용 → DEFAULT false NOT NULL (카드 JSON eligibility.student_only 기본값과 맞춤, 설계 v0.2.26, 13장 29번)
--   [12/12] CK_profile_month_spend: month_spend >= 0 → >= 1 (월 소비액 0원은 진행 불가, 설계 3.4, 13장 30번)
--   [12/12] display_summary 주석에 tier_upside가 총액(추가분 아님)임을 명시. 칼럼·CHECK 변경 없음 (13장 28번)
--   [12/12] 비회원 데이터 보관 90일: profile.last_used_at timestamptz NOT NULL DEFAULT now() 추가, 파기 조회용 IX_profile_last_used_guest
--           (member_id IS NULL 부분 인덱스). profile 하위 FK 5개는 이미 ON DELETE CASCADE라 변경 없음(PG16 검증) (설계 v0.2.27, 13장 31번)
--   [12/12] last_used_at 주석: 갱신 기준을 "쿠키가 붙은 모든 요청(조회 포함)"으로, 파기 주체를 인프라 cron으로. 구조 변경 없음 (설계 v0.2.28)
--   [12/12] card_version.source_hash text NULL 추가(검수 완료 카드 JSON 정규화 SHA-256, 적재기 멱등 판단용), CK_card_version_source_hash(64자리 소문자 16진수).
--           card.current_version_id NULL = 추천·카드 목록 제외로 약속(구조 변경 없음, 주석만). extracted_json은 MVP에서 비워 둠 (설계 v0.2.30, 13장 33·34번)
--   공통 코드 seed는 db/seed_common_code.sql (v0.5, 12/12 결제수단 20행 복원. 12/10: 모든 포인트·마일리지 1:1, SKYPASS도 1.0)
--     (12/12 이전 문구: "공통 코드 seed는 C_common_code_ddl_v0.4.sql" — 저장소 이전 전 파일 이름)
-- ERDCloud는 시각화용(12/9 결정). 이 파일이 기준 스키마이고, erdcloud_import_with_relations.sql은 12/6 기준이라 v2 변경이 없음
--   (12/10 이전 문구: "ERDCloud 가져오기에는 erdcloud_import_with_relations.sql 을 쓸 것 (v2 변경은 아직 그 파일에 없음)")
-- =====================================================================

CREATE TABLE "card" (
	"card_id"	varchar(60)		NOT NULL,
	"issuer_code"	varchar(20)		NOT NULL,
	"name"	text		NOT NULL,
	"card_type"	text		NOT NULL,
	"is_airline"	boolean		NOT NULL,
	"current_version_id"	bigint		NULL
);

COMMENT ON COLUMN "card"."issuer_code" IS 'C 공통 코드의 card_issuer 기본 키와 FK 연결 예정';

COMMENT ON COLUMN "card"."card_type" IS '허용값: CREDIT, CHECK (DB 생성 시 CHECK 제약조건 추가)';

COMMENT ON COLUMN "card"."current_version_id" IS '지금 추천에 쓰는 card_version(REVIEWED 행만, 서버 검사). NULL이면 추천 대상과 카드 목록에서 뺀다: 새 카드를 넣는 도중이거나, finale-docs card-data/cards/에서 빠진 카드(적재기가 지우지 않고 NULL로 둠). 저장된 추천 결과는 recommendation_item.card_version_id로 그 시점 버전을 계속 가리킨다 (12/12, 설계 13장 34번)';

COMMENT ON COLUMN "card"."is_airline" IS '항공 카드 여부(결과 화면 탭 구분). 기본값 없음: 적재 때 반드시 값을 넣어야 함. 기준: 항공사 제휴 카드이거나 기본 적립이 항공 마일리지뿐이면 true';

CREATE TABLE "profile_spend" (
	"profile_id"	uuid		NOT NULL,
	"pay_count"	Integer		NOT NULL,
	"pay_amount"	BigInt		NOT NULL,
	"category_code"	varchar(40)		NOT NULL
);

COMMENT ON COLUMN "profile_spend"."pay_count" IS '업종별 월 결제 건수(회). pay_amount ÷ pay_count = 건당 평균 결제액으로 건당 최소 결제금액·건당 한도 조건을 계산(설계 문서 5.1 4단계). 필수 입력이며 1 이상만 허용(12/12 결정, 기본값 없음, 0·음수·NULL은 DB에서 거부) (12/12 주석 정리, 이전: ''n -> 금액 고려 x'')';

COMMENT ON COLUMN "profile_spend"."pay_amount" IS '업종별 월 소비액(원, 그 업종의 한 달 합계). 업종 지정 혜택 계산에 씀. 기타 소비액 = profile.month_spend - 이 프로필 pay_amount 합계. 1원 이상만 허용(12/12 결정, 기본값 없음, 0원 업종은 선택 해제라 행을 만들지 않음) (12/12 주석 정리, 이전: ''결제건수당 금액'')';

COMMENT ON COLUMN "profile_spend"."category_code" IS 'category 외래키, profile id와 함께 PK';

CREATE TABLE "benefit_target" (
	"target_id"	bigint		NOT NULL,
	"benefit_id"	bigint		NOT NULL,
	"category_code"	varchar(40)		NOT NULL,
	"channels"	jsonb		NOT NULL,
	"merchants"	jsonb		NULL,
	"target_conditions"	jsonb		NULL
);

COMMENT ON COLUMN "benefit_target"."target_id" IS '대상 ID';

COMMENT ON COLUMN "benefit_target"."benefit_id" IS '혜택 ID';

COMMENT ON COLUMN "benefit_target"."category_code" IS '대상 업종 코드';

COMMENT ON COLUMN "benefit_target"."channels" IS '적용 채널 목록';

COMMENT ON COLUMN "benefit_target"."merchants" IS '가맹점 목록';

COMMENT ON COLUMN "benefit_target"."target_conditions" IS '제외 채널 및 가맹점별 예외';

CREATE TABLE "card_benefit" (
	"benefit_id"	bigint		NOT NULL,
	"benefit_code"	text		NOT NULL,
	"label"	text		NOT NULL,
	"kind"	text		NOT NULL,
	"unit_type"	text		NOT NULL,
	"reward_program_code"	varchar(40)		NULL,
	"evaluability"	text		NOT NULL,
	"raw_text"	text		NOT NULL,
	"rule"	jsonb		NOT NULL,
	"version_id"	bigint		NOT NULL
);

COMMENT ON COLUMN "card_benefit"."benefit_id" IS '혜택 ID';

COMMENT ON COLUMN "card_benefit"."benefit_code" IS '버전 내 혜택 코드';

COMMENT ON COLUMN "card_benefit"."label" IS '혜택명';

COMMENT ON COLUMN "card_benefit"."kind" IS '혜택 종류';

COMMENT ON COLUMN "card_benefit"."unit_type" IS '혜택 단위 종류';

COMMENT ON COLUMN "card_benefit"."reward_program_code" IS '보상 프로그램 코드';

COMMENT ON COLUMN "card_benefit"."evaluability" IS '계산 가능 수준';

COMMENT ON COLUMN "card_benefit"."raw_text" IS '혜택 원문';

COMMENT ON COLUMN "card_benefit"."rule" IS '혜택 계산 규칙';

COMMENT ON COLUMN "card_benefit"."version_id" IS '이 혜택이 속한 카드 버전';

CREATE TABLE "recommendation" (
	"recommendation_id"	bigint		NOT NULL,
	"request_time"	timestamptz		NOT NULL,
	"mode"	varchar(10)	DEFAULT 'SIMPLE'	NOT NULL,
	"card_type"	varchar(10)	DEFAULT 'ALL'	NOT NULL,
	"no_annual_fee_only"	boolean	DEFAULT false	NOT NULL,
	"profile_id"	uuid		NOT NULL
);

COMMENT ON COLUMN "recommendation"."recommendation_id" IS '추천 ID (bigint IDENTITY)';

COMMENT ON COLUMN "recommendation"."mode" IS '추천 모드: SIMPLE(간편) / DETAILED(상세). include_reward는 list_type으로 대체되어 삭제';

COMMENT ON COLUMN "recommendation"."card_type" IS '추천 조건(12/12): 카드 종류 필터 CREDIT(신용) / CHECK(체크) / ALL(전체, 기본값)';

COMMENT ON COLUMN "recommendation"."no_annual_fee_only" IS '추천 조건(12/12): true = 연회비 0원 카드만(적용 연회비 기준. 12/12부터 연회비 미확인 카드는 적재하지 않음), false = 연회비 있는 카드도 포함(기본값). 필터이며 정렬 기준 아님. 이전 와이어프레임의 상관없음/1만/3만/5만원 선택지를 대체';

CREATE TABLE "recommendation_item" (
	"item_id"	bigint		NOT NULL,
	"list_type"	varchar(30)		NOT NULL,
	"rank_order"	Integer		NOT NULL,
	"card_id"	varchar(60)		NOT NULL,
	"card_version_id"	bigint		NOT NULL,
	"applied_conditions"	Jsonb		NOT NULL,
	"non_applied_conditions"	Jsonb		NOT NULL,
	"krw_benefit"	BigInt	DEFAULT 0	NOT NULL,
	"reward_benefit"	BigInt	DEFAULT 0	NOT NULL,
	"result_benefit"	BigInt		NOT NULL,
	"annual_fee_applied"	integer		NOT NULL,
	"net_benefit"	bigint	GENERATED ALWAYS AS ("result_benefit" - round("annual_fee_applied" / 12.0)::bigint) STORED,
	"display_summary"	jsonb	DEFAULT '{}'::jsonb	NOT NULL,
	"recommendation_id"	bigint		NOT NULL
);

COMMENT ON COLUMN "recommendation_item"."item_id" IS '추천 항목 ID (bigint IDENTITY)';

COMMENT ON COLUMN "recommendation_item"."list_type" IS '목록 종류: GENERAL_WITH_REWARD(일반·합산 포함) / GENERAL_CASH_ONLY(일반·원화만) / AIRLINE(항공). 추천 한 번에 세 목록을 미리 저장';

COMMENT ON COLUMN "recommendation_item"."reward_benefit" IS '포인트·마일리지를 원화로 환산한 합계 (point_benefit + mileage_benefit 통합)';

COMMENT ON COLUMN "recommendation_item"."result_benefit" IS '그 list_type 기준 월 최종 혜택 (total_benefit에서 이름 변경). CASH_ONLY = krw_benefit, 그 외 = krw_benefit + reward_benefit';

COMMENT ON COLUMN "recommendation_item"."annual_fee_applied" IS '계산에 쓴 연회비 스냅샷 (브랜드별 연회비 중 최댓값)';

COMMENT ON COLUMN "recommendation_item"."net_benefit" IS '월평균 순혜택 = result_benefit - round(연회비/12). 생성 칼럼이라 INSERT에서 빼야 함';

COMMENT ON COLUMN "recommendation_item"."display_summary" IS '화면 표시용 값: max_additional(1원 이상 금액 또는 null, 12/12 설계 6.1), tier_upside(가장 높은 확인 필요 구간을 적용한 카드 월 총 혜택, 추가분 아님, 12/12 설계 13장 28번), prev_month{status, applied_tier, tiers[{min, status}]} (전월실적 무관 카드는 prev_month null). 형식은 설계 8.5, 12/12에 upside_tier 대신 tiers';

COMMENT ON COLUMN "recommendation_item"."rank_order" IS '목록 안 순위(1부터). UNIQUE (recommendation_id, list_type, rank_order)';

COMMENT ON COLUMN "recommendation_item"."card_id" IS 'card 외래키';

COMMENT ON COLUMN "recommendation_item"."card_version_id" IS '외래키';

COMMENT ON COLUMN "recommendation_item"."recommendation_id" IS 'recommendation 외래키';

CREATE TABLE "profile" (
	"profile_id"	uuid		NOT NULL,
	"owner_token"	uuid		NOT NULL,
	"profile_age"	smallint	DEFAULT 0	NOT NULL,
	"is_student"	Boolean	DEFAULT false	NOT NULL,
	"created_time"	timestamptz		NOT NULL,
	"member_id"	bigint		NULL,
	"month_spend"	bigint		NOT NULL,
	"last_used_at"	timestamptz	DEFAULT now()	NOT NULL
);

COMMENT ON COLUMN "profile"."profile_age" IS '0 -> 관련 혜택 고려 x';

COMMENT ON COLUMN "profile"."is_student" IS 'f -> 성인 처리';

COMMENT ON COLUMN "profile"."created_time" IS '백에서 기록';

COMMENT ON COLUMN "profile"."last_used_at" IS '마지막 사용 시각. 유효한 owner_token 쿠키가 붙은 모든 요청(조회 포함) 때 서버가 그 토큰의 프로필을 갱신(마지막 갱신 후 1일이 지났을 때만). 비회원 프로필(member_id NULL)은 이 값에서 90일이 지나면 매일 인프라 cron이 삭제하고, 하위 데이터는 ON DELETE CASCADE로 함께 삭제(12/12 결정, 설계 8.6, 13장 31번. v0.2.27 이전: 프로필을 읽거나 쓰는 요청 때만 갱신, 백엔드 배치)';

COMMENT ON COLUMN "profile"."month_spend" IS '월 총 사용액(원). 업종으로 나누지 않은 소비까지 포함한 월 카드 소비 합계로, 전월실적 판정과 전체 가맹점 대상 혜택 계산에 씀. 업종별 금액은 profile_spend.pay_amount';

CREATE TABLE "member" (
	"member_id"	bigint		NOT NULL
);

CREATE TABLE "card_version" (
	"version_id"	bigint		NOT NULL,
	"card_id"	varchar(60)		NOT NULL,
	"source_url"	text		NULL,
	"review_no"	text		NULL,
	"doc_basis_date"	text		NULL,
	"schema_version"	text		NOT NULL,
	"review_status"	text	DEFAULT 'DRAFT'	NOT NULL,
	"reviewer"	text		NULL,
	"min_age"	smallint		NULL,
	"student_only"	boolean	DEFAULT false	NOT NULL, -- 12/12: 이전 DEFAULT NULL NULL (13장 29번)
	"annual_fee_detail"	jsonb		NOT NULL,
	"eligibility_note"	text		NULL,
	"review_notes"	text[]		NULL,
	"rules"	jsonb		NOT NULL,
	"unmodeled"	jsonb	DEFAULT '[]'::jsonb	NOT NULL,
	"extracted_json"	jsonb		NULL,
	"source_hash"	text		NULL, -- 12/12 추가 (13장 34번)
	"version_no"	integer		NOT NULL,
	"doc_title"	varchar(200)		NOT NULL,
	"source_file"	varchar(200)		NULL,
	"review_date"	date		NULL,
	"launch_date"	date		NULL,
	"service_guarantee_years"	smallint		NULL,
	"annual_fee_domestic"	integer		NULL,
	"annual_fee_overseas"	integer		NULL,
	"extraction_model"	varchar(60)		NULL,
	"extracted_at"	timestamptz		NULL,
	"reviewed_at"	timestamptz		NULL,
	"created_at"	timestamptz	DEFAULT now()	NOT NULL,
	"updated_at"	timestamptz	DEFAULT now()	NOT NULL
);

COMMENT ON COLUMN "card_version"."version_id" IS 'PostgreSQL 테이블 생성 시 GENERATED ALWAYS AS IDENTITY 적용 예정';

COMMENT ON COLUMN "card_version"."review_status" IS '허용값: DRAFT, REVIEWED. DB 생성 시 CHECK 제약조건 추가';

COMMENT ON COLUMN "card_version"."version_no" IS 'UNIQUE (card_id, version_no)';

COMMENT ON COLUMN "card_version"."source_hash" IS '검수 완료 카드 JSON(card-data/cards/의 파일)을 정규화(키 정렬·공백 제거)한 SHA-256, 64자리 소문자 16진수. 적재기는 그 카드의 가장 최근 version_no 행과 비교해 같으면 새 행을 만들지 않고(빠졌던 카드면 current_version_id만 되돌림), 다르면 version_no + 1 행을 만든다. 적재기를 거치지 않고 수동으로 넣은 행만 NULL (12/12, 설계 13장 34번)';

COMMENT ON COLUMN "card_version"."extracted_json" IS 'LLM이 뽑은 원본 JSON. 12/12 결정(설계 13장 33번)으로 DRAFT는 저장소·DB에 넣지 않아 MVP에서는 비워 둠(정확도는 정답지 13장으로 I3에서 측정). 칼럼 정리는 MVP 이후';

COMMENT ON COLUMN "card_version"."annual_fee_detail" IS '카드 JSON annual_fee 배열 그대로(브랜드별 total·base·affiliate·family_card). 12/12: 연회비 미확인 카드는 적재하지 않음 → 비어 있지 않은 배열이고 모든 항목에 0 이상 정수 total이 있어야 함(CK_card_version_annual_fee_detail). 적용 연회비 = total 최댓값';

COMMENT ON COLUMN "card_version"."annual_fee_domestic" IS '국내전용 브랜드 중 최저 total(목록 표시용). NULL은 국내전용 브랜드가 없다는 뜻이며 미확인이 아님(미확인 카드는 적재하지 않음, 12/12)';

COMMENT ON COLUMN "card_version"."annual_fee_overseas" IS '해외겸용 브랜드 중 최저 total(목록 표시용). NULL은 해외겸용 브랜드가 없다는 뜻이며 미확인이 아님(미확인 카드는 적재하지 않음, 12/12)';

CREATE TABLE "benefit_payment_method" (
	"payment_method_code"	varchar(30)		NOT NULL,
	"condition_type"	text		NOT NULL,
	"benefit_id"	bigint		NOT NULL
);

COMMENT ON COLUMN "benefit_payment_method"."payment_method_code" IS '결제수단 코드';

COMMENT ON COLUMN "benefit_payment_method"."condition_type" IS '포함 또는 제외';

COMMENT ON COLUMN "benefit_payment_method"."benefit_id" IS '혜택 ID';

CREATE TABLE "profile_payment" (
	"payment_method_code"	varchar(30)		NOT NULL,
	"profile_id"	uuid		NOT NULL,
	"usage_status"	varchar(10)		NOT NULL
);

COMMENT ON COLUMN "profile_payment"."usage_status" IS 'USED(사용) / NOT_USED(사용 안 함). 행이 없으면 미입력(UNKNOWN)';

CREATE TABLE "profile_payment_share" (
	"profile_id"	uuid		NOT NULL,
	"category_code"	varchar(40)		NOT NULL,
	"payment_method_code"	varchar(30)		NOT NULL,
	"share_pct"	smallint		NOT NULL
);

COMMENT ON TABLE "profile_payment_share" IS '상세 추천: 업종별 결제수단 결제 비중. (profile_id, category_code)별 합계 100 이하는 서버에서 검사';

COMMENT ON COLUMN "profile_payment_share"."share_pct" IS '비중(%) 0~100';

COMMENT ON COLUMN "profile_payment"."payment_method_code" IS 'payment_method 외래키';

CREATE TABLE "card_issuer" (
	"issuer_code"	varchar(20)		NOT NULL,
	"name_ko"	varchar(50)		NOT NULL,
	"sort_order"	integer	DEFAULT 0	NOT NULL,
	"is_active"	boolean	DEFAULT true	NOT NULL,
	"created_at"	timestamptz	DEFAULT now()	NOT NULL,
	"updated_at"	timestamptz	DEFAULT now()	NOT NULL
);

COMMENT ON COLUMN "card_issuer"."issuer_code" IS '카드사 코드. 대문자·숫자·_ 만 허용 (CHECK)';

COMMENT ON COLUMN "card_issuer"."name_ko" IS '카드사 한글 이름';

COMMENT ON COLUMN "card_issuer"."sort_order" IS '정렬 순서';

COMMENT ON COLUMN "card_issuer"."is_active" IS '사용 여부. 행은 지우지 않고 false로 끔';

COMMENT ON COLUMN "card_issuer"."created_at" IS '생성 시각';

COMMENT ON COLUMN "card_issuer"."updated_at" IS '수정 시각. set_updated_at 트리거로 갱신';

CREATE TABLE "category" (
	"category_code"	varchar(40)		NOT NULL,
	"name_ko"	varchar(50)		NOT NULL,
	"kind"	varchar(10)		NOT NULL,
	"parent_code"	varchar(40)		NULL,
	"sort_order"	integer	DEFAULT 0	NOT NULL,
	"is_active"	boolean	DEFAULT true	NOT NULL,
	"description"	text		NULL,
	"created_at"	timestamptz	DEFAULT now()	NOT NULL,
	"updated_at"	timestamptz	DEFAULT now()	NOT NULL
);

COMMENT ON COLUMN "category"."category_code" IS '공통 업종 코드. 대문자·숫자·_ 만 허용 (CHECK)';

COMMENT ON COLUMN "category"."name_ko" IS '업종 한글 이름';

COMMENT ON COLUMN "category"."kind" IS '허용값: SPEND, GROUP, EXCLUSION (CHECK)';

COMMENT ON COLUMN "category"."parent_code" IS '상위 업종 코드. 자기 자신 불가(CHECK), 부모는 GROUP이어야 함(서버 검사)';

COMMENT ON COLUMN "category"."sort_order" IS '정렬 순서';

COMMENT ON COLUMN "category"."is_active" IS '사용 여부';

COMMENT ON COLUMN "category"."description" IS '설명';

COMMENT ON COLUMN "category"."created_at" IS '생성 시각';

COMMENT ON COLUMN "category"."updated_at" IS '수정 시각. set_updated_at 트리거로 갱신';

CREATE TABLE "category_map" (
	"term"	varchar(100)		NOT NULL,
	"issuer_code"	varchar(20)		NOT NULL,
	"category_code"	varchar(40)		NOT NULL,
	"note"	text		NULL,
	"source_example"	text		NULL,
	"created_at"	timestamptz	DEFAULT now()	NOT NULL,
	"updated_at"	timestamptz	DEFAULT now()	NOT NULL
);

COMMENT ON COLUMN "category_map"."term" IS '설명서에 적힌 업종 용어 그대로';

COMMENT ON COLUMN "category_map"."issuer_code" IS '카드사 코드';

COMMENT ON COLUMN "category_map"."category_code" IS '대응하는 공통 업종 코드';

COMMENT ON COLUMN "category_map"."note" IS '범위 메모 (예: 아파트 관리비 제외)';

COMMENT ON COLUMN "category_map"."source_example" IS '이 용어가 나온 설명서 (예: 신한 Point Plan+ p.3)';

COMMENT ON COLUMN "category_map"."created_at" IS '생성 시각';

COMMENT ON COLUMN "category_map"."updated_at" IS '수정 시각. set_updated_at 트리거로 갱신';

CREATE TABLE "payment_method" (
	"payment_method_code"	varchar(30)		NOT NULL,
	"name_ko"	varchar(50)		NOT NULL,
	"kind"	varchar(10)		NOT NULL,
	"issuer_code"	varchar(20)		NULL,
	"show_in_profile"	boolean	DEFAULT true	NOT NULL,
	"sort_order"	integer	DEFAULT 0	NOT NULL,
	"is_active"	boolean	DEFAULT true	NOT NULL,
	"created_at"	timestamptz	DEFAULT now()	NOT NULL,
	"updated_at"	timestamptz	DEFAULT now()	NOT NULL
);

COMMENT ON COLUMN "payment_method"."payment_method_code" IS '결제수단 코드. 대문자·숫자·_ 만 허용 (CHECK)';

COMMENT ON COLUMN "payment_method"."name_ko" IS '결제수단 한글 이름';

COMMENT ON COLUMN "payment_method"."kind" IS '허용값: SIMPLE_PAY, GROUP, OTHER (CHECK). 실물카드 코드는 두지 않음(12/12)';

COMMENT ON COLUMN "payment_method"."issuer_code" IS '카드사 앱페이면 운영 카드사 (SOL_PAY → SHINHAN), 아니면 NULL';

COMMENT ON COLUMN "payment_method"."show_in_profile" IS '프로필 입력 화면 노출 여부 (GROUP은 false)';

COMMENT ON COLUMN "payment_method"."sort_order" IS '정렬 순서';

COMMENT ON COLUMN "payment_method"."is_active" IS '사용 여부';

COMMENT ON COLUMN "payment_method"."created_at" IS '생성 시각';

COMMENT ON COLUMN "payment_method"."updated_at" IS '수정 시각. set_updated_at 트리거로 갱신';

CREATE TABLE "reward_program" (
	"program_code"	varchar(40)		NOT NULL,
	"reward_type"	varchar(10)		NOT NULL,
	"name_ko"	varchar(50)		NOT NULL,
	"issuer_code"	varchar(20)		NULL,
	"krw_value"	numeric(10, 4)	DEFAULT 1.0	NOT NULL,
	"basis"	text		NOT NULL,
	"later_note"	text		NULL,
	"created_at"	timestamptz	DEFAULT now()	NOT NULL,
	"updated_at"	timestamptz	DEFAULT now()	NOT NULL
);

COMMENT ON COLUMN "reward_program"."program_code" IS '포인트·마일리지 코드. 대문자·숫자·_ 만 허용 (CHECK)';

COMMENT ON COLUMN "reward_program"."reward_type" IS '허용값: POINT, MILEAGE (CHECK)';

COMMENT ON COLUMN "reward_program"."name_ko" IS '프로그램 한글 이름';

COMMENT ON COLUMN "reward_program"."issuer_code" IS '카드사 포인트면 그 카드사, 항공 마일 등은 NULL';

COMMENT ON COLUMN "reward_program"."krw_value" IS '1단위당 원화 환산 비율 (0 초과 CHECK). MVP는 전부 1.0';

COMMENT ON COLUMN "reward_program"."basis" IS '비율 근거 (예: MVP 1:1 일괄)';

COMMENT ON COLUMN "reward_program"."later_note" IS '나중에 정할 것 메모';

COMMENT ON COLUMN "reward_program"."created_at" IS '생성 시각';

COMMENT ON COLUMN "reward_program"."updated_at" IS '수정 시각. set_updated_at 트리거로 갱신';



-- =====================================================================
-- 아래부터 제약조건 (ERDCloud 내보내기와 같은 형식: ALTER TABLE ... ADD CONSTRAINT)
-- 실제 DB 생성용. ERDCloud 가져오기용(PK·FK만)과 달리 UNIQUE·CHECK·ON DELETE·복합 FK 포함
-- =====================================================================

ALTER TABLE "card_issuer" ADD CONSTRAINT "PK_CARD_ISSUER" PRIMARY KEY ("issuer_code");
ALTER TABLE "category" ADD CONSTRAINT "PK_CATEGORY" PRIMARY KEY ("category_code");
ALTER TABLE "category_map" ADD CONSTRAINT "PK_CATEGORY_MAP" PRIMARY KEY ("issuer_code", "term", "category_code");
ALTER TABLE "payment_method" ADD CONSTRAINT "PK_PAYMENT_METHOD" PRIMARY KEY ("payment_method_code");
ALTER TABLE "reward_program" ADD CONSTRAINT "PK_REWARD_PROGRAM" PRIMARY KEY ("program_code");
ALTER TABLE "card" ADD CONSTRAINT "PK_CARD" PRIMARY KEY ("card_id");
ALTER TABLE "card_version" ADD CONSTRAINT "PK_CARD_VERSION" PRIMARY KEY ("version_id");
ALTER TABLE "card_benefit" ADD CONSTRAINT "PK_CARD_BENEFIT" PRIMARY KEY ("benefit_id");
ALTER TABLE "benefit_target" ADD CONSTRAINT "PK_BENEFIT_TARGET" PRIMARY KEY ("target_id");
ALTER TABLE "benefit_payment_method" ADD CONSTRAINT "PK_BENEFIT_PAYMENT_METHOD" PRIMARY KEY ("benefit_id", "payment_method_code");
ALTER TABLE "member" ADD CONSTRAINT "PK_MEMBER" PRIMARY KEY ("member_id");
ALTER TABLE "profile" ADD CONSTRAINT "PK_PROFILE" PRIMARY KEY ("profile_id");
ALTER TABLE "profile_spend" ADD CONSTRAINT "PK_PROFILE_SPEND" PRIMARY KEY ("profile_id", "category_code");
ALTER TABLE "profile_payment" ADD CONSTRAINT "PK_PROFILE_PAYMENT" PRIMARY KEY ("profile_id", "payment_method_code");
ALTER TABLE "profile_payment_share" ADD CONSTRAINT "PK_PROFILE_PAYMENT_SHARE" PRIMARY KEY ("profile_id", "category_code", "payment_method_code");
ALTER TABLE "recommendation" ADD CONSTRAINT "PK_RECOMMENDATION" PRIMARY KEY ("recommendation_id");
ALTER TABLE "recommendation_item" ADD CONSTRAINT "PK_RECOMMENDATION_ITEM" PRIMARY KEY ("item_id");

-- UNIQUE
ALTER TABLE "card_version" ADD CONSTRAINT "UQ_card_version_card_version_no" UNIQUE ("card_id", "version_no");
ALTER TABLE "card_version" ADD CONSTRAINT "UQ_card_version_id_card" UNIQUE ("version_id", "card_id");  -- 복합 FK 대상
ALTER TABLE "card_benefit" ADD CONSTRAINT "UQ_card_benefit_version_code" UNIQUE ("version_id", "benefit_code");
ALTER TABLE "recommendation_item" ADD CONSTRAINT "UQ_recommendation_item_rank" UNIQUE ("recommendation_id", "list_type", "rank_order");

-- C 공통 코드 내부
ALTER TABLE "category" ADD CONSTRAINT "FK_category_TO_category_1" FOREIGN KEY ("parent_code") REFERENCES "category" ("category_code");
ALTER TABLE "category_map" ADD CONSTRAINT "FK_card_issuer_TO_category_map_1" FOREIGN KEY ("issuer_code") REFERENCES "card_issuer" ("issuer_code");
ALTER TABLE "category_map" ADD CONSTRAINT "FK_category_TO_category_map_1" FOREIGN KEY ("category_code") REFERENCES "category" ("category_code");
ALTER TABLE "payment_method" ADD CONSTRAINT "FK_card_issuer_TO_payment_method_1" FOREIGN KEY ("issuer_code") REFERENCES "card_issuer" ("issuer_code");
ALTER TABLE "reward_program" ADD CONSTRAINT "FK_card_issuer_TO_reward_program_1" FOREIGN KEY ("issuer_code") REFERENCES "card_issuer" ("issuer_code");

-- B 카드
ALTER TABLE "card" ADD CONSTRAINT "FK_card_issuer_TO_card_1" FOREIGN KEY ("issuer_code") REFERENCES "card_issuer" ("issuer_code");
ALTER TABLE "card_version" ADD CONSTRAINT "FK_card_TO_card_version_1" FOREIGN KEY ("card_id") REFERENCES "card" ("card_id");
-- 순환 FK: card_version이 card를 참조하므로 card 쪽은 마지막에 추가. (current_version_id, card_id) 복합으로 걸어 다른 카드의 버전을 가리키지 못하게 함
ALTER TABLE "card" ADD CONSTRAINT "FK_card_version_TO_card_1" FOREIGN KEY ("current_version_id", "card_id") REFERENCES "card_version" ("version_id", "card_id");
ALTER TABLE "card_benefit" ADD CONSTRAINT "FK_card_version_TO_card_benefit_1" FOREIGN KEY ("version_id") REFERENCES "card_version" ("version_id") ON DELETE CASCADE;
ALTER TABLE "card_benefit" ADD CONSTRAINT "FK_reward_program_TO_card_benefit_1" FOREIGN KEY ("reward_program_code") REFERENCES "reward_program" ("program_code");
ALTER TABLE "benefit_target" ADD CONSTRAINT "FK_card_benefit_TO_benefit_target_1" FOREIGN KEY ("benefit_id") REFERENCES "card_benefit" ("benefit_id") ON DELETE CASCADE;
ALTER TABLE "benefit_target" ADD CONSTRAINT "FK_category_TO_benefit_target_1" FOREIGN KEY ("category_code") REFERENCES "category" ("category_code");
ALTER TABLE "benefit_payment_method" ADD CONSTRAINT "FK_card_benefit_TO_benefit_payment_method_1" FOREIGN KEY ("benefit_id") REFERENCES "card_benefit" ("benefit_id") ON DELETE CASCADE;
ALTER TABLE "benefit_payment_method" ADD CONSTRAINT "FK_payment_method_TO_benefit_payment_method_1" FOREIGN KEY ("payment_method_code") REFERENCES "payment_method" ("payment_method_code");

-- D 프로필·추천
ALTER TABLE "profile" ADD CONSTRAINT "FK_member_TO_profile_1" FOREIGN KEY ("member_id") REFERENCES "member" ("member_id") ON DELETE SET NULL;
ALTER TABLE "profile_spend" ADD CONSTRAINT "FK_profile_TO_profile_spend_1" FOREIGN KEY ("profile_id") REFERENCES "profile" ("profile_id") ON DELETE CASCADE;
ALTER TABLE "profile_spend" ADD CONSTRAINT "FK_category_TO_profile_spend_1" FOREIGN KEY ("category_code") REFERENCES "category" ("category_code");
ALTER TABLE "profile_payment" ADD CONSTRAINT "FK_profile_TO_profile_payment_1" FOREIGN KEY ("profile_id") REFERENCES "profile" ("profile_id") ON DELETE CASCADE;
ALTER TABLE "profile_payment" ADD CONSTRAINT "FK_payment_method_TO_profile_payment_1" FOREIGN KEY ("payment_method_code") REFERENCES "payment_method" ("payment_method_code");
ALTER TABLE "profile_payment_share" ADD CONSTRAINT "FK_profile_TO_profile_payment_share_1" FOREIGN KEY ("profile_id") REFERENCES "profile" ("profile_id") ON DELETE CASCADE;
ALTER TABLE "profile_payment_share" ADD CONSTRAINT "FK_category_TO_profile_payment_share_1" FOREIGN KEY ("category_code") REFERENCES "category" ("category_code");
ALTER TABLE "profile_payment_share" ADD CONSTRAINT "FK_payment_method_TO_profile_payment_share_1" FOREIGN KEY ("payment_method_code") REFERENCES "payment_method" ("payment_method_code");
ALTER TABLE "recommendation" ADD CONSTRAINT "FK_profile_TO_recommendation_1" FOREIGN KEY ("profile_id") REFERENCES "profile" ("profile_id") ON DELETE CASCADE;
ALTER TABLE "recommendation_item" ADD CONSTRAINT "FK_recommendation_TO_recommendation_item_1" FOREIGN KEY ("recommendation_id") REFERENCES "recommendation" ("recommendation_id") ON DELETE CASCADE;
ALTER TABLE "recommendation_item" ADD CONSTRAINT "FK_card_TO_recommendation_item_1" FOREIGN KEY ("card_id") REFERENCES "card" ("card_id");
-- (card_version_id, card_id) 복합 FK: 추천 항목의 버전이 같은 카드의 버전인지 DB가 보장
ALTER TABLE "recommendation_item" ADD CONSTRAINT "FK_card_version_TO_recommendation_item_1" FOREIGN KEY ("card_version_id", "card_id") REFERENCES "card_version" ("version_id", "card_id");

-- CHECK (C 공통 코드는 v0.2와 동일, 나머지는 칼럼 코멘트에 적힌 허용값)
ALTER TABLE "card_issuer" ADD CONSTRAINT "CK_card_issuer_code" CHECK ("issuer_code" ~ '^[A-Z0-9_]+$');
ALTER TABLE "category" ADD CONSTRAINT "CK_category_code" CHECK ("category_code" ~ '^[A-Z0-9_]+$');
ALTER TABLE "category" ADD CONSTRAINT "CK_category_kind" CHECK ("kind" IN ('SPEND', 'GROUP', 'EXCLUSION'));
ALTER TABLE "category" ADD CONSTRAINT "CK_category_no_self_parent" CHECK ("parent_code" IS NULL OR "parent_code" <> "category_code");
ALTER TABLE "payment_method" ADD CONSTRAINT "CK_payment_method_code" CHECK ("payment_method_code" ~ '^[A-Z0-9_]+$');
ALTER TABLE "payment_method" ADD CONSTRAINT "CK_payment_method_kind" CHECK ("kind" IN ('SIMPLE_PAY', 'GROUP', 'OTHER'));
ALTER TABLE "reward_program" ADD CONSTRAINT "CK_reward_program_code" CHECK ("program_code" ~ '^[A-Z0-9_]+$');
ALTER TABLE "reward_program" ADD CONSTRAINT "CK_reward_program_type" CHECK ("reward_type" IN ('POINT', 'MILEAGE'));
ALTER TABLE "reward_program" ADD CONSTRAINT "CK_reward_program_krw_value" CHECK ("krw_value" > 0);
ALTER TABLE "card" ADD CONSTRAINT "CK_card_type" CHECK ("card_type" IN ('CREDIT', 'CHECK'));
ALTER TABLE "card_version" ADD CONSTRAINT "CK_card_version_review_status" CHECK ("review_status" IN ('DRAFT', 'REVIEWED'));
ALTER TABLE "card_version" ADD CONSTRAINT "CK_card_version_version_no" CHECK ("version_no" >= 1);
ALTER TABLE "card_version" ADD CONSTRAINT "CK_card_version_source_hash" CHECK ("source_hash" IS NULL OR "source_hash" ~ '^[0-9a-f]{64}$');  -- 12/12 (13장 34번)
-- 12/12: 연회비 미확인(null·빠짐) 카드는 적재 거부
ALTER TABLE "card_version" ADD CONSTRAINT "CK_card_version_annual_fee_detail" CHECK (
	CASE WHEN jsonb_typeof("annual_fee_detail") = 'array'
	     THEN jsonb_array_length("annual_fee_detail") >= 1
	          AND NOT jsonb_path_exists("annual_fee_detail", '$[*] ? (!(exists(@.total)) || @.total.type() != "number" || @.total < 0)')
	     ELSE false END);
ALTER TABLE "card_version" ADD CONSTRAINT "CK_card_version_annual_fee_nonneg" CHECK (
	("annual_fee_domestic" IS NULL OR "annual_fee_domestic" >= 0) AND ("annual_fee_overseas" IS NULL OR "annual_fee_overseas" >= 0));
ALTER TABLE "profile" ADD CONSTRAINT "CK_profile_age" CHECK ("profile_age" >= 0);
ALTER TABLE "profile" ADD CONSTRAINT "CK_profile_month_spend" CHECK ("month_spend" >= 1); -- 12/12: 이전 >= 0 (13장 30번)
ALTER TABLE "profile_spend" ADD CONSTRAINT "CK_profile_spend_nonneg" CHECK ("pay_count" >= 0 AND "pay_amount" >= 0);
ALTER TABLE "profile_spend" ADD CONSTRAINT "CK_profile_spend_count_min" CHECK ("pay_count" >= 1); -- 12/12: 건수 필수, 0 거부
ALTER TABLE "profile_spend" ADD CONSTRAINT "CK_profile_spend_amount_min" CHECK ("pay_amount" >= 1); -- 12/12: 금액 0원 행 거부(선택 해제로 처리)
-- 12/10: 입력 상한 월 1억 원(설계 문서 13장 7번). 프론트·서버 400 검증의 마지막 방어선
ALTER TABLE "profile" ADD CONSTRAINT "CK_profile_month_spend_max" CHECK ("month_spend" <= 100000000);
ALTER TABLE "profile_spend" ADD CONSTRAINT "CK_profile_spend_amount_max" CHECK ("pay_amount" <= 100000000);
ALTER TABLE "recommendation_item" ADD CONSTRAINT "CK_recommendation_item_rank" CHECK ("rank_order" >= 1);
-- v2 (12/8~12/9 확정 변경)
ALTER TABLE "recommendation" ADD CONSTRAINT "CK_recommendation_mode" CHECK ("mode" IN ('SIMPLE', 'DETAILED'));
ALTER TABLE "recommendation" ADD CONSTRAINT "CK_recommendation_card_type" CHECK ("card_type" IN ('CREDIT', 'CHECK', 'ALL'));
ALTER TABLE "recommendation_item" ADD CONSTRAINT "CK_recommendation_item_list_type" CHECK ("list_type" IN ('GENERAL_WITH_REWARD', 'GENERAL_CASH_ONLY', 'AIRLINE'));
ALTER TABLE "recommendation_item" ADD CONSTRAINT "CK_recommendation_item_amounts" CHECK ("krw_benefit" >= 0 AND "reward_benefit" >= 0 AND "annual_fee_applied" >= 0);
-- result_benefit은 목록 기준과 맞아야 함 (원화만 목록이면 원화 합계, 나머지는 원화 + 환산 합계)
ALTER TABLE "recommendation_item" ADD CONSTRAINT "CK_recommendation_item_result" CHECK (
    ("list_type" = 'GENERAL_CASH_ONLY' AND "result_benefit" = "krw_benefit")
    OR ("list_type" <> 'GENERAL_CASH_ONLY' AND "result_benefit" = "krw_benefit" + "reward_benefit"));
ALTER TABLE "recommendation_item" ADD CONSTRAINT "CK_recommendation_item_display_summary" CHECK (jsonb_typeof("display_summary") = 'object');
ALTER TABLE "profile_payment" ADD CONSTRAINT "CK_profile_payment_usage_status" CHECK ("usage_status" IN ('USED', 'NOT_USED'));
ALTER TABLE "profile_payment_share" ADD CONSTRAINT "CK_profile_payment_share_pct" CHECK ("share_pct" BETWEEN 0 AND 100);
-- D6 ① condition_type 허용값 (12/9 확정)
ALTER TABLE "benefit_payment_method" ADD CONSTRAINT "CK_bpm_condition_type" CHECK ("condition_type" IN ('INCLUDE', 'EXCLUDE'));
-- D6 ③ card_benefit CHECK (12/9 확정). 허용값은 카드 JSON 스키마 v0.3/v0.4 enum과 같음
ALTER TABLE "card_benefit" ADD CONSTRAINT "CK_card_benefit_kind" CHECK ("kind" IN ('DISCOUNT', 'POINT', 'MILEAGE', 'CASHBACK', 'FEE_WAIVER'));
ALTER TABLE "card_benefit" ADD CONSTRAINT "CK_card_benefit_unit_type" CHECK ("unit_type" IN ('KRW', 'POINT', 'MILEAGE'));
ALTER TABLE "card_benefit" ADD CONSTRAINT "CK_card_benefit_evaluability" CHECK ("evaluability" IN ('CALCULABLE', 'NEEDS_TX_DETAIL', 'USER_ACTION', 'NOT_CALCULABLE'));
-- 혜택 종류와 단위의 짝: 할인·캐시백·수수료 면제는 원화, 포인트는 포인트, 마일리지는 마일 (정답지 13장 87개 혜택 모두 이 짝)
ALTER TABLE "card_benefit" ADD CONSTRAINT "CK_card_benefit_kind_unit" CHECK (
    ("kind" IN ('DISCOUNT', 'CASHBACK', 'FEE_WAIVER') AND "unit_type" = 'KRW')
    OR ("kind" = 'POINT' AND "unit_type" = 'POINT')
    OR ("kind" = 'MILEAGE' AND "unit_type" = 'MILEAGE'));
-- 원화 혜택은 보상 프로그램이 없고, 포인트·마일리지 혜택은 반드시 있음 (환산값을 reward_program에서 찾기 위해)
ALTER TABLE "card_benefit" ADD CONSTRAINT "CK_card_benefit_reward_program" CHECK (
    ("unit_type" = 'KRW' AND "reward_program_code" IS NULL)
    OR ("unit_type" <> 'KRW' AND "reward_program_code" IS NOT NULL));
ALTER TABLE "card_benefit" ADD CONSTRAINT "CK_card_benefit_rule_object" CHECK (jsonb_typeof("rule") = 'object');
ALTER TABLE "card_benefit" ADD CONSTRAINT "CK_card_benefit_text" CHECK (length(btrim("benefit_code")) > 0 AND length(btrim("label")) > 0 AND length(btrim("raw_text")) > 0);

-- D6 ② 대리키 ID는 모두 bigint GENERATED ALWAYS AS IDENTITY (12/9 확정)
-- 적재기가 원래 ID를 그대로 넣어야 할 때는 INSERT ... OVERRIDING SYSTEM VALUE 사용
ALTER TABLE "card_version" ALTER COLUMN "version_id" ADD GENERATED ALWAYS AS IDENTITY;
ALTER TABLE "card_benefit" ALTER COLUMN "benefit_id" ADD GENERATED ALWAYS AS IDENTITY;
ALTER TABLE "benefit_target" ALTER COLUMN "target_id" ADD GENERATED ALWAYS AS IDENTITY;
ALTER TABLE "member" ALTER COLUMN "member_id" ADD GENERATED ALWAYS AS IDENTITY;
ALTER TABLE "recommendation" ALTER COLUMN "recommendation_id" ADD GENERATED ALWAYS AS IDENTITY;
ALTER TABLE "recommendation_item" ALTER COLUMN "item_id" ADD GENERATED ALWAYS AS IDENTITY;

-- FK 조회용 인덱스 (PK 앞자리와 겹치지 않는 FK 칼럼)
CREATE INDEX "IX_profile_owner_token" ON "profile" ("owner_token");
CREATE INDEX "IX_profile_member_id" ON "profile" ("member_id");
-- 90일 파기 cron용(인프라, 매일 03:00 KST): DELETE FROM profile WHERE member_id IS NULL AND last_used_at < now() - interval '90 days' (12/12, 설계 8.6)
CREATE INDEX "IX_profile_last_used_guest" ON "profile" ("last_used_at") WHERE "member_id" IS NULL;
CREATE INDEX "IX_card_issuer_code" ON "card" ("issuer_code");
CREATE INDEX "IX_card_benefit_reward_program" ON "card_benefit" ("reward_program_code");
CREATE INDEX "IX_benefit_target_benefit_id" ON "benefit_target" ("benefit_id");
CREATE INDEX "IX_benefit_target_category" ON "benefit_target" ("category_code");
CREATE INDEX "IX_bpm_payment_method" ON "benefit_payment_method" ("payment_method_code");
CREATE INDEX "IX_profile_spend_category" ON "profile_spend" ("category_code");
CREATE INDEX "IX_profile_payment_method" ON "profile_payment" ("payment_method_code");
CREATE INDEX "IX_profile_payment_share_category" ON "profile_payment_share" ("category_code");
CREATE INDEX "IX_profile_payment_share_method" ON "profile_payment_share" ("payment_method_code");
CREATE INDEX "IX_recommendation_profile" ON "recommendation" ("profile_id");
CREATE INDEX "IX_recommendation_item_card_version" ON "recommendation_item" ("card_version_id", "card_id");
CREATE INDEX "IX_category_parent" ON "category" ("parent_code");
CREATE INDEX "IX_category_map_category" ON "category_map" ("category_code");

-- updated_at 자동 갱신 (C DDL v0.2와 같은 함수)
CREATE OR REPLACE FUNCTION set_updated_at() RETURNS trigger AS $$
BEGIN
    NEW.updated_at := now();
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;
CREATE TRIGGER trg_card_issuer_updated BEFORE UPDATE ON "card_issuer" FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE TRIGGER trg_category_updated BEFORE UPDATE ON "category" FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE TRIGGER trg_category_map_updated BEFORE UPDATE ON "category_map" FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE TRIGGER trg_payment_method_updated BEFORE UPDATE ON "payment_method" FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE TRIGGER trg_reward_program_updated BEFORE UPDATE ON "reward_program" FOR EACH ROW EXECUTE FUNCTION set_updated_at();
CREATE TRIGGER trg_card_version_updated BEFORE UPDATE ON "card_version" FOR EACH ROW EXECUTE FUNCTION set_updated_at();
