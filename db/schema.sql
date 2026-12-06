-- =====================================================================
-- 핀알래 MVP 통합 DDL (PostgreSQL 16 실행용) · 2026-12-06
-- 테이블·칼럼·타입은 팀 최종본(핀알래MVP.sql) 그대로. 아래쪽에 PK·FK·UNIQUE·CHECK·인덱스·트리거 추가
-- ERDCloud 가져오기에는 erdcloud_import_with_relations.sql 을 쓸 것
-- =====================================================================

CREATE TABLE "card" (
	"card_id"	varchar(60)		NOT NULL,
	"issuer_code"	varchar(20)		NOT NULL,
	"name"	text		NOT NULL,
	"card_type"	text		NOT NULL,
	"current_version_id"	bigint		NULL
);

COMMENT ON COLUMN "card"."issuer_code" IS 'C 공통 코드의 card_issuer 기본 키와 FK 연결 예정';

COMMENT ON COLUMN "card"."card_type" IS '허용값: CREDIT, CHECK (DB 생성 시 CHECK 제약조건 추가)';

CREATE TABLE "profile_spend" (
	"profile_id"	uuid		NOT NULL,
	"pay_count"	Integer	DEFAULT 0	NOT NULL,
	"pay_amount"	BigInt	DEFAULT 0	NOT NULL,
	"category_code"	varchar(40)		NOT NULL
);

COMMENT ON COLUMN "profile_spend"."pay_count" IS 'n -> 금액 고려 x';

COMMENT ON COLUMN "profile_spend"."pay_amount" IS '결제건수당 금액';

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
	"recommendation_id"	Integer		NOT NULL,
	"request_time"	timestamptz		NOT NULL,
	"include_reward"	Boolean	DEFAULT false	NOT NULL,
	"profile_id"	uuid		NOT NULL
);

COMMENT ON COLUMN "recommendation"."recommendation_id" IS 'unique';

CREATE TABLE "recommendation_item" (
	"item_id"	Integer		NOT NULL,
	"rank_order"	Integer		NOT NULL,
	"card_id"	varchar(60)		NOT NULL,
	"card_version_id"	bigint		NOT NULL,
	"applied_conditions"	Jsonb		NOT NULL,
	"non_applied_conditions"	Jsonb		NOT NULL,
	"total_benefit"	BigInt		NOT NULL,
	"krw_benefit"	BigInt	DEFAULT 0	NOT NULL,
	"point_benefit"	BigInt	DEFAULT 0	NOT NULL,
	"mileage_benefit"	BigInt	DEFAULT 0	NOT NULL,
	"recommendation_id"	Integer		NOT NULL
);

COMMENT ON COLUMN "recommendation_item"."item_id" IS 'UNIQUE (recommendation_id, rank_order)';

COMMENT ON COLUMN "recommendation_item"."rank_order" IS 'UNIQUE (recommendation_id, rank_order)';

COMMENT ON COLUMN "recommendation_item"."card_id" IS 'card 외래키';

COMMENT ON COLUMN "recommendation_item"."card_version_id" IS '외래키';

COMMENT ON COLUMN "recommendation_item"."point_benefit" IS 'krw 환산';

COMMENT ON COLUMN "recommendation_item"."recommendation_id" IS 'unique';

CREATE TABLE "profile" (
	"profile_id"	uuid		NOT NULL,
	"owner_token"	uuid		NOT NULL,
	"profile_age"	smallint	DEFAULT 0	NOT NULL,
	"is_student"	Boolean	DEFAULT false	NOT NULL,
	"created_time"	timestamptz		NOT NULL,
	"member_id"	bigint		NULL,
	"month_spend"	bigint		NOT NULL
);

COMMENT ON COLUMN "profile"."profile_age" IS '0 -> 관련 혜택 고려 x';

COMMENT ON COLUMN "profile"."is_student" IS 'f -> 성인 처리';

COMMENT ON COLUMN "profile"."created_time" IS '백에서 기록';

COMMENT ON COLUMN "profile"."month_spend" IS '월 총 사용액';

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
	"student_only"	boolean	DEFAULT NULL	NULL,
	"annual_fee_detail"	jsonb		NOT NULL,
	"eligibility_note"	text		NULL,
	"review_notes"	text[]		NULL,
	"rules"	jsonb		NOT NULL,
	"unmodeled"	jsonb	DEFAULT '[]'::jsonb	NOT NULL,
	"extracted_json"	jsonb		NULL,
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
	"profile_id"	uuid		NOT NULL
);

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

