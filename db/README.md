# db

- `schema.sql`: 기준 스키마(PostgreSQL 16, 17테이블). 스키마를 바꿀 때는 이 파일을 먼저 고친다.
- `seed_common_code.sql`: 공통 코드 INSERT만 담는다(업종, 카드사별 용어 사전, 결제수단, 포인트 종류, 카드사). `schema.sql` 다음에 실행한다.
- `card_version_mapping.md`: 카드 JSON의 필드가 `card_version` 칼럼 어디로 가는지.
- ERDCloud(링크는 노션 참고)는 시각화용이다(12/9 결정). SQL 내보내기에서 FK 등이 제대로 나오지 않아 기준으로 쓰지 않는다.
- 백엔드 저장소 반영: I1에서 두 SQL을 마이그레이션 첫 파일(예: `V1__init.sql`, `V2__seed_common_code.sql`)로 복사한다. 이후 변경은 여기 먼저 고친 뒤 백엔드에 새 마이그레이션으로 넣는다.
- 이력: 12/6 16테이블 → 12/9·12/10 v2, 공통 코드 seed v0.1 → v0.4는 이 폴더의 git 이력으로 볼 수 있다.
