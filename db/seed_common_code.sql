-- =====================================================================
-- 핀알래 ERD · C 공통 코드 DDL 초안 v0.4 (PostgreSQL 16 기준)
-- v0.4 (12/10): 환산 기준 변경. 항공 마일(SKYPASS)도 1원으로, 모든 포인트·마일리지 1:1 일괄
-- v0.3 (12/9): 환산 기준 확정 반영. 포인트·항공 외 마일 1원, 항공 마일(SKYPASS) 15원
-- v0.2 (12/6): PREV_MONTH_SPEND를 category에서 뺌. 이용액 합계 기준 혜택은
--              card_benefit.rule의 calc.basis(PREV_MONTH_TOTAL / CURRENT_MONTH_TOTAL)로 표현
-- 대상 테이블: card_issuer, category, category_map, payment_method, reward_program
-- 근거: 12/5 회의록 결정 사항 + 자료 조사의 카드 스키마 v0.3 enum 목록
--
-- 가정(다음 회의 "공통 규칙"에서 바뀔 수 있음)
--   * 이름 규칙: snake_case, 코드 값은 대문자 + 숫자 + _ (예: CAFE, SOL_PAY)
--   * 코드 테이블의 PK는 문자열 코드 그대로 (카드 JSON이 같은 문자열을 쓰므로)
-- 이 파일은 INSERT만 담는다. 테이블 정의는 db/schema.sql이 기준.

INSERT INTO card_issuer (issuer_code, name_ko, sort_order) VALUES
    ('SHINHAN', '신한카드', 1), ('SAMSUNG', '삼성카드', 2), ('HYUNDAI', '현대카드', 3),
    ('KB', 'KB국민카드', 4),   ('LOTTE', '롯데카드', 5),   ('WOORI', '우리카드', 6),
    ('HANA', '하나카드', 7),   ('BC', 'BC카드', 8),       ('NH', 'NH농협카드', 9),
    ('IBK', 'IBK기업은행', 10), ('KDB', 'KDB산업은행', 11), ('OTHER', '기타', 99);

INSERT INTO category (category_code, name_ko, kind, parent_code, sort_order) VALUES
    ('ALL',              '전체(국내·해외)',  'GROUP', NULL,  0),
    ('ALL_DOMESTIC',     '국내 전체',        'GROUP', 'ALL', 1),
    ('OVERSEAS',         '해외',             'GROUP', 'ALL', 2);