COMMENT ON COLUMN "payment_method"."kind" IS '허용값: PHYSICAL, SIMPLE_PAY, GROUP, OTHER (CHECK)';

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
ALTER TABLE "recommendation" ADD CONSTRAINT "PK_RECOMMENDATION" PRIMARY KEY ("recommendation_id");
ALTER TABLE "recommendation_item" ADD CONSTRAINT "PK_RECOMMENDATION_ITEM" PRIMARY KEY ("item_id");

-- UNIQUE
ALTER TABLE "card_version" ADD CONSTRAINT "UQ_card_version_card_version_no" UNIQUE ("card_id", "version_no");
ALTER TABLE "card_version" ADD CONSTRAINT "UQ_card_version_id_card" UNIQUE ("version_id", "card_id");  -- 복합 FK 대상
ALTER TABLE "card_benefit" ADD CONSTRAINT "UQ_card_benefit_version_code" UNIQUE ("version_id", "benefit_code");
ALTER TABLE "recommendation_item" ADD CONSTRAINT "UQ_recommendation_item_rank" UNIQUE ("recommendation_id", "rank_order");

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
ALTER TABLE "payment_method" ADD CONSTRAINT "CK_payment_method_kind" CHECK ("kind" IN ('PHYSICAL', 'SIMPLE_PAY', 'GROUP', 'OTHER'));
ALTER TABLE "reward_program" ADD CONSTRAINT "CK_reward_program_code" CHECK ("program_code" ~ '^[A-Z0-9_]+$');
ALTER TABLE "reward_program" ADD CONSTRAINT "CK_reward_program_type" CHECK ("reward_type" IN ('POINT', 'MILEAGE'));
ALTER TABLE "reward_program" ADD CONSTRAINT "CK_reward_program_krw_value" CHECK ("krw_value" > 0);
ALTER TABLE "card" ADD CONSTRAINT "CK_card_type" CHECK ("card_type" IN ('CREDIT', 'CHECK'));
ALTER TABLE "card_version" ADD CONSTRAINT "CK_card_version_review_status" CHECK ("review_status" IN ('DRAFT', 'REVIEWED'));
ALTER TABLE "card_version" ADD CONSTRAINT "CK_card_version_version_no" CHECK ("version_no" >= 1);
ALTER TABLE "profile" ADD CONSTRAINT "CK_profile_age" CHECK ("profile_age" >= 0);
ALTER TABLE "profile" ADD CONSTRAINT "CK_profile_month_spend" CHECK ("month_spend" >= 0);
ALTER TABLE "profile_spend" ADD CONSTRAINT "CK_profile_spend_nonneg" CHECK ("pay_count" >= 0 AND "pay_amount" >= 0);
ALTER TABLE "recommendation_item" ADD CONSTRAINT "CK_recommendation_item_rank" CHECK ("rank_order" >= 1);
-- 허용값이 아직 정해지지 않아 주석으로만 둠 (값 확정 후 주석 해제)
-- ALTER TABLE "benefit_payment_method" ADD CONSTRAINT "CK_bpm_condition_type" CHECK ("condition_type" IN ('INCLUDE', 'EXCLUDE'));

-- 칼럼 코멘트에 적힌 IDENTITY
ALTER TABLE "card_version" ALTER COLUMN "version_id" ADD GENERATED ALWAYS AS IDENTITY;

-- FK 조회용 인덱스 (PK 앞자리와 겹치지 않는 FK 칼럼)
CREATE INDEX "IX_profile_owner_token" ON "profile" ("owner_token");
CREATE INDEX "IX_profile_member_id" ON "profile" ("member_id");
CREATE INDEX "IX_card_issuer_code" ON "card" ("issuer_code");
CREATE INDEX "IX_card_benefit_reward_program" ON "card_benefit" ("reward_program_code");
CREATE INDEX "IX_benefit_target_benefit_id" ON "benefit_target" ("benefit_id");
CREATE INDEX "IX_benefit_target_category" ON "benefit_target" ("category_code");
CREATE INDEX "IX_bpm_payment_method" ON "benefit_payment_method" ("payment_method_code");
CREATE INDEX "IX_profile_spend_category" ON "profile_spend" ("category_code");
CREATE INDEX "IX_profile_payment_method" ON "profile_payment" ("payment_method_code");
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
