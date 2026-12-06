-- =====================================================================
-- 핀알래 ERD · C 공통 코드 DDL 초안 v0.1 (PostgreSQL 16 기준)
-- 대상 테이블: card_issuer, category, category_map, payment_method, reward_program
-- 근거: 12/5 회의록 결정 사항 + 자료 조사의 카드 스키마 v0.3 enum 목록
--
-- 가정(다음 회의 "공통 규칙"에서 바뀔 수 있음)
--   * 이름 규칙: snake_case, 코드 값은 대문자 + 숫자 + _ (예: CAFE, SOL_PAY)
--   * 코드 테이블의 PK는 문자열 코드 그대로 (카드 JSON이 같은 문자열을 쓰므로)
--   * 값 목록 제한은 PostgreSQL ENUM 타입 대신 CHECK 제약 (값 추가·삭제가 쉬움)
--   * 공통 칼럼: created_at, updated_at (updated_at은 트리거로 갱신)
-- =====================================================================
-- 이 파일은 INSERT만 담는다. 테이블 정의는 db/schema.sql이 기준.

INSERT INTO card_issuer (issuer_code, name_ko, sort_order) VALUES
    ('SHINHAN', '신한카드', 1), ('SAMSUNG', '삼성카드', 2), ('HYUNDAI', '현대카드', 3),
    ('KB', 'KB국민카드', 4),   ('LOTTE', '롯데카드', 5),   ('WOORI', '우리카드', 6),
    ('HANA', '하나카드', 7),   ('BC', 'BC카드', 8),       ('NH', 'NH농협카드', 9),
    ('IBK', 'IBK기업은행', 10), ('KDB', 'KDB산업은행', 11), ('OTHER', '기타', 99);

INSERT INTO category (category_code, name_ko, kind, parent_code, sort_order) VALUES
    ('ALL',              '전체(국내·해외)',  'GROUP', NULL,  0),
    ('ALL_DOMESTIC',     '국내 전체',        'GROUP', 'ALL', 1),
    ('OVERSEAS',         '해외',             'GROUP', 'ALL', 2),
    ('PREV_MONTH_SPEND', '전월 실적 금액',   'GROUP', NULL,  3);

INSERT INTO category (category_code, name_ko, kind, parent_code, sort_order) VALUES
    ('CASH_ADVANCE', '현금서비스', 'EXCLUSION', NULL, 100),
    ('CARD_LOAN', '카드론', 'EXCLUSION', NULL, 101),
    ('ANNUAL_FEE', '연회비', 'EXCLUSION', NULL, 102),
    ('FEES_INTEREST', '각종 수수료·이자', 'EXCLUSION', NULL, 103),
    ('BRAND_FEE', '해외 브랜드 수수료', 'EXCLUSION', NULL, 104),
    ('GIFT_PREPAID_CARD', '상품권·선불카드', 'EXCLUSION', NULL, 105),
    ('VOUCHER_E_MONEY', '바우처·전자화폐 충전', 'EXCLUSION', NULL, 106),
    ('INTEREST_FREE_INSTALLMENT', '무이자 할부', 'EXCLUSION', NULL, 107),
    ('BENEFITED_TX', '할인·적립 받은 거래', 'EXCLUSION', NULL, 108),
    ('OTHER_PROMOTION_TX', '다른 행사 적용 거래', 'EXCLUSION', NULL, 109),
    ('POINT_PAID_PORTION', '포인트로 결제한 금액', 'EXCLUSION', NULL, 110),
    ('CANCELLED_TX', '취소 거래', 'EXCLUSION', NULL, 111),
    ('AUTOPAY_FEE', '자동납부 수수료', 'EXCLUSION', NULL, 112),
    ('SIMPLE_PAY_PG', '간편결제·PG 결제분', 'EXCLUSION', NULL, 113);

INSERT INTO reward_program (program_code, reward_type, name_ko, issuer_code, krw_value, basis, later_note) VALUES
    ('M_POINT', 'POINT', '현대카드 M포인트', 'HYUNDAI', 1.0, 'MVP 1:1 일괄', '사용처에 따라 1P=1원(M몰 등) 또는 2/3원(포인트 전환)'),
    ('MY_SHINHAN_POINT', 'POINT', '신한 마이신한포인트', 'SHINHAN', 1.0, 'MVP 1:1 일괄', '현금 전환 1:1'),
    ('BIG_POINT', 'POINT', '삼성 빅포인트', 'SAMSUNG', 1.0, 'MVP 1:1 일괄', '사용처별로 확인 필요'),
    ('SKYPASS', 'MILEAGE', '대한항공 스카이패스 마일', NULL, 1.0, 'MVP 1:1 일괄', '1:1과 차이가 큰 종류. 기존 정답지는 팀 가정값 15원을 썼음');

INSERT INTO category_map (issuer_code, term, category_code, note, source_example) VALUES
    ('SHINHAN', '커피전문점', 'CAFE', NULL, '예시'),
    ('SHINHAN', '배달앱', 'DELIVERY_APP', NULL, '신한 Point Plan+ (주말 외식비)');