INSERT INTO category (category_code, name_ko, kind, parent_code, sort_order) VALUES
    ('CAFE', '카페', 'SPEND', 'ALL_DOMESTIC', 10),
    ('RESTAURANT', '음식점', 'SPEND', 'ALL_DOMESTIC', 11),
    ('DELIVERY_APP', '배달앱', 'SPEND', 'ALL_DOMESTIC', 12),
    ('CONVENIENCE', '편의점', 'SPEND', 'ALL_DOMESTIC', 13),
    ('MART', '대형마트', 'SPEND', 'ALL_DOMESTIC', 14),
    ('SUPERMARKET_SSM', '기업형 슈퍼마켓', 'SPEND', 'ALL_DOMESTIC', 15),
    ('DEPARTMENT', '백화점', 'SPEND', 'ALL_DOMESTIC', 16),
    ('OUTLET', '아울렛', 'SPEND', 'ALL_DOMESTIC', 17),
    ('VARIETY_STORE', '생활용품점', 'SPEND', 'ALL_DOMESTIC', 18),
    ('FASHION', '패션', 'SPEND', 'ALL_DOMESTIC', 19),
    ('ONLINE_SHOPPING', '온라인 쇼핑', 'SPEND', 'ALL_DOMESTIC', 20),
    ('BOOKSTORE', '서점', 'SPEND', 'ALL_DOMESTIC', 21),
    ('PERFORMANCE_TICKET', '공연·예매', 'SPEND', 'ALL_DOMESTIC', 22),
    ('BOTTLE_SHOP', '주류 전문점', 'SPEND', 'ALL_DOMESTIC', 23),
    ('MOVIE', '영화', 'SPEND', 'ALL_DOMESTIC', 24),
    ('THEME_PARK', '테마파크', 'SPEND', 'ALL_DOMESTIC', 25),
    ('FUEL', '주유', 'SPEND', 'ALL_DOMESTIC', 30),
    ('LPG', 'LPG 충전', 'SPEND', 'ALL_DOMESTIC', 31),
    ('EV_CHARGING', '전기차 충전', 'SPEND', 'ALL_DOMESTIC', 32),
    ('CAR_SHARING', '카셰어링', 'SPEND', 'ALL_DOMESTIC', 33),
    ('PARKING', '주차', 'SPEND', 'ALL_DOMESTIC', 34),
    ('TAXI', '택시', 'SPEND', 'ALL_DOMESTIC', 35),
    ('PUBLIC_TRANSIT', '대중교통', 'SPEND', 'ALL_DOMESTIC', 36),
    ('TRAIN', '기차', 'SPEND', 'ALL_DOMESTIC', 37),
    ('EXPRESS_BUS', '고속·시외버스', 'SPEND', 'ALL_DOMESTIC', 38),
    ('HIGHWAY_TOLL', '고속도로 통행료', 'SPEND', 'ALL_DOMESTIC', 39),
    ('CAR_MAINTENANCE', '자동차 정비', 'SPEND', 'ALL_DOMESTIC', 40),
    ('HOSPITAL_PHARMACY', '병원·약국', 'SPEND', 'ALL_DOMESTIC', 50),
    ('VET', '동물병원', 'SPEND', 'ALL_DOMESTIC', 51),
    ('BEAUTY_SALON', '미용실', 'SPEND', 'ALL_DOMESTIC', 52),
    ('LAUNDRY', '세탁소', 'SPEND', 'ALL_DOMESTIC', 53),
    ('FITNESS', '헬스·운동', 'SPEND', 'ALL_DOMESTIC', 54),
    ('TELECOM_MOBILE', '이동통신 요금', 'SPEND', 'ALL_DOMESTIC', 60),
    ('TELECOM_INTERNET', '인터넷 요금', 'SPEND', 'ALL_DOMESTIC', 61),
    ('UTILITY_ELEC', '전기 요금', 'SPEND', 'ALL_DOMESTIC', 62),
    ('UTILITY_GAS', '도시가스 요금', 'SPEND', 'ALL_DOMESTIC', 63),
    ('WATER', '수도 요금', 'SPEND', 'ALL_DOMESTIC', 64),
    ('TV_FEE', 'TV 수신료', 'SPEND', 'ALL_DOMESTIC', 65),
    ('APT_FEE', '아파트 관리비', 'SPEND', 'ALL_DOMESTIC', 66),
    ('RENT', '월세', 'SPEND', 'ALL_DOMESTIC', 67),
    ('DIGITAL_SUBSCRIPTION', '디지털 구독(OTT 등)', 'SPEND', 'ALL_DOMESTIC', 70),
    ('MEMBERSHIP', '멤버십 구독', 'SPEND', 'ALL_DOMESTIC', 71),
    ('EDU_ACADEMY', '학원', 'SPEND', 'ALL_DOMESTIC', 80),
    ('EDU_ONLINE', '온라인 강의', 'SPEND', 'ALL_DOMESTIC', 81),
    ('EDU_STUDY_MATERIAL', '학습지·교재', 'SPEND', 'ALL_DOMESTIC', 82),
    ('HEALTH_FOOD_DELIVERY', '건강식·식단 배송', 'SPEND', 'ALL_DOMESTIC', 83),
    ('TAX', '국세·지방세', 'SPEND', 'ALL_DOMESTIC', 90),
    ('SOCIAL_INSURANCE', '4대 보험료', 'SPEND', 'ALL_DOMESTIC', 91),
    ('PUBLIC_DUES', '기타 공과금', 'SPEND', 'ALL_DOMESTIC', 92),
    ('TUITION_SCHOOL', '초·중·고 납입금', 'SPEND', 'ALL_DOMESTIC', 93),
    ('TUITION_UNIV', '대학 등록금', 'SPEND', 'ALL_DOMESTIC', 94),
    ('KINDERGARTEN', '유치원·어린이집', 'SPEND', 'ALL_DOMESTIC', 95);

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
    ('SKYPASS', 'MILEAGE', '대한항공 스카이패스 마일', NULL, 1.0, 'MVP 1:1 일괄 (12/10 확정, 이전 15원)', '항공권 교환 가치는 1:1보다 클 수 있음. 바꿀 때는 이 행의 krw_value만 고치면 됨');

INSERT INTO category_map (issuer_code, term, category_code, note, source_example) VALUES
    ('SHINHAN', '커피전문점', 'CAFE', NULL, '예시'),
    ('SHINHAN', '배달앱', 'DELIVERY_APP', NULL, '신한 Point Plan+ (주말 외식비)');
