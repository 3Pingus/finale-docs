# 핀알래 인프라 셋업 (CI/CD · DB 마이그레이션 · 모니터링)

> **버전**: v1.11 · **작성**: 2026-12-10 · **최종 수정**: 2026-12-15 · **담당**: 정윤상 (`D5 · I1 · I5 · T3 · P1`)  
> **관련 문서**: `list.md` (팀원 공유용 기술·흐름도) · `architecture.drawio.png` (전체 구성도)  
> **참고 기준**: DDL v2(12/12 `profile.last_used_at`·`IX_profile_last_used_guest` 반영) · 공통 코드 seed v0.6 초안 · `db/card_version_mapping.md` · 카드 스키마 v0.4 · 설계 문서 v0.2.28 · 12/6 리스크·정책 초안  
> **상태 표기**: 확정 기준은 `0장`, 아직 협의가 필요한 항목은 `8장`에 모아 두었습니다. 아래 설정 파일은 **뼈대**이므로 계정 ID·IP·버전은 실제 환경에서 채우고 초기 기동 시 검증합니다.

<details>
<summary>변경 이력 (v1.0 ~ v1.11)</summary>

- `v1.0` (12/10): 초안 작성
- `v1.1` (12/10): 수정 의견 · 인수인계 자료 대조 · `finale-docs` README(저장소 3개 분리) 반영
- `v1.2` (12/11): 검토 반영 (CloudFront Function SPA 라우팅, 호스트 `curl` 헬스 체크, `load-cards` 메모리 상한, Discord 우선, 보관 기간 `7일 (검토필요)`)
- `v1.3` (12/11): 확정 반영 (`infra/app/` S3 경유 동기화, monitoring EC2 CloudWatch Agent, SSM 포트 포워딩, `main` 리뷰 1명 필수, EC2 `t3.small` + Swap 2GB)
- `v1.4` (12/11): 역할 분리 및 `mem_limit` · CloudWatch 파라미터/디멘션 보완
- `v1.5` (12/11): 가독성 개편 (목차 추가, 긴 표 분리, 중복 문구 정리, 파일명 `setup.md` 고정)
- `v1.6` (12/11): 설명 문장을 자연스러운 한국어로 전면 다듬기
- `v1.7` (12/12): 최신 `main`(설계 v0.2.28·seed v0.5) 반영 — 비회원 90일 보관(조회 포함 연장), 매일 03:00 KST 인프라 cron 파기 및 파기 전용 DB 계정(`purge_*`) 추가
- `v1.8` (12/12, 팀장 쪽 수정): `finale-docs` README 규칙과 맞춤 — 브랜치 접두어 4개(`docs/`·`schema/`·`data/`·`tools/`), API 명세 위치 `api/` 확정, LLM 추출 스크립트 위치 `tools/extract/`(README 위치표 추가). 카드 검수·적재 경로 확정 반영(DRAFT는 저장소·DB 밖, 설계 13장 33번), 4.8 ①②(`source_hash`, `current_version_id` NULL 제외) 확정(34번)
- `v1.9` (12/14, 팀장 쪽 수정): 카드 데이터 담당 분담(총정리 9.1) — 적재기(`I5`)를 강석경에서 정윤상으로 옮김(강석경은 리뷰), Flyway 스키마·seed `V` 파일 작성도 정윤상, 추출 스크립트(`I3`)는 김경찬. 담당 표기만 고침(4.8·8장)
- `v1.10` (12/15, 팀장 쪽 수정): 8장 `owner_token` 쿠키 속성 행을 확정으로(`api/spec.md`에 `HttpOnly; Secure; SameSite=Lax; Path=/`, `Domain` 없음 확정), 4.5 `card-data/cards/.gitkeep` 문구 정정(저장소에 없음, 지금은 정답지 13장이 있어 `COPY` 문제 없음)
- `v1.11` (12/15, 팀장 쪽 수정): 참고 기준과 4.5 `V2` 행의 seed 표기를 v0.5 → v0.6 초안으로(카드사별 용어 사전 85행, PR 27·후속)

</details>

## 목차

- [0. 결정 요약](#0-결정-요약)
- [1. 저장소·브랜치 전략과 DB 기준](#1-저장소브랜치-전략과-db-기준)
- [2. AWS 구성](#2-aws-구성)
- [3. 시크릿과 인증](#3-시크릿과-인증)
- [4. CI/CD 파이프라인](#4-cicd-파이프라인)
- [5. 모니터링·로그](#5-모니터링로그)
- [6. 구축 체크리스트 (I1 → T3 → P1)](#6-구축-체크리스트-i1--t3--p1)
- [7. dev DB 초기화 (수동, dev 전용)](#7-dev-db-초기화-수동-dev-전용)
- [8. 남은 결정 (미정 · 협의 필요)](#8-남은-결정-미정--협의-필요)
- [9. 버전 관리 (최신 유지)](#9-버전-관리-최신-유지)
- [10. 개인정보·로그 운영](#10-개인정보로그-운영)

## 0. 결정 요약

| 영역 | 확정 기준 |
|:---|:---|
| **저장소** | **3개 분리**: `finale-docs`(기준 스키마·카드 JSON) / `finale-backend`(가칭) / `finale-frontend`(가칭) |
| **브랜치·보호** | 앱: `feature/* → dev → main` (`main`은 `ci` + **리뷰 1명 필수**, `dev`는 `ci`만 필수)<br>`finale-docs`: `docs/`·`schema/`·`data/`·`tools/` + 주제 → `main` (Squash 병합, README "작업 규칙") |
| **환경** | `dev`(자동 배포) / `prod`(`production` 환경 승인 1회 후 배포) |
| **CI/CD** | GitHub Actions + Docker + ECR + EC2 (AWS 인증 **OIDC**, 배포 **SSM Run Command**, SSH 미사용) |
| **EC2 설정 동기화** | `infra/app/` → S3 `finale-infra/<env>/` → EC2 `/opt/finale` (`aws s3 sync --delete`, `.env`·`current_tag`·`deploy.lock` 제외, 4.3) |
| **이미지 재사용** | `git tree` 해시 태그로 `dev` 검증 이미지를 `prod`에 그대로 재사용 |
| **DB 마이그레이션** | **Flyway**: 운영·개발은 EC2 내 Flyway 컨테이너 실행, PR CI는 러너에서 임시 PG16 실행 |
| **DB 배치** | RDS PostgreSQL 16 1대에 DB 2개(`finale_dev`, `finale_prod`), 환경별 계정 분리 |
| **EC2 사양** | **3대 모두 `t3.small` (2GB) + Swap 2GB (`vm.swappiness=10`)** — 앱 `dev`·`prod` 각 1대, 모니터링 1대 공용 |
| **프론트엔드** | React 정적 빌드 → **S3 + CloudFront**(환경별), `/api/*` → 앱 EC2, SPA 라우팅은 **CloudFront Function**(4.7) |
| **카드 데이터** | 검수 완료 JSON은 `finale-docs/card-data/cards/`, 백엔드는 `cards.ref` 커밋 고정 → 이미지 내장 → 적재기 반영(4.8) |
| **모니터링** | Alloy(수집: Node Exporter·cAdvisor 내장 대체) + Prometheus(지표) + Loki(로그) + Grafana(대시보드·알람) |
| **자체 감시·접속** | monitoring EC2: **CloudWatch Agent**(디스크·메모리) + 상태 검사 → **SNS 이메일** / Grafana는 **SSM 포트 포워딩**(3000 미개방) |
| **알림** | **Discord 우선 연결** (`#finale-deploy`, `#finale-alerts`), Mattermost는 후순위·선택(5.5) |
| **도메인** | **구매 안 함** — CloudFront 기본 주소(`*.cloudfront.net`)와 기본 HTTPS 인증서 사용 |
| **버전 관리** | 메이저 고정 태그 + Dependabot 자동 병합으로 `dev` 최신 유지 → 릴리스 때 `prod` 반영(9장) |
| **비회원 데이터 파기** | **마지막 사용일(`last_used_at`) 기준 90일 보관**(쿠키 포함 모든 요청 시 연장, 쿠키 만료 90일) · 매일 03:00 KST 앱 EC2 **인프라 cron**이 파기 전용 DB 계정(`purge_*`)으로 삭제(10장) |

## 1. 저장소·브랜치 전략과 DB 기준

### 1.0 저장소 구성

`finale-docs`는 기준 문서와 데이터를 보관하고, 백엔드와 프론트엔드 코드는 별도 저장소로 분리해 운영합니다.

| 저장소 | 담는 것 | 배포 대상 |
|:---|:---|:---|
| `finale-docs` (`3Pingus/finale-docs`) | 기획 문서, **기준 스키마(`db/schema.sql`)**, 공통 코드 seed, 카드 JSON 스키마(`card-data/schema/`), 정답지(`card-data/answer-key/`), **검수 완료 카드 JSON(`card-data/cards/`)**, 참고 계산기 | 없음 (백엔드가 카드 JSON을 가져다 씀) |
| `finale-backend` (가칭) | Spring Boot 앱, `db/migration/`·`db/Dockerfile`(Flyway), `cards.ref`, 서버 설정(`infra/app/`, `infra/monitoring/`), GitHub Actions 워크플로 | ECR → 앱 EC2 (4.2~4.6) |
| `finale-frontend` (가칭) | React 앱(Vite 가정), GitHub Actions 워크플로(`ci.yml`, `deploy.yml`) | S3 + CloudFront (4.7) |

```text
finale-backend/
  src/ ... build.gradle          # Spring Boot + MyBatis
  Dockerfile                     # 앱 이미지 (4.5)
  db/Dockerfile                  # DB 마이그레이션 전용 이미지
  db/migration/V1__init.sql ...  # finale-docs의 db/*.sql을 복사해 시작 (4.5)
  cards.ref                      # 참조할 finale-docs 커밋 SHA (4.8)
  scripts/fetch-cards.sh         # cards.ref 시점의 카드 JSON을 .docs/로 내려받기 (로컬·CI 공용)
  infra/app/                     # 앱 EC2용: docker-compose.yml, deploy.sh, db-reset.sh, purge-guest.sh, alloy/ (배포 시 S3 경유 동기화)
  infra/monitoring/              # monitoring EC2용: docker-compose.yml, prometheus/, loki/, grafana/
finale-frontend/
  src/ ... package.json
```

**저장소를 3개로 나누면서 생기는 협업 규칙**
- **API 하위 호환 유지**: 백엔드와 프론트가 따로 배포되므로, 한쪽만 먼저 배포되어도 깨지지 않게 API는 하위 호환 방식으로만 변경합니다(필드·엔드포인트 추가는 자유, 삭제·이름 변경은 프론트가 안 쓰게 된 다음 릴리스에서 정리). 둘 다 바뀌어야 하는 릴리스는 백엔드 `main` 배포가 끝난 뒤 프론트를 승인합니다.
- **스키마 변경 순서**: `finale-docs`의 `db/schema.sql`을 먼저 고쳐 병합한 뒤, 백엔드에 같은 변경을 새 마이그레이션 파일(`V*`)로 올리고 PR 본문에 해당 docs 커밋 링크를 남깁니다.
- **API 명세(`D2`)**: 두 앱이 함께 보는 계약이므로 `finale-docs`의 `api/`에 둡니다(README 위치표, 12/12 확정). 파일 형식(예: `api/openapi.yaml`)은 D2에서 정합니다.
- GitHub Environments(`dev`, `production`)와 AWS OIDC 역할은 두 앱 저장소에 각각 따로 설정합니다(3장).

### 1.1 브랜치 흐름 (앱 저장소 2개 공통)

개발(`dev`) 브랜치에 합쳐지면 자동으로 개발 서버에 배포되고, 검증이 끝나면 `dev → main` PR을 열어 승인을 거쳐 운영 서버(`prod`)에 반영합니다.

```text
feature/xxx ──PR (CI 검사)──► dev ──자동 배포──► dev 환경 (dev DB 자동 반영)
                               │
                               └──릴리스 PR (CI + 리뷰 1명 + dev 검증)──► main ──승인 후 배포──► prod 환경

긴급 수정: hotfix/xxx ──PR (CI + 리뷰 1명)──► main ──► 배포 후 수정 내용을 dev에도 다시 합치기 (back-merge)
```

| 브랜치 | 보호 규칙 |
|:---|:---|
| **`main`** | 직접 push 금지, PR만 허용 · 필수 체크: `ci`, **리뷰 1명 필수**(새 커밋이 올라오면 이전 승인 무효) · `dev` 또는 `hotfix/*`에서 오는 PR만 허용 · Merge commit 병합 |
| **`dev`** | 직접 push 금지, PR만 허용 · 필수 체크: `ci`만 강제 (`dependabot-automerge`가 막히지 않게 보호 규칙상 리뷰 필수는 끄고, **사람 PR은 팀 약속으로 1명 리뷰 후 병합**) |
| **`feature/*`** | 자유롭게 작업 후 PR 병합 뒤 삭제 |

- `main` 리뷰는 작성자가 아닌 팀원 1명이 진행합니다(`hotfix/*` 포함). `prod` 배포 직전의 `production` Environment 승인(3장)은 코드 리뷰와 별개로 한 번 더 거칩니다.
- `dev → main` 릴리스 PR 본문에는 `dev 환경 동작 확인`, `T1 대조 결과`, `이번 릴리스에 포함된 마이그레이션 파일 목록` 체크리스트를 적습니다.
- `main`에 `hotfix`를 반영했다면 **반드시 `main → dev`로 역병합(back-merge)** 해서 두 브랜치가 어긋나지 않게 합니다.

### 1.2 DB 마이그레이션 운영 방식 ("최신 `dev` 기준")

DB 구조의 기준은 항상 **`dev` 브랜치의 최신 마이그레이션 파일**이며, 운영(`prod`) DB는 릴리스할 때 그 상태를 그대로 따라갑니다. *(이 해석과 다르면 팀 확인 필요 **[미정]**)*

| 대상 | 반영 방식 |
|:---|:---|
| **테이블·스키마** | `dev` 병합 시 `dev` DB에 자동 적용 → `main` 배포 시 같은 파일이 `prod` DB에 적용됩니다. `prod` DB에 직접 DDL을 실행하지 않습니다. |
| **공통 코드 seed** | `V2__seed_common_code.sql`로 시작하며, 이후 변경도 새 `V` 파일로 `dev → prod` 순서대로 반영합니다. |
| **카드 데이터** | `finale-docs`에 검수 완료 카드가 올라가면 백엔드 `cards.ref` 갱신 PR을 통해 `dev → prod` 순서로 적재기(`I5`)가 DB에 반영합니다(4.8). 카드 데이터는 Flyway `V` 파일로 넣지 않습니다(12/14). |
| **사용자 데이터** (`profile`, `recommendation` 등) | 환경별로 완전히 분리하며, 테스트 데이터가 섞이지 않도록 `dev` DB를 덤프해 `prod`에 넣지 않습니다. |

**Flyway 작성 · 수정 규칙** (`V` 파일 작성 담당: 정윤상, 12/14)
- 파일 위치와 이름: `finale-backend/db/migration/V<번호>__<설명>.sql` (예: `V3__add_card_source_badge.sql`, 언더스코어 2개 `__` 필수)
- **이미 `dev`에 병합된 `V` 파일은 수정·삭제·이름 변경 금지**: 이미 DB에 기록된 체크섬(해시)과 달라지면 다음 배포가 실패합니다. 고칠 때는 반드시 새 번호의 `V` 파일을 추가합니다(4.2절 CI에서 기존 파일 변경 차단).
- **번호 충돌 방지**: PR을 올리기 전에 최신 `dev`를 먼저 받아 마지막 번호 다음 숫자를 씁니다.
- **`hotfix` 예외 처리**: 긴급 수정(`hotfix`)에는 가급적 DB 변경을 넣지 않되, 꼭 필요하면 **`dev`의 마지막 번호 다음 번호**를 씁니다(역병합 시 번호 충돌 방지). 이 경우 `prod`가 `dev`의 낮은 번호를 건너뛰게 되므로, `prod`에서만 `FLYWAY_OUT_OF_ORDER=true`로 실행합니다(4.4). 해당 hotfix SQL은 `dev`에 있던 기존 파일과 순서가 바뀌어도 문제없게 독립적으로 작성합니다.
- **초기화·되돌리기**: 평소 `flyway clean`은 두 환경 모두 차단(`cleanDisabled=true`)하며, `dev` DB를 밀어야 할 때만 수동 워크플로(7장)를 씁니다. 되돌리기도 새 `V` 파일로 처리하고, 칼럼 삭제 등 위험한 변경은 `1차: 앱에서 미사용 처리 → 2차: 다음 릴리스에서 삭제` 두 단계로 나눕니다.
- **참고(무중단 인덱스)**: MVP 데이터 규모에서는 일반 `CREATE INDEX`로 충분합니다. 만약 `CREATE INDEX CONCURRENTLY`를 써야 하면 트랜잭션 밖에서 실행해야 하므로 같은 이름의 `.sql.conf` 파일에 `executeInTransaction=false`를 넣고 그 파일엔 해당 문장 하나만 둡니다.

## 2. AWS 구성

```text
 사용자 ──HTTPS──► CloudFront (env별) ──/*────► S3 (React 빌드, env별 버킷)
                                      └─/api/*─► 앱 EC2 (env별, 80번은 CloudFront에서만)

  finale-frontend Actions ──OIDC──► IAM Role (web, env별) ──► S3 업로드·CloudFront 무효화
  finale-backend  Actions ──OIDC──► IAM Role (api, env별)
                         │ push image                │ ssm:SendCommand
                         ▼                           ▼
                        ECR  ◄──pull──  [dev EC2]   app(dev) + alloy        ─┐
                                        [prod EC2]  app(prod) + alloy       ─┼─► [monitoring EC2 1대] prometheus + loki + grafana ──► Discord (Mattermost는 추후 선택)
                                              │                              │              ▲
                                              ▼ (private subnet)             │              │ CloudWatch 데이터 소스
                                       RDS PG16 1대: finale_dev / finale_prod ◄┘      CloudWatch (EC2·RDS 지표)

  finale-backend Actions ──s3 sync──► S3 finale-infra/<env>/ ──s3 sync (SSM 명령)──► 앱 EC2 /opt/finale  (infra/app/ 설정, 4.3)
  monitoring EC2 ──CloudWatch Agent(디스크·메모리)──► CloudWatch 알람 ──► SNS 이메일 (상태 검사 실패 포함, 5.4)
  팀원 PC ──SSM 포트 포워딩(3000)──► monitoring EC2 Grafana  (3000 미개방, 5.1)
```

**모니터링 EC2를 1대만 두고 `dev`·`prod`가 함께 쓰는 이유**
앱 EC2는 개발 중 테스트나 배포가 운영 서비스에 영향을 주지 않도록 환경별로 나누지만, 모니터링은 데이터를 받아서 보여주는 서버이므로 1대로 공용 운영하는 편이 훨씬 효율적입니다.
- 두 환경의 Alloy가 보내는 모든 지표·로그에 `env=dev` 또는 `env=prod` 라벨을 붙여 Grafana에서 필터링해 봅니다.
- 장애 알람은 `env="prod"`에만 걸어 개발 서버 테스트로 운영 알림 채널이 시끄러워지지 않게 합니다.
- EC2 비용과 Grafana 대시보드 관리 부담이 절반으로 줄어듭니다. (모니터링 EC2 자체가 멈출 때의 공백은 CloudWatch 알람 → SNS 이메일로 보완합니다, 5.4.)

| 자원 | 권장 사양 | 핵심 역할 · 비고 |
|:---|:---|:---|
| **prod EC2** | `t3.small` (2GB) + Swap 2GB | `app` + `Alloy` / `80` 포트는 CloudFront만 허용, `vm.swappiness=10` (4.4) |
| **dev EC2** | `t3.small` (2GB) + Swap 2GB | `app` + `Alloy` / 컨테이너 메모리 상한 + `vm.swappiness=10` (4.4) |
| **monitoring EC2** | `t3.small` (2GB) + Swap 2GB, EBS 20~30GB, **1대** | Prometheus · Loki(보존 14일) · Grafana · CloudWatch Agent (dev·prod 공용) |
| **RDS** | `db.t4g.micro`, PostgreSQL 16, 자동 백업 7일, **1대** | 프리티어 범위 / DB 2개(`finale_dev`, `finale_prod`), 계정 6개(아래) |
| **ECR** | `finale-app`, `finale-migration` | Lifecycle: 태그 없는 이미지 1일, 그 외 최근 30개 유지 |
| **S3 (웹)** | `finale-web-dev`, `finale-web-prod` | 퍼블릭 차단, CloudFront OAC만 `GetObject` 허용 |
| **S3 (설정)** | `finale-infra` 1개 (`dev/` · `prod/` prefix) | `infra/app/` 동기화(4.3) · 퍼블릭 차단 · 버전 관리 활성화 |
| **CloudFront** | 환경별 배포 1개 (`*.cloudfront.net`) | 기본(`/*`) → S3(+ CloudFront Function), `/api/*` → 앱 EC2, 기본 HTTPS 인증서 |

**`/api/*`를 CloudFront로 묶는 이유:** 화면과 API가 같은 주소가 되어 CORS 설정이 필요 없고, `owner_token` 쿠키가 같은 사이트 쿠키(first-party)가 된다. 다른 주소로 나누면 `SameSite=None; Secure`가 필요하고 브라우저의 서드파티 쿠키 차단에 걸릴 수 있다. HTTPS도 CloudFront에서 끝나므로 EC2에 nginx·인증서를 둘 필요가 없다.

**도메인 없이 쓸 때 주의할 점:**
- 주소가 `d1abc...cloudfront.net` 같은 형태라 기억하기 어렵다. README·발표 자료(P2)에 dev·prod 주소를 적어 둔다. CloudFront 배포를 지우고 다시 만들면 주소가 바뀌므로 배포는 지우지 않는다.
- `cloudfront.net`은 공개 접미사 목록(Public Suffix List)에 있어 `d1abc...cloudfront.net` 하나가 독립된 사이트로 취급된다. 그래서 쿠키에 **`Domain` 속성을 넣으면 안 된다**(넣으면 브라우저가 거부). `Domain` 없이 두면 그 주소 전용 쿠키가 되고, dev·prod 쿠키도 자연히 분리된다. (D2 `owner_token` 결정 때 강석경과 공유)
- 나중에 도메인을 사게 되면 ACM 인증서(us-east-1)와 CloudFront 대체 도메인만 추가하면 된다. 나머지 구성은 바뀌지 않는다.

DB 계정:

| 계정 | 권한 | 사용처 |
|:---|:---|:---|
| `flyway_dev` / `flyway_prod` | 해당 DB 소유자(DDL) | 마이그레이션 컨테이너만 |
| `app_dev` / `app_prod` | `SELECT, INSERT, UPDATE, DELETE` + 시퀀스 사용 | Spring Boot |
| `purge_dev` / `purge_prod` | `public.profile`의 `SELECT, DELETE`만 (하위 5개 테이블 `ON DELETE CASCADE`) | 90일 파기 인프라 cron |

RDS 생성 직후 관리자 계정(마스터 사용자)으로 한 번 실행한다. 비밀번호는 SSM 파라미터(3장)와 같은 값.

```sql
-- 0) 계정·DB 생성
CREATE ROLE flyway_dev  LOGIN PASSWORD '...';
CREATE ROLE app_dev     LOGIN PASSWORD '...';
CREATE ROLE purge_dev   LOGIN PASSWORD '...';
CREATE ROLE flyway_prod LOGIN PASSWORD '...';
CREATE ROLE app_prod    LOGIN PASSWORD '...';
CREATE ROLE purge_prod  LOGIN PASSWORD '...';
-- RDS 관리자 계정은 슈퍼유저가 아니라서, 다른 계정을 OWNER로 지정하려면 그 계정의 멤버여야 한다
GRANT flyway_dev  TO CURRENT_USER;
GRANT flyway_prod TO CURRENT_USER;
CREATE DATABASE finale_dev  OWNER flyway_dev;
CREATE DATABASE finale_prod OWNER flyway_prod;

-- 1) 환경 간 DB 접속 차단 (RDS 1대 공용이므로 필수). 소유자(flyway_*)는 원래 접속 가능
REVOKE ALL ON DATABASE finale_prod FROM PUBLIC;
REVOKE ALL ON DATABASE finale_dev  FROM PUBLIC;

-- 2) dev가 prod 커넥션을 고갈시키지 않도록 계정별 상한
ALTER ROLE app_dev     CONNECTION LIMIT 15;
ALTER ROLE flyway_dev  CONNECTION LIMIT 5;
ALTER ROLE purge_dev   CONNECTION LIMIT 2;
ALTER ROLE app_prod    CONNECTION LIMIT 30;
ALTER ROLE flyway_prod CONNECTION LIMIT 5;
ALTER ROLE purge_prod  CONNECTION LIMIT 2;
```

```sql
-- 3) 환경별로 한 번: 해당 DB에 접속해서 실행 (prod 예시, dev는 이름만 바꿔 반복)
--    이후 Flyway가 만드는 테이블에도 권한이 가도록 default privileges 설정
\c finale_prod
GRANT CONNECT ON DATABASE finale_prod TO app_prod, purge_prod;
GRANT USAGE ON SCHEMA public TO app_prod, purge_prod;
ALTER DEFAULT PRIVILEGES FOR ROLE flyway_prod IN SCHEMA public
  GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_prod;
ALTER DEFAULT PRIVILEGES FOR ROLE flyway_prod IN SCHEMA public
  GRANT USAGE, SELECT ON SEQUENCES TO app_prod;
```

```sql
-- 4) 첫 Flyway 마이그레이션(V1) 실행 후 1회: profile 테이블에만 SELECT·DELETE 부여 (dev도 이름만 바꿔 반복)
--    하위 5개 테이블(profile_spend 등)은 FK ON DELETE CASCADE라 별도 권한 불필요 (설계 8.6)
\c finale_prod
GRANT SELECT, DELETE ON TABLE public.profile TO purge_prod;
```

커넥션 풀 크기와 상한을 함께 맞춘다. **배포 중에는 기존 앱과 카드 적재 작업이 같은 `app_*` 계정으로 동시에 붙는다**(4.4). Hikari는 시작할 때 최대 개수까지 커넥션을 미리 열기 때문에(`minimumIdle` 기본값 = `maximumPoolSize`) 합이 상한 안에 들어와야 한다.

| 환경 | 앱 풀 (`spring.datasource.hikari.maximum-pool-size`) | 카드 적재 작업 풀 | 합 / 상한 |
|:---|:---|:---|:---|
| dev | 5 (`application-dev.yml`) | 2 (`deploy.sh`에서 환경 변수로) | 7 / 15 |
| prod | 10 (`application-prod.yml`) | 2 | 12 / 30 |

> db.t4g.micro의 `max_connections`는 메모리로 정해지므로 RDS를 만든 뒤 `SHOW max_connections;`로 확인하고, 여섯 계정 상한의 합(59)과 관리용 여유분이 그 안에 들어오는지 본다.

보안 그룹:

| SG | 인바운드 |
|:---|:---|
| `sg-app` (dev·prod EC2) | 80 ← CloudFront 관리형 접두사 목록(`com.amazonaws.global.cloudfront.origin-facing`)만, **22 없음** |
| `sg-monitoring` | 9090(remote write), 3100(Loki push) ← `sg-app`만. **3000(Grafana) 미개방**(SSM 포트 포워딩으로 접속, 5.1), 22 없음 |
| `sg-rds` | 5432 ← `sg-app`만 |

Actuator 관리 포트(8081)는 SG로 열지 않는다. 같은 EC2의 Alloy가 컨테이너 네트워크로 수집하고, `deploy.sh` 헬스 체크용으로 호스트의 `127.0.0.1:8081`에만 바인딩한다(4.4·4.6). SG는 80만 허용하므로 외부에 공개되지 않는다.

## 3. 시크릿과 인증

### 3.1 IAM 역할 (OIDC · EC2 · 팀원 접속)

| 주체 | 역할 / 권한 요약 | 제한 조건 |
|:---|:---|:---|
| **백엔드 Actions**<br>(`gha-finale-api-<env>`) | ECR push · 해당 EC2에 `ssm:SendCommand`<br>`finale-infra/<env>/`에 `s3:PutObject` · `s3:DeleteObject` · `s3:ListBucket` | OIDC trust: `repo:<org>/finale-backend:environment:<dev\|production>`<br>S3는 `s3:prefix`로 자기 환경만 허용 |
| **프론트 Actions**<br>(`gha-finale-web-<env>`) | `finale-web-<env>` 버킷 업로드 · 삭제 · 목록<br>해당 CloudFront `cloudfront:CreateInvalidation` | OIDC trust: `repo:<org>/finale-frontend:environment:<dev\|production>` |
| **앱 EC2 인스턴스 역할** | `AmazonSSMManagedInstanceCore` · ECR pull<br>`ssm:GetParametersByPath` · `finale-infra/<env>/` `s3:GetObject` · `s3:ListBucket` | 파라미터와 S3 prefix 모두 자기 환경(`/finale/<env>/`, `<env>/`)으로 제한 |
| **monitoring EC2 역할** | `AmazonSSMManagedInstanceCore` · `CloudWatchReadOnlyAccess`<br>`CloudWatchAgentServerPolicy` · `ssm:GetParametersByPath` | 파라미터 경로 `/finale/monitoring/`만 허용 |
| **팀원 PC (Grafana)** | monitoring EC2 대상 `ssm:StartSession` (`AWS-StartPortForwardingSession`) | 로컬에 AWS CLI + Session Manager 플러그인 설치 |

### 3.2 GitHub Environments · Secrets

| 저장소 | 환경 | Variables / Secrets |
|:---|:---|:---|
| **공통 환경 규칙** | `dev` (제한 없음)<br>`production` (필수 승인자 1명, `main`만 허용) | Secrets: `NOTIFY_DISCORD_WEBHOOK` (우선)<br>`NOTIFY_MATTERMOST_WEBHOOK` (후순위·선택, 비어 있으면 건너뜀) |
| **finale-backend** | `dev` / `production` | Variables: `AWS_ROLE_ARN`, `EC2_INSTANCE_ID`, `AWS_REGION`, `INFRA_BUCKET` (`finale-infra`) |
| **finale-frontend** | `dev` / `production` | Variables: `AWS_ROLE_ARN`, `AWS_REGION`, `WEB_BUCKET`, `CF_DISTRIBUTION_ID`, `API_BASE_URL` (`/api`) |
| **`finale-docs` 읽기** | 공개 저장소 (토큰 불필요) | 비공개 전환 시 fine-grained PAT(`Contents: Read`)을 `DOCS_READ_TOKEN`으로 추가(4.2·4.3) |

### 3.3 SSM Parameter Store

DB 비밀번호와 API 키는 GitHub Secrets가 아닌 **SSM Parameter Store (`SecureString`)** 에 저장합니다.

```text
# 앱 EC2용 (/finale/dev/, /finale/prod/)
/finale/prod/DB_URL            jdbc:postgresql://<rds-endpoint>:5432/finale_prod?sslmode=require
/finale/prod/APP_DB_USER       app_prod
/finale/prod/APP_DB_PASSWORD   (SecureString)
/finale/prod/FLYWAY_USER       flyway_prod
/finale/prod/FLYWAY_PASSWORD   (SecureString)
/finale/prod/LLM_API_KEY       (SecureString, 추출 파이프라인용)
/finale/prod/PURGE_DB_URL      postgresql://<rds-endpoint>:5432/finale_prod?sslmode=require
/finale/prod/PURGE_DB_USER     purge_prod
/finale/prod/PURGE_DB_PASSWORD (SecureString)

# monitoring EC2용
/finale/monitoring/DISCORD_ALERT_WEBHOOK     (SecureString, #finale-alerts 웹훅)
# /finale/monitoring/MATTERMOST_ALERT_WEBHOOK  (추후 Mattermost 연동 시 추가)
```

## 4. CI/CD 파이프라인

### 4.1 워크플로 구성

| 저장소 | 파일 | 트리거 | 하는 일 |
|:---|:---|:---|:---|
| backend | `.github/workflows/ci.yml` | `dev`·`main` 대상 PR | 기존 마이그레이션 수정/삭제 차단, 임시 PG16에 마이그레이션 검증, 빌드·테스트, **`cards.ref`의 카드 JSON 검증**, 이미지 빌드(푸시 안 함) |
| backend | `.github/workflows/deploy.yml` | `dev`·`main` push | 이미지 확보(있으면 재사용) → ECR → `infra/app/`을 S3(`<INFRA_BUCKET>/<env>/`)로 동기화 → SSM으로 EC2 배포(S3 → `/opt/finale` 동기화 → 마이그레이션 → 카드 동기화 → 앱 교체) → 결과 알림 |
| backend | `.github/workflows/cards-bump.yml` | 수동 + 매일 1회 | `finale-docs` `main`의 `card-data/cards/`가 바뀌었으면 `cards.ref`를 올리는 PR을 `dev`에 연다 (4.8) |
| backend | `.github/workflows/db-reset-dev.yml` | 수동 | dev DB 초기화 후 전체 재적용 (dev 전용, 7장) |
| backend | `.github/workflows/deploy-monitoring.yml` | 수동 | monitoring EC2 설정·이미지 갱신 (9장) |
| frontend | `.github/workflows/ci.yml` | `dev`·`main` 대상 PR | `npm ci`, 린트·테스트, 빌드 |
| frontend | `.github/workflows/deploy.yml` | `dev`·`main` push | 빌드 → S3 업로드 → CloudFront 무효화 → 결과 알림 (4.7) |
| 둘 다 | `.github/dependabot.yml`, `dependabot-automerge.yml` | 매주 | 이미지·액션·라이브러리 새 버전 PR (9장) |
| docs | `.github/workflows/validate-cards.yml` (**제안**, docs 관리자와 협의) | `main` 대상 PR 중 `card-data/` 변경 | 카드 JSON 스키마·검수 상태 검증. 백엔드 CI와 같은 검사를 앞단에서 미리 |

이미지 태그는 **git tree 해시**(`git rev-parse HEAD^{tree}`)를 쓴다. `dev` 최신 커밋과 그것을 병합한 `main` 커밋은 내용이 같으면 tree 해시가 같으므로, **dev에서 검증한 이미지를 prod가 다시 빌드하지 않고 그대로 쓴다.** 해당 태그가 ECR에 없을 때(hotfix 등)만 새로 빌드한다.
카드 JSON은 백엔드 저장소 밖에 있지만, 어느 docs 커밋을 쓰는지가 `cards.ref`로 tree에 들어 있으므로 이 규칙이 그대로 성립한다. **CI·배포는 반드시 `cards.ref`의 SHA로 받고, docs의 최신 `main`을 받지 않는다.**

### 4.2 백엔드 `ci.yml`

```yaml
name: ci
on:
  pull_request:
    branches: [dev, main]
  workflow_dispatch:   # cards-bump.yml이 연 PR에서 CI를 돌릴 때 (4.8)

jobs:
  ci:
    runs-on: ubuntu-latest
    services:
      postgres:
        image: postgres:16
        env:
          POSTGRES_DB: finale_ci
          POSTGRES_USER: ci
          POSTGRES_PASSWORD: ci
        ports: ["5432:5432"]
        options: >-
          --health-cmd "pg_isready -U ci" --health-interval 5s --health-retries 10
    steps:
      - uses: actions/checkout@v4
        with:
          fetch-depth: 0   # 아래 비교에 두 브랜치의 공통 조상 커밋이 필요 (기본값 1이면 "no merge base" 오류)

      # 0) 이미 반영된 마이그레이션 파일 수정/삭제/이름 변경 차단 (빈 DB 테스트로는 checksum 변경을 못 잡음)
      - name: Guard existing migrations
        run: |
          BASE="${{ github.base_ref || 'dev' }}"   # 수동 실행(workflow_dispatch)에는 base_ref가 없음
          CHANGED=$(git diff --name-status "origin/$BASE...HEAD" -- db/migration/ | grep -E '^(M|D|R)' || true)
          if [ -n "$CHANGED" ]; then
            echo "이미 반영된 마이그레이션 파일은 수정/삭제/이름 변경할 수 없습니다:"
            echo "$CHANGED"
            exit 1
          fi

      # 1) 마이그레이션 검증: 운영과 같은 Flyway 이미지로 빈 DB에 전체 적용
      - name: Flyway migrate (ephemeral PG16)
        run: |
          docker build -f db/Dockerfile -t finale-migration:ci .
          docker run --rm --network host \
            -e FLYWAY_URL=jdbc:postgresql://localhost:5432/finale_ci \
            -e FLYWAY_USER=ci -e FLYWAY_PASSWORD=ci \
            finale-migration:ci migrate
          docker run --rm --network host \
            -e FLYWAY_URL=jdbc:postgresql://localhost:5432/finale_ci \
            -e FLYWAY_USER=ci -e FLYWAY_PASSWORD=ci \
            finale-migration:ci validate

      # 2) 백엔드 빌드·테스트 (마이그레이션이 끝난 DB를 테스트에 사용)
      - uses: actions/setup-java@v4
        with: { distribution: temurin, java-version: "21", cache: gradle }
      - name: Test
        env:
          SPRING_DATASOURCE_URL: jdbc:postgresql://localhost:5432/finale_ci
          SPRING_DATASOURCE_USERNAME: ci
          SPRING_DATASOURCE_PASSWORD: ci
        run: ./gradlew test

      # 3) cards.ref에 고정한 finale-docs 커밋에서 카드 JSON과 스키마만 받음 (.docs/는 .gitignore)
      - name: Read cards.ref
        id: cards
        run: echo "sha=$(tr -d '[:space:]' < cards.ref)" >> "$GITHUB_OUTPUT"
      - uses: actions/checkout@v4
        with:
          repository: 3Pingus/finale-docs
          ref: ${{ steps.cards.outputs.sha }}
          path: .docs
          sparse-checkout: card-data
          # token: ${{ secrets.DOCS_READ_TOKEN }}   # finale-docs가 비공개가 되면 (3장)

      # 4) 카드 JSON 검증 (검수 완료 카드)
      #    - 스키마: 같은 docs 커밋의 v0.4.1 (is_airline 필수, 12/12 finale-docs에 추가됨)
      #    - 적재 조건: review.status가 REVIEWED이고 reviewer가 있어야 함 (DB의 card_version 검수 칼럼으로 들어감)
      - name: Validate card JSON
        run: |
          shopt -s nullglob
          FILES=(.docs/card-data/cards/*.json)
          if [ ${#FILES[@]} -eq 0 ]; then echo "검수 완료 카드 없음, 건너뜀"; exit 0; fi
          pipx run check-jsonschema \
            --schemafile .docs/card-data/schema/card_benefit.schema.v0.4.1.json "${FILES[@]}"
          for f in "${FILES[@]}"; do
            jq -e '.review.status == "REVIEWED" and (.review.reviewer // "") != ""' "$f" >/dev/null \
              || { echo "$f: review.status가 REVIEWED가 아니거나 reviewer가 비어 있음"; exit 1; }
          done

      # 5) 앱 이미지가 빌드되는지만 확인 (카드 JSON 포함)
      - name: Build app image
        run: docker build -t finale-app:ci .
```

> 같은 마이그레이션 파일을 운영과 같은 Flyway 이미지로 검증하므로 CI와 CD의 도구가 일치한다. 백엔드 테스트에서 Flyway를 쓰고 싶으면 Testcontainers로 대체해도 된다.
> 로컬에서 이미지를 빌드할 때는 `scripts/fetch-cards.sh`(`cards.ref`의 SHA로 `.docs/`에 sparse checkout)를 먼저 실행한다. CI와 같은 경로를 쓰므로 결과가 같다.
> 프론트 저장소의 `ci.yml`은 `npm ci && npm run lint && npm run build`(테스트가 생기면 추가)만 한다.

### 4.3 백엔드 `deploy.yml`

```yaml
name: deploy
on:
  push:
    branches: [dev, main]

permissions:
  id-token: write   # OIDC
  contents: read

concurrency:
  group: deploy-${{ github.ref_name }}
  cancel-in-progress: false

jobs:
  deploy:
    runs-on: ubuntu-latest
    environment: ${{ github.ref_name == 'main' && 'production' || 'dev' }}
    env:
      ENV_NAME: ${{ github.ref_name == 'main' && 'prod' || 'dev' }}
    steps:
      - uses: actions/checkout@v4

      - uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: ${{ vars.AWS_ROLE_ARN }}
          aws-region: ${{ vars.AWS_REGION }}

      - id: ecr
        uses: aws-actions/amazon-ecr-login@v2

      - name: Resolve tag (git tree hash) and cards.ref
        id: tag
        run: |
          echo "tag=$(git rev-parse HEAD^{tree})" >> "$GITHUB_OUTPUT"
          echo "cards=$(tr -d '[:space:]' < cards.ref)" >> "$GITHUB_OUTPUT"

      # 앱 이미지를 새로 빌드할 때 필요 (재사용하면 안 쓰지만, 받는 비용이 작아 항상 받음)
      - uses: actions/checkout@v4
        with:
          repository: 3Pingus/finale-docs
          ref: ${{ steps.tag.outputs.cards }}
          path: .docs
          sparse-checkout: card-data

      - name: Build & push if missing
        env:
          REG: ${{ steps.ecr.outputs.registry }}
          TAG: ${{ steps.tag.outputs.tag }}
        run: |
          for repo in finale-app finale-migration; do
            if aws ecr describe-images --repository-name "$repo" --image-ids imageTag="$TAG" >/dev/null 2>&1; then
              echo "$repo:$TAG exists, reuse"
              continue
            fi
            if [ "$repo" = finale-app ]; then
              docker build -t "$REG/$repo:$TAG" .
            else
              docker build -f db/Dockerfile -t "$REG/$repo:$TAG" .
            fi
            docker push "$REG/$repo:$TAG"
          done

      # infra/app/ → S3 (환경별 prefix). db-reset.sh는 dev 전용이라 prod에는 올리지 않음 (7장)
      - name: Sync infra/app to S3
        run: |
          EXTRA=()
          if [ "$ENV_NAME" = prod ]; then EXTRA=(--exclude db-reset.sh); fi
          aws s3 sync infra/app/ "s3://${{ vars.INFRA_BUCKET }}/$ENV_NAME/" --delete "${EXTRA[@]}"

      - name: Deploy via SSM
        env:
          IID: ${{ vars.EC2_INSTANCE_ID }}
          TAG: ${{ steps.tag.outputs.tag }}
          INFRA_BUCKET: ${{ vars.INFRA_BUCKET }}
        run: |
          # EC2에서: S3 → /opt/finale 동기화(로컬 상태 파일 .env·current_tag·deploy.lock은 --delete 대상에서 제외) → deploy.sh 실행
          # set -e: 동기화가 실패하면 옛 설정으로 배포하지 않고 멈춤
          PARAMS=$(jq -n --arg b "$INFRA_BUCKET" --arg e "$ENV_NAME" --arg t "$TAG" '{commands: [
            "set -e",
            "aws s3 sync \"s3://\($b)/\($e)/\" /opt/finale/ --delete --exclude '\''.env'\'' --exclude '\''current_tag'\'' --exclude '\''deploy.lock'\''",
            "chmod +x /opt/finale/deploy.sh /opt/finale/purge-guest.sh",
            "/opt/finale/deploy.sh \($e) \($t)"
          ]}')
          CID=$(aws ssm send-command \
            --instance-ids "$IID" \
            --document-name AWS-RunShellScript \
            --comment "finale $ENV_NAME $TAG" \
            --parameters "$PARAMS" \
            --query Command.CommandId --output text)
          for i in $(seq 1 60); do
            STATUS=$(aws ssm get-command-invocation --command-id "$CID" --instance-id "$IID" \
                     --query Status --output text 2>/dev/null || echo Pending)
            case "$STATUS" in
              Success) break ;;
              Failed|Cancelled|TimedOut) break ;;
            esac
            sleep 10
          done
          aws ssm get-command-invocation --command-id "$CID" --instance-id "$IID" \
            --query '[Status,StandardOutputContent,StandardErrorContent]' --output text
          [ "$STATUS" = Success ]

      - name: Notify
        if: always()
        env:
          DISCORD: ${{ secrets.NOTIFY_DISCORD_WEBHOOK }}
          MATTERMOST: ${{ secrets.NOTIFY_MATTERMOST_WEBHOOK }}
          MSG: "[${{ env.ENV_NAME }}] ${{ github.event.repository.name }} deploy ${{ job.status }} — ${{ github.sha }} by ${{ github.actor }} (${{ github.server_url }}/${{ github.repository }}/actions/runs/${{ github.run_id }})"
        run: |
          # Discord는 {"content": ...}, Mattermost는 {"text": ...}. 웹훅이 없는 쪽은 건너뜀. 알림 실패가 배포 결과를 바꾸지 않게 || true
          if [ -n "$DISCORD" ]; then
            jq -n --arg m "$MSG" '{content: $m}' | curl -sS -H 'Content-Type: application/json' -d @- "$DISCORD" || true
          fi
          if [ -n "$MATTERMOST" ]; then
            jq -n --arg m "$MSG" '{text: $m}' | curl -sS -H 'Content-Type: application/json' -d @- "$MATTERMOST" || true
          fi
```

> 알림 메시지에 저장소 이름을 넣어 백엔드·프론트 배포를 구분한다. `Notify` 단계는 프론트 `deploy.yml`(4.7)에도 그대로 복사한다. 우선은 `NOTIFY_DISCORD_WEBHOOK`만 넣고, Mattermost 분기는 시크릿이 비어 있어 건너뛴다(추후 연동 때 시크릿만 추가).
> **`infra/app/` → EC2 `/opt/finale` 동기화: S3 경유로 확정 [결정, 12/11].** `Sync infra/app to S3`가 러너에서 `infra/app/`을 `s3://<INFRA_BUCKET>/<env>/`에 `--delete`로 맞추고, `Deploy via SSM`이 EC2에서 같은 경로를 `/opt/finale/`로 받아 `deploy.sh`를 실행한다. 그래서 `docker-compose.yml`, `deploy.sh`, `alloy/config.alloy`가 바뀌면 다음 배포에 그대로 반영된다(같은 커밋의 설정과 이미지가 함께 감).
> - `/opt/finale` 쪽 `--delete`에서 **EC2 로컬 상태 파일 `.env`(시크릿 포함), `current_tag`(롤백 기준), `deploy.lock`(배포 락)은 반드시 제외**한다. 저장소에 없는 파일이라 제외하지 않으면 매 배포마다 지워진다.
> - S3는 파일 권한을 보존하지 않으므로 받은 뒤 `chmod +x /opt/finale/deploy.sh`를 한다(`db-reset.sh`는 7장 워크플로가 같은 방식으로 처리).
> - SSM 명령 문자열의 따옴표가 깨지지 않도록 `--parameters`를 `jq`로 만든다(러너에 `jq` 기본 설치).
> - 권한: 러너 역할은 자기 환경 prefix 쓰기, 앱 EC2 역할은 자기 환경 prefix 읽기만(3장). dev 역할로 prod 설정을 바꿀 수 없다.

### 4.4 EC2 배포 스크립트 `/opt/finale/deploy.sh`

순서: 락 획득 → 시크릿 읽기 → **마이그레이션** → (성공 시에만) 앱 교체 → 헬스 체크 → 실패 시 이전 태그로 롤백.
마이그레이션이 실패하면 기존 앱은 그대로 동작한다.
> 이 스크립트와 `docker-compose.yml`, `alloy/config.alloy`는 백엔드 저장소 `infra/app/`에 있고, **배포 때마다 S3 경유로 EC2 `/opt/finale`에 동기화된 뒤 실행된다**(4.3, 12/11 확정). 그래서 이 스크립트가 바뀌면 바뀐 버전으로 바로 배포된다. EC2를 처음 셋업할 때는 `/opt/finale` 디렉터리만 만들어 두면 첫 배포가 파일을 채운다. 스크립트가 만드는 `.env`·`current_tag`·`deploy.lock`은 동기화의 `--delete`에서 제외된다.

```bash
#!/usr/bin/env bash
set -euo pipefail
ENV_NAME="$1"            # dev | prod
TAG="$2"
REGION="${AWS_REGION:-ap-northeast-2}"
ACCOUNT_ID="$(aws sts get-caller-identity --query Account --output text)"
REG="$ACCOUNT_ID.dkr.ecr.$REGION.amazonaws.com"
DIR=/opt/finale
cd "$DIR"

# 수동 실행이나 db-reset과 겹치지 않도록 파일 락 획득 (앞 작업이 멈춰 있으면 5분 뒤 실패)
exec 200>"$DIR/deploy.lock"
flock -w 300 200 || { echo "다른 배포/초기화가 진행 중" >&2; exit 1; }

# prod는 hotfix 마이그레이션 때문에 낮은 번호가 나중에 들어올 수 있음 (1.2)
OUT_OF_ORDER=false
[ "$ENV_NAME" = prod ] && OUT_OF_ORDER=true

param() { aws ssm get-parameter --with-decryption --name "/finale/$ENV_NAME/$1" --query Parameter.Value --output text; }

aws ecr get-login-password --region "$REGION" | docker login --username AWS --password-stdin "$REG"

# 1) 마이그레이션 (flyway 계정, DDL 권한)
docker pull "$REG/finale-migration:$TAG"
docker run --rm \
  -e FLYWAY_URL="$(param DB_URL)" \
  -e FLYWAY_USER="$(param FLYWAY_USER)" \
  -e FLYWAY_PASSWORD="$(param FLYWAY_PASSWORD)" \
  -e FLYWAY_OUT_OF_ORDER="$OUT_OF_ORDER" \
  "$REG/finale-migration:$TAG" migrate

# 1-2) 카드 동기화: 새 앱 이미지에 들어 있는 /app/cards/*.json(cards.ref 시점의 finale-docs card-data/cards)을 이 환경 DB에 반영 (4.8)
#      적재기 실행 방식은 I5에서 확정. 웹 서버를 띄우지 않고 적재 후 즉시 종료되어야 함
#      기존 app 컨테이너와 동시에 떠 있으므로 메모리 상한을 둔다 (2GB EC2에서 OOM 방지, 아래 메모)
docker pull "$REG/finale-app:$TAG"
docker run --rm \
  --memory=512m \
  -e JAVA_TOOL_OPTIONS="-Xmx256m" \
  -e SPRING_PROFILES_ACTIVE="$ENV_NAME" \
  -e SPRING_MAIN_WEB_APPLICATION_TYPE=none \
  -e SPRING_DATASOURCE_HIKARI_MAXIMUM_POOL_SIZE=2 \
  -e SPRING_DATASOURCE_URL="$(param DB_URL)" \
  -e SPRING_DATASOURCE_USERNAME="$(param APP_DB_USER)" \
  -e SPRING_DATASOURCE_PASSWORD="$(param APP_DB_PASSWORD)" \
  "$REG/finale-app:$TAG" --finale.job=load-cards --finale.cards-dir=/app/cards

# 2) 앱 교체 (app 계정, DML 권한)
PREV_TAG="$(cat "$DIR/current_tag" 2>/dev/null || true)"
umask 077
cat > "$DIR/.env" <<EOF
IMAGE=$REG/finale-app:$TAG
ENV_NAME=$ENV_NAME
SPRING_PROFILES_ACTIVE=$ENV_NAME
SPRING_DATASOURCE_URL=$(param DB_URL)
SPRING_DATASOURCE_USERNAME=$(param APP_DB_USER)
SPRING_DATASOURCE_PASSWORD=$(param APP_DB_PASSWORD)
EOF
docker compose --env-file "$DIR/.env" up -d app

# 3) 헬스 체크 (최대 2분)
for i in $(seq 1 24); do
  if curl -fsS http://127.0.0.1:8081/actuator/health | grep -q '"UP"'; then
    echo "$TAG" > "$DIR/current_tag"
    echo "deploy ok: $ENV_NAME $TAG"
    exit 0
  fi
  sleep 5
done

# 4) 롤백 (앱만. 스키마와 카드 데이터는 되돌리지 않으므로 마이그레이션·시드는 이전 앱과 호환되게 작성한다)
echo "health check failed, rollback to ${PREV_TAG:-none}" >&2
if [ -n "$PREV_TAG" ]; then
  sed -i "s|^IMAGE=.*|IMAGE=$REG/finale-app:$PREV_TAG|" "$DIR/.env"
  docker compose --env-file "$DIR/.env" up -d app
fi
exit 1
```

> 헬스 체크는 **EC2 호스트에서 `curl`로** 한다. 앱 이미지(`eclipse-temurin:21-jre`)에 `wget`·`curl`이 있는지에 기대지 않기 위해서다. 이를 위해 `docker-compose.yml`(4.6)에서 관리 포트를 `127.0.0.1:8081:8081`로 호스트 루프백에만 바인딩한다. SG는 80만 허용하므로 8081은 외부에 열리지 않는다. EC2(Amazon Linux 등)에는 `curl`이 기본으로 있다.
> **메모리 (t3.small, 2GB):** 배포 중에는 기존 `app` 컨테이너, Alloy, 카드 적재(`load-cards`) 컨테이너가 동시에 떠 있다. 그래서
> - `load-cards`는 위처럼 `--memory=512m` + `JAVA_TOOL_OPTIONS="-Xmx256m"`로 상한을 둔다(`-Xmx`가 이미지의 `MaxRAMPercentage`보다 우선).
> - 상주 컨테이너도 `docker-compose.yml`에 `mem_limit`을 둔다(4.6: `app` 1g, `alloy` 384m). `app`은 `MaxRAMPercentage=70`이라 힙이 약 700MB가 된다.
> - EC2(`t3.small`, 2GB)에 **Swap 2GB + `vm.swappiness=10`을 확정 적용**한다(평소엔 RAM만 쓰고 배포·피크 순간 초과 시에만 OOM Killer 대신 버티도록, dev·prod·monitoring 공통). 셋업 때 한 번:
>   `sudo fallocate -l 2G /swapfile && sudo chmod 600 /swapfile && sudo mkswap /swapfile && sudo swapon /swapfile && echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab && sudo sysctl -w vm.swappiness=10 && echo 'vm.swappiness=10' | sudo tee /etc/sysctl.d/99-swap.conf`
> - 합계(약 1g + 384m + 512m)가 2GB에 가까우므로, 처음 배포 때 Grafana 컨테이너 메모리 패널(5.4)이나 `docker stats`로 실제 사용량을 보고 값을 조정한다.
> - `deploy.sh`는 `docker compose up -d app`만 실행하므로 `alloy/config.alloy`나 Alloy 이미지 버전을 바꿨을 때는 `docker compose up -d alloy`를 별도로 실행한다(9장 참고).
> 롤백은 앱만 되돌린다. 그래서 1.2의 "위험한 변경은 두 릴리스에 나눠서" 규칙이 필요하다.
> 앱이 DB 구조를 건드리지 않게 한다. `app_*` 계정은 DDL 권한이 없고, 마이그레이션은 `finale-migration` 컨테이너만 담당한다.
> - `flyway-core` 의존성을 앱에 넣지 않는다(넣었다면 `spring.flyway.enabled=false`).
> - `schema.sql`·`data.sql`을 두지 않고 `spring.sql.init.mode=never`로 둔다.
> - 이 프로젝트는 MyBatis를 쓰므로 JPA의 `ddl-auto` 설정은 해당 없다.

### 4.5 이미지 정의

`finale-backend/Dockerfile` (빌드 컨텍스트는 백엔드 저장소 루트. 빌드 전에 `.docs/`에 카드 JSON이 받아져 있어야 한다, 4.2)
```dockerfile
FROM eclipse-temurin:21-jdk AS build
WORKDIR /src
# .docs/ 등은 빌드 단계에 넣지 않도록 필요한 것만 복사
COPY gradlew settings.gradle build.gradle ./
COPY gradle gradle
COPY src src
RUN ./gradlew bootJar --no-daemon

FROM eclipse-temurin:21-jre
WORKDIR /app
COPY --from=build /src/build/libs/*.jar app.jar
COPY .docs/card-data/cards /app/cards
EXPOSE 8080 8081
ENTRYPOINT ["java", "-XX:MaxRAMPercentage=70", "-jar", "app.jar"]
```
> `finale-docs` `card-data/cards/`에는 12/12부터 정답지 13장이 들어 있어 `COPY`가 실패하지 않는다. 폴더가 비게 되면 `COPY`가 실패하므로 `.gitkeep`을 다시 넣는다. 적재기는 `.json`만 읽는다. (12/15 수정, 이전: 이미 `.gitkeep`이 있다고 적었으나 저장소에는 없었음)
> `.docs/`는 백엔드 저장소의 `.gitignore`에 넣는다. 커밋하면 `cards.ref`와 내용이 어긋날 수 있다.

`finale-backend/db/Dockerfile` (마이그레이션 이미지)
```dockerfile
FROM flyway/flyway:<메이저>          # 메이저만 고정 (예: 11). 빌드 때 그 메이저의 최신을 받음 (9장)
COPY db/migration /flyway/sql
ENV FLYWAY_CLEAN_DISABLED=true \
    FLYWAY_CONNECT_RETRIES=5
```

`db/migration/` 초기 파일:

| 파일 | 내용 |
|:---|:---|
| `V1__init.sql` | `finale-docs`의 `db/schema.sql` 그대로 (17테이블, 12/12 `profile.last_used_at`·`IX_profile_last_used_guest`·연회비 CHECK 반영) |
| `V2__seed_common_code.sql` | `finale-docs`의 `db/seed_common_code.sql` 그대로 (v0.6 초안, INSERT만 들어 있음. 12/12 결제수단 20행 복원·`PHYSICAL_CARD` 삭제·`SKYPASS` 1.0, 12/15 카드사별 용어 사전 85행) |

파일 이름은 `finale-docs` `db/README.md`의 예시를 따랐다. 복사할 때 PR 본문에 docs 커밋 SHA를 적는다(1.2).

12/10 대조 결과:
- seed의 5개 테이블(`card_issuer`, `category`, `category_map`, `payment_method`, `reward_program`) 칼럼 구성이 스키마와 같고, INSERT 칼럼도 모두 스키마에 있다. `category`는 부모(GROUP)를 먼저 넣으므로 FK 순서도 맞다.
- V1의 `set_updated_at()` 함수는 `$$`로 감싸져 있어 Flyway가 그대로 실행한다. V1에는 트랜잭션 밖에서만 되는 문장이 없다.
- `finale-docs` README의 "DB 만들기"는 두 파일을 이 순서로 실행하는 예시지만, 실행 결과 기록은 없다. **CI의 첫 마이그레이션 검증(6장 2단계)이 이 확인을 겸한다.**

### 4.6 앱 EC2 `docker-compose.yml` (`/opt/finale/`)

```yaml
services:
  app:
    image: ${IMAGE}
    restart: unless-stopped
    env_file: .env
    environment:
      SERVER_PORT: "8080"
      MANAGEMENT_SERVER_PORT: "8081"
      MANAGEMENT_ENDPOINTS_WEB_EXPOSURE_INCLUDE: health,info,prometheus
    ports:
      - "80:8080"            # CloudFront /api/* 원본. SG로 CloudFront만 허용 (2장)
      - "127.0.0.1:8081:8081" # Actuator 관리 포트. 호스트 루프백에만 → deploy.sh 헬스 체크용 (SG는 80만 허용, 외부 미공개)
    mem_limit: 1g            # 2GB EC2에서 load-cards·Alloy와 같이 떠도 OOM 나지 않게 (4.4 메모)
    logging:
      driver: json-file
      options: { max-size: "20m", max-file: "5" }

  alloy:
    image: grafana/alloy:<고정 버전>
    restart: unless-stopped
    mem_limit: 384m
    command: ["run", "/etc/alloy/config.alloy", "--storage.path=/var/lib/alloy"]
    environment:
      ENV_NAME: ${ENV_NAME}
      MONITORING_HOST: <monitoring EC2 private IP>
    volumes:
      - ./alloy/config.alloy:/etc/alloy/config.alloy:ro
      - /var/run/docker.sock:/var/run/docker.sock:ro
      - /proc:/host/proc:ro
      - /sys:/host/sys:ro
      - /:/host/root:ro
      - /var/lib/docker:/var/lib/docker:ro
      - alloy-data:/var/lib/alloy
    pid: host

volumes:
  alloy-data:
```

Spring Boot 쪽 의존성: `spring-boot-starter-actuator`, `micrometer-registry-prometheus`.

### 4.7 프론트엔드 (S3 + CloudFront)

| 항목 | 설정 |
|:---|:---|
| S3 | 환경별 버킷, 퍼블릭 접근 전부 차단, 버킷 정책은 해당 CloudFront 배포(OAC)만 `s3:GetObject` |
| CloudFront 동작 | 기본(`*`) → S3, 캐시 정책 `CachingOptimized` / `/api/*` → 앱 EC2(HTTP 80), 캐시 정책 `CachingDisabled`, 원본 요청 정책 `AllViewerExceptHostHeader`(쿠키·쿼리·헤더 전달) |
| SPA 라우팅 (React 라우터) | **CloudFront Function (Viewer Request)** `finale-spa-rewrite`를 **기본(`*`) 동작에만** 연결. `/api/*`를 제외한 확장자 없는 경로(`/*`, 예: `/result/123`)만 `/index.html`로 rewrite(아래 코드). **배포 단위 "오류 응답"(403·404 → `/index.html`, 200)은 쓰지 않는다.** 오류 응답 설정은 배포 전체에 걸려 `/api/*`의 403·404(권한 없음, 없는 추천 결과 등)까지 `index.html` 200으로 덮어쓰기 때문이다 |
| 기본 루트 객체 | `index.html` |
| 인증서·도메인 | 도메인 없음. CloudFront 기본 도메인과 기본 인증서 사용(2장 주의점) |
| 배포 | `finale-frontend`의 `deploy.yml`(아래). 백엔드와 따로 돌므로 API 하위 호환 규칙(1.0)을 지킨다 |
| 권한 | OIDC 역할 `gha-finale-web-<env>`에 해당 버킷 `s3:PutObject/DeleteObject/ListBucket`, 해당 배포 `cloudfront:CreateInvalidation`만 |

CloudFront Function `finale-spa-rewrite` (런타임 `cloudfront-js-2.0`, 이벤트 Viewer Request, 환경별 배포의 기본 동작에 연결)
```javascript
function handler(event) {
  var request = event.request;
  var uri = request.uri;
  // /api/*는 앱 EC2로 가는 경로라 건드리지 않음 (이 함수는 기본 동작에만 붙이지만 한 번 더 막음)
  if (uri.indexOf('/api/') === 0) {
    return request;
  }
  // 마지막 '/' 뒤에 '.'이 없으면 확장자 없는 경로 = React 라우터 경로 → index.html
  if (uri.lastIndexOf('.') <= uri.lastIndexOf('/')) {
    request.uri = '/index.html';
  }
  return request;
}
```
> `/assets/index-abc123.js`처럼 확장자가 있는 정적 파일은 그대로 S3에서 받는다. 없는 정적 파일은 S3의 403이 그대로 간다(오류 응답 덮어쓰기를 안 쓰므로).
> `/api/*` 동작에는 이 함수를 붙이지 않는다. 그래서 백엔드의 403·404·JSON 오류 본문이 프론트까지 그대로 전달된다.

`finale-frontend/.github/workflows/deploy.yml`
```yaml
name: deploy
on:
  push:
    branches: [dev, main]

permissions:
  id-token: write
  contents: read

concurrency:
  group: deploy-${{ github.ref_name }}
  cancel-in-progress: false

jobs:
  deploy:
    runs-on: ubuntu-latest
    environment: ${{ github.ref_name == 'main' && 'production' || 'dev' }}
    env:
      ENV_NAME: ${{ github.ref_name == 'main' && 'prod' || 'dev' }}
    steps:
      - uses: actions/checkout@v4
      - uses: actions/setup-node@v4
        with: { node-version: lts/*, cache: npm }
      - uses: aws-actions/configure-aws-credentials@v4
        with:
          role-to-assume: ${{ vars.AWS_ROLE_ARN }}
          aws-region: ${{ vars.AWS_REGION }}
      - name: Build & upload
        env:
          VITE_API_BASE_URL: ${{ vars.API_BASE_URL }}   # 같은 주소이므로 "/api"
        run: |
          npm ci
          npm run build
          # 해시가 붙은 정적 파일은 길게, index.html은 캐시하지 않음
          aws s3 sync dist "s3://${{ vars.WEB_BUCKET }}" --delete \
            --exclude index.html --cache-control "public,max-age=31536000,immutable"
          aws s3 cp dist/index.html "s3://${{ vars.WEB_BUCKET }}/index.html" \
            --cache-control "no-cache"
          aws cloudfront create-invalidation --distribution-id "${{ vars.CF_DISTRIBUTION_ID }}" \
            --paths "/index.html" >/dev/null
      # - name: Notify  (4.3의 Notify 단계와 같음)
```

> 프론트 빌드 도구는 Vite를 가정했다(`dist/`, `VITE_` 접두사). 김경찬이 다른 도구를 쓰면 폴더와 변수 이름만 바꾼다.
> 프론트는 `main`에서 다시 빌드한다. `API_BASE_URL`이 두 환경 모두 `/api`라 빌드 결과는 같은 코드면 같다.
> `--delete`로 지난 빌드의 해시 파일을 지우므로, 배포 직전에 열어 둔 화면이 옛 청크를 못 받을 수 있다. 새로 고침하면 해결되고, MVP에서는 이 정도로 둔다.

### 4.8 카드 데이터 (`finale-docs` → 백엔드 이미지 → DB)

`finale-docs`의 폴더 구성(README)을 그대로 쓴다.

```text
finale-docs/card-data/
  schema/card_benefit.schema.v0.4.1.json   # 현재 최신(v0.4 + is_airline 필수, 12/12 추가). v0.4·v0.3은 이전 형식 (JSON Schema만 파일 이름에 버전)
  answer-key/*.json                        # 정답지 13장. 12/12 v0.4.1 형식으로 그 자리에서 고침 (이력은 git), cards/에도 같은 파일
  cards/*.json                             # 검수 끝난 카드만 (I3·I4). 이 폴더만 DB에 적재
```

LLM 추출 결과(검수 전, `DRAFT`)는 `card-data/cards/`에 넣지 않는다. 저장소와 DB 모두에 넣지 않으며, 관리용 적재·검수 API와 검수 화면(I9)은 만들지 않는다(12/12 확정, 설계 13장 33번). DB `card_version`은 모두 REVIEWED, `extracted_json`은 MVP에서 비워 둔다.

```text
① 검수 완료 카드 PR ──► finale-docs main (card-data/cards/)
② finale-backend cards-bump.yml (매일·수동): docs main의 card-data/ 가 cards.ref 이후 바뀌었으면
   cards.ref 를 새 SHA로 바꾸는 PR을 dev에 생성 (PR 본문에 바뀐 카드 파일 목록)
③ 백엔드 CI가 그 SHA의 카드 JSON 검증 → dev 병합 → dev DB 적재
④ dev → main 릴리스 → prod DB 적재 (같은 cards.ref, 같은 이미지)
```

- **검수 → 반영 흐름**: 원문 대조 검수를 끝낸 카드 JSON만 `finale-docs`의 `card-data/cards/`에 PR로 올려 `main`에 병합합니다.
- **이중 검증**: `finale-docs` PR 단계(`validate-cards.yml` 제안)에서 미리 문법·검수 상태를 거르면 좋고, 없더라도 백엔드 `cards-bump.yml`이 `cards.ref`를 올릴 때 백엔드 CI가 똑같이 검사하므로 미검수·불량 JSON이 DB에 들어가지 않습니다.
- **`dev` 선검증 원칙**: 배포 시 `finale-docs`의 최신 `main`을 바로 가져오지 않고 백엔드의 `cards.ref` 커밋만 쓰므로, `dev`에서 검증된 카드 세트가 릴리스 때 그대로 `prod`에 반영됩니다.
- **`cards-bump.yml` 권한 주의**: `GITHUB_TOKEN`으로 연 PR에는 보안상 `pull_request` CI가 자동 실행되지 않으므로, `ci.yml`에 `workflow_dispatch`를 두고 `cards-bump.yml`이 `gh workflow run ci.yml --ref <브랜치>`를 호출합니다. 따라서 `cards-bump.yml`에는 `contents: write`, `pull-requests: write` 외에 **`actions: write`** 권한도 함께 줍니다(`permissions: { contents: write, pull-requests: write, actions: write }`). *(번거로우면 GitHub App 토큰으로 PR을 여는 방식으로 바꿀 수 있습니다. 검수가 집중되는 12/18~12/23에는 수동 실행으로 바로 반영합니다.)*
- **적재기(`I5`, 정윤상 구현·강석경 리뷰. 12/14 조정, 이전: 강석경)가 지킬 약속**:
  1. 같은 앱 이미지를 한 번 실행하는 방식(`--finale.job=load-cards`, `web-application-type=none`)으로 웹 서버를 띄우지 않고 적재 후 즉시 종료되며, 종료 코드 0/1을 돌려준다. 커넥션 풀은 2개(2장 표).
  2. **멱등**이다. 내용이 같은 카드는 건너뛰고, 바뀐 카드만 `card_version`을 새로 만든다(`version_no` +1). 판단 방법은 아래 "DDL v2와 맞춰 볼 점" ①.
  3. `card-data/cards/`에서 빠진 카드는 지우지 않고 추천에서 뺀다. 방법은 아래 ②.
  4. 하나라도 실패하면 전체를 되돌리고(한 트랜잭션) 배포를 멈춘다(앱 교체 전 단계).
- 적재기가 아직 없을 때(I5 전)는 `deploy.sh`의 1-2 단계를 주석으로 두고, 정답지 13장은 dev DB에 수동 적재한다. 정답지 13장은 I3에서 v0.4.1로 고친 뒤 `card-data/cards/`에도 올라가므로(12/12, 설계 13장 34번), 적재기 첫 실행 때 파일 기준으로 다시 들어가고 수동 적재 카드가 빠지지 않는다.

**DDL v2와 맞춰 볼 점** (12/10 인수인계 자료 대조):

| # | 내용 | 제안 | 결정 |
|:-:|:---|:---|:---|
| ① | 멱등 판단에 쓸 칼럼이 없다. `card_version.extracted_json`은 LLM 원본(정확도 측정용)이라 검수 후 JSON과 다르다 | `card_version`에 `source_hash text`(검수 JSON을 정규화한 SHA-256)를 추가하는 `V3` 마이그레이션. 적재기는 현재 버전의 해시와 비교 | **12/12 확정** (설계 13장 34번, `db/schema.sql`에 반영: `V1`에 포함) |
| ② | `card`에 사용 여부(`is_active`) 칼럼이 없다. `card_issuer`·`category`·`payment_method`에는 있다 | DDL 변경 없이 **`card.current_version_id = NULL`이면 추천 제외**로 약속(추천 엔진도 이 조건으로 거름). 칼럼이 낫다고 보면 `V3`에 `card.is_active` 추가 | **12/12 확정** (설계 13장 34번, 칼럼 추가 없음) |
| ③ | `card`와 `card_version`이 서로 참조한다(`card.current_version_id` ↔ `card_version.card_id`) | 새 카드는 `card`를 `current_version_id = NULL`로 넣고 → `card_version` 넣고 → `card.current_version_id` 갱신 (`finale-docs` `db/card_version_mapping.md`와 같음) | 확정 사항 정리 |
| ④ | 대리키가 `GENERATED ALWAYS AS IDENTITY`, `recommendation_item.net_benefit`은 생성 칼럼 | 적재기·MyBatis INSERT에서 빼고 `useGeneratedKeys`로 새 ID를 받는다(총정리 8.3) | 확정 사항 정리 |
| ⑤ | `card_version.review_status`는 `DRAFT`/`REVIEWED`, `card.current_version_id`는 REVIEWED 행만 가리켜야 함(서버 검사) | `card-data/cards/`의 JSON은 CI에서 `review.status = REVIEWED`를 확인(4.2)하고, 적재기는 `review_status`·`reviewer`·`reviewed_at`·`review_notes`를 채운다 | 확정 사항 정리 |
| ⑥ | `is_airline`은 `card`에 기본값 없이 NOT NULL | 스키마 v0.4.1에서 필수로 두고 CI가 먼저 거른다. DB가 마지막 방어선 | 12/12 스키마 v0.4.1 반영 |

## 5. 모니터링·로그

### 5.1 구성

| 위치 | 구성 요소 | 역할 |
|:---|:---|:---|
| 앱 EC2 (dev·prod) | **Alloy** | 호스트 지표(내장 unix exporter = Node Exporter 대체), 컨테이너 지표(내장 cAdvisor), 앱 `/actuator/prometheus` 수집 → Prometheus로 remote write / Docker 로그 → Loki로 push. 모든 데이터에 `env=dev|prod` 라벨 |
| monitoring EC2 | **Prometheus** | 지표 저장(remote write 수신), 보존 14일 |
| | **Loki** | 로그 저장, 보존 14일 |
| | **Grafana** | 대시보드·알람. 3000 포트 미개방, **SSM 포트 포워딩으로만 접속**(아래) |
| | **CloudWatch Agent** (호스트에 설치, 컨테이너 아님) | monitoring EC2 자신의 디스크 사용률(`disk_used_percent`)·메모리 사용률(`mem_used_percent`)만 CloudWatch로 전송. Grafana가 죽어도 감시되도록 Grafana를 거치지 않음 |
| AWS | **CloudWatch** | EC2·RDS 기본 지표 + monitoring EC2의 Agent 지표 저장. Grafana가 데이터 소스로 읽어 알람(5.4). **monitoring EC2 자체 알람(상태 검사 실패, 디스크·메모리 임계치 초과)만 CloudWatch 알람 → SNS 이메일** |

Node Exporter와 cAdvisor 컨테이너를 따로 띄우지 않는 이유: Alloy에 같은 기능(`prometheus.exporter.unix`, `prometheus.exporter.cadvisor`)이 들어 있어, 따로 띄우면 같은 지표를 두 번 모으고 2GB 인스턴스의 메모리만 더 쓴다.

monitoring EC2 인스턴스 역할(3장): `AmazonSSMManagedInstanceCore` + `CloudWatchReadOnlyAccess` + `CloudWatchAgentServerPolicy`.

**Grafana 접속 (SSM 포트 포워딩, 12/11 확정):** `sg-monitoring`에 3000을 열지 않고(2장), 팀원 PC에서 Session Manager로 터널을 연다. IP 허용 목록을 관리할 필요가 없고 접속 기록이 CloudTrail에 남는다.
```bash
# 팀원 PC (AWS CLI + Session Manager 플러그인 설치, 3장의 ssm:StartSession 권한)
aws ssm start-session --target <monitoring-ec2-id> \
  --document-name AWS-StartPortForwardingSession \
  --parameters '{"portNumber":["3000"],"localPortNumber":["3000"]}'
# 터널이 열린 동안 브라우저에서 http://localhost:3000
```

**CloudWatch Agent (monitoring EC2, 최소 지표):** 셋업 때 한 번 설치하고(`sudo dnf install -y amazon-cloudwatch-agent`, Amazon Linux 2023 기준) 아래 설정으로 시작한다(`sudo /opt/aws/amazon-cloudwatch-agent/bin/amazon-cloudwatch-agent-ctl -a fetch-config -m ec2 -s -c file:/opt/aws/amazon-cloudwatch-agent/etc/config.json`). 지표는 2개뿐이라 CloudWatch 사용자 지정 지표 비용이 작다.
```json
{
  "agent": { "metrics_collection_interval": 60 },
  "metrics": {
    "namespace": "CWAgent",
    "append_dimensions": { "InstanceId": "${aws:InstanceId}" },
    "metrics_collected": {
      "disk": { "measurement": ["used_percent"], "resources": ["/"] },
      "mem": { "measurement": ["mem_used_percent"] }
    }
  }
}
```

### 5.2 Alloy 설정 `alloy/config.alloy`

```alloy
// ---------- 지표 ----------
prometheus.exporter.unix "host" {
  procfs_path = "/host/proc"
  sysfs_path  = "/host/sys"
  rootfs_path = "/host/root"
}

prometheus.exporter.cadvisor "containers" {
  docker_host = "unix:///var/run/docker.sock"
}

prometheus.scrape "infra" {
  targets         = array.concat(prometheus.exporter.unix.host.targets, prometheus.exporter.cadvisor.containers.targets)
  scrape_interval = "30s"
  forward_to      = [prometheus.remote_write.central.receiver]
}

prometheus.scrape "app" {
  targets         = [{"__address__" = "app:8081", "job" = "finale-app"}]
  metrics_path    = "/actuator/prometheus"
  scrape_interval = "15s"
  forward_to      = [prometheus.remote_write.central.receiver]
}

prometheus.remote_write "central" {
  endpoint {
    url = "http://" + sys.env("MONITORING_HOST") + ":9090/api/v1/write"
  }
  external_labels = { env = sys.env("ENV_NAME") }
}

// ---------- 로그 ----------
discovery.docker "containers" {
  host = "unix:///var/run/docker.sock"
}

discovery.relabel "containers" {
  targets = discovery.docker.containers.targets
  rule {
    source_labels = ["__meta_docker_container_name"]
    regex         = "/(.*)"
    target_label  = "container"
  }
}

loki.source.docker "containers" {
  host       = "unix:///var/run/docker.sock"
  targets    = discovery.relabel.containers.output
  forward_to = [loki.write.central.receiver]
}

loki.write "central" {
  endpoint {
    url = "http://" + sys.env("MONITORING_HOST") + ":3100/loki/api/v1/push"
  }
  external_labels = { env = sys.env("ENV_NAME") }
}
```

> Alloy 버전에 따라 환경 변수 함수가 `env()`(구버전)일 수 있다. 처음 띄울 때 `http://<앱EC2>:12345`(Alloy UI, 외부 미공개)에서 각 컴포넌트가 정상인지 확인한다.

### 5.3 monitoring EC2 `docker-compose.yml`

```yaml
services:
  prometheus:
    image: prom/prometheus:<고정 버전>
    restart: unless-stopped
    mem_limit: 768m
    command:
      - --config.file=/etc/prometheus/prometheus.yml
      - --storage.tsdb.retention.time=14d
      - --web.enable-remote-write-receiver
    volumes:
      - ./prometheus/prometheus.yml:/etc/prometheus/prometheus.yml:ro
      - prom-data:/prometheus
    ports: ["9090:9090"]

  loki:
    image: grafana/loki:<고정 버전>
    restart: unless-stopped
    mem_limit: 512m
    command: ["-config.file=/etc/loki/config.yml"]
    volumes:
      - ./loki/config.yml:/etc/loki/config.yml:ro
      - loki-data:/loki
    ports: ["3100:3100"]

  grafana:
    image: grafana/grafana:<고정 버전>
    restart: unless-stopped
    mem_limit: 384m
    environment:
      GF_SECURITY_ADMIN_PASSWORD__FILE: /run/secrets/grafana_admin
      GF_USERS_ALLOW_SIGN_UP: "false"
    volumes:
      - grafana-data:/var/lib/grafana
      - ./grafana/provisioning:/etc/grafana/provisioning:ro
      - ./secrets/grafana_admin:/run/secrets/grafana_admin:ro
    ports: ["127.0.0.1:3000:3000"]   # 호스트 루프백에만. SSM 포트 포워딩으로 접속 (5.1, SG도 3000 미개방)

volumes:
  prom-data:
  loki-data:
  grafana-data:
```

`prometheus/prometheus.yml` (수집은 Alloy가 하므로 자기 자신만)
```yaml
global:
  scrape_interval: 30s
scrape_configs:
  - job_name: prometheus
    static_configs:
      - targets: ["localhost:9090"]
```

`loki/config.yml` (단일 노드, 파일시스템 저장, 보존 14일)
```yaml
auth_enabled: false
server:
  http_listen_port: 3100
common:
  path_prefix: /loki
  replication_factor: 1
  ring:
    kvstore: { store: inmemory }
  storage:
    filesystem:
      chunks_directory: /loki/chunks
      rules_directory: /loki/rules
schema_config:
  configs:
    - from: 2026-12-01
      store: tsdb
      object_store: filesystem
      schema: v13
      index: { prefix: index_, period: 24h }
limits_config:
  retention_period: 336h
compactor:
  working_directory: /loki/compactor
  retention_enabled: true
  delete_request_store: filesystem
```

Grafana provisioning: 데이터 소스 2개(Prometheus `http://prometheus:9090`, Loki `http://loki:3100`)를 `grafana/provisioning/datasources/`에 파일로 둔다.

### 5.4 대시보드와 알람 (T3 범위)

| 대시보드 | 내용 |
|:---|:---|
| 서비스 | 요청 수·오류율·지연(p95) — `http_server_requests_seconds_*`, 환경(`env`) 선택 변수 |
| JVM | 힙, GC, 스레드 — `jvm_*` |
| 호스트·컨테이너 | CPU, 메모리, 디스크, 컨테이너별 메모리 — `node_*`, `container_*` |
| 로그 | Loki: `{env="prod", container="app"}`, ERROR 필터 |

| 알람 (prod만) | 조건 (초안) |
|:---|:---|
| 앱 다운 | `up{job="finale-app",env="prod"} == 0` 2분 |
| 5xx 증가 | 5xx 비율 > 5% 5분 |
| 디스크 | 남은 디스크 < 15% |
| 파기 cron 실패 | Loki: `{env="prod", job="purge"} |= "status=fail"` (매일 03:00 KST 실행 실패 시 `#finale-alerts`) |
| RDS | Grafana의 CloudWatch 데이터 소스: `CPUUtilization` > 80% 10분, `FreeStorageSpace` < 2GB |
| 모니터링 자체 | **CloudWatch 알람 → SNS 이메일** (Grafana가 죽으면 Grafana 알람도 못 오므로 이것만 CloudWatch에서): ① monitoring EC2 상태 검사 실패(`StatusCheckFailed` ≥ 1, 2분) ② 디스크 `CWAgent` `disk_used_percent`(path `/`) > 80% 10분 ③ 메모리 `CWAgent` `mem_used_percent` > 90% 10분. ②·③은 CloudWatch Agent 지표(5.1) |

RDS 알람을 CloudWatch 알람 → SNS로 따로 보내지 않고 Grafana에서 CloudWatch를 읽어 처리하는 이유: Discord(나중에 Mattermost)로 보내려면 SNS 뒤에 Lambda가 필요하다. Grafana를 거치면 알림 경로가 하나로 모인다. monitoring EC2 인스턴스 역할에 `CloudWatchReadOnlyAccess`(읽기)와 `CloudWatchAgentServerPolicy`(Agent 지표 전송)를 함께 준다.
monitoring EC2의 디스크(Prometheus·Loki 14일 보존이 쌓이는 곳)와 메모리는 Grafana 자신이 감시하면 Grafana가 멈춘 순간 함께 못 보므로, Agent 지표로 CloudWatch 알람에서 직접 본다. 임계치 값은 초안이며 T3에서 실제 사용량을 보고 조정한다. CloudWatch Agent는 `disk_used_percent` 전송 시 `InstanceId`·`path` 외에 `device`·`fstype` 디멘션을 기본으로 붙이므로, 알람 생성 시 실제 `CWAgent` 네임스페이스에 올라온 디멘션을 확인해 맞춰야 `INSUFFICIENT_DATA`가 나지 않는다.

### 5.5 메신저 알림 (Discord 우선, Mattermost 추후 선택)

**우선 목표는 Discord 연결이다** (12/11 조정, 12/10의 "둘 다"에서 변경). Mattermost는 후순위·선택으로, 워크스페이스가 확보되면 추후 연동한다. 아래 표의 Mattermost 열은 그때 쓸 참고 정보다.

| 보내는 쪽 | Discord (우선) | Mattermost (후순위·선택) |
|:---|:---|:---|
| Grafana 알람 | 연락처 안의 통합 유형 **Discord** | Grafana에 Mattermost 전용 유형은 없다. Mattermost 수신 웹훅이 Slack 형식과 호환되므로 통합 유형 **Slack** + 웹훅 URL |
| GitHub Actions 배포 결과 | 웹훅에 `{"content": "..."}` POST | 웹훅에 `{"text": "..."}` POST |
| 웹훅 만들기 | 채널 설정 → 연동 → 웹후크 | 통합 → 수신 웹훅 (시스템 관리자가 수신 웹훅을 켜 둬야 함. Mattermost 서버·워크스페이스가 있어야 함) |

Grafana 설정: 연락처(Contact point) `finale-prod`에 우선 **Discord 통합 하나**를 넣는다. 알림 정책은 `env="prod"` → `finale-prod`. Mattermost를 추후 연동하면 같은 연락처에 Slack 유형 통합을 하나 더 추가하면 되므로 알람 규칙은 다시 만들 필요가 없다.

`grafana/provisioning/alerting/contact-points.yml`
```yaml
apiVersion: 1
contactPoints:
  - orgId: 1
    name: finale-prod
    receivers:
      - uid: discord-prod
        type: discord
        settings:
          url: $DISCORD_ALERT_WEBHOOK          # 환경 변수에서 읽음
      # Mattermost는 후순위·선택. 추후 연동할 때 주석을 푼다
      # - uid: mattermost-prod
      #   type: slack
      #   settings:
      #     url: $MATTERMOST_ALERT_WEBHOOK
```
monitoring EC2의 Grafana 컨테이너에 `DISCORD_ALERT_WEBHOOK` 환경 변수를 넣는다(값은 SSM `/finale/monitoring/...`에서 읽어 `.env`로). `MATTERMOST_ALERT_WEBHOOK`은 Mattermost를 추후 연동할 때 추가한다.

채널 나누기 (Discord에 먼저 만들고, Mattermost를 붙이면 같은 이름으로):

| 채널 | 내용 | 보내는 쪽 |
|:---|:---|:---|
| `#finale-alerts` | prod 알람 | Grafana |
| `#finale-deploy` | dev·prod 배포 성공/실패 | GitHub Actions |

**예외: 모니터링 EC2 자체 장애.** Grafana가 죽으면 Grafana 알람도 못 보내므로 이 알람만 CloudWatch에서 보낸다: **상태 검사 실패 + CloudWatch Agent 디스크·메모리 임계치 초과**(5.4). CloudWatch → SNS는 Discord(·Mattermost)로 바로 못 보내므로(중간에 Lambda 필요) MVP에서는 **SNS 이메일 구독**으로 받는다(SNS 주제 `finale-monitoring-alarm`, 담당 팀원 이메일 구독 확인 필수).

웹훅 URL은 비밀값이다. GitHub에는 Environment 시크릿 `NOTIFY_DISCORD_WEBHOOK`(`#finale-deploy` 채널, Mattermost 연동 때 `NOTIFY_MATTERMOST_WEBHOOK` 추가), Grafana에는 환경 변수(`#finale-alerts` 채널)로 넣고 파일에 직접 쓰지 않는다. 웹훅이 비어 있는 쪽은 건너뛰므로, Mattermost 시크릿이 없어도 배포 알림은 Discord로만 간다.

## 6. 구축 체크리스트 (I1 → T3 → P1)

> 전체 일정은 `plan/summary.md`(9장)를 봅니다. 아래는 인프라 자원을 띄우는 기술 의존 순서와 완료 검증 기준입니다.

| 순서 | 구축 항목 | 완료 검증 기준 |
|:-:|:---|:---|
| **1** | 앱 저장소 2개(`finale-backend`, `finale-frontend`) 생성, `main`·`dev` 보호 규칙 및 Environments(`dev`, `production`) 설정 | PR 없이 push 불가, `main`은 `ci` + 리뷰 1명 필수 |
| **2** | 백엔드 `db/migration`(V1·V2) + `db/Dockerfile` + `cards.ref` + `ci.yml` / 프론트 `ci.yml` | 임시 PG16 마이그레이션(17테이블·seed) 성공, 카드 JSON 검증 통과 |
| **3** | AWS 기반 자원: VPC·SG, RDS 1대(DB 2·계정 6), ECR 2, S3 `finale-infra`(`dev/`·`prod/`), OIDC Role 4, SSM 파라미터, `dependabot.yml` | 백엔드 러너 ECR 로그인 성공, 프론트 러너 S3 목록 조회 성공 |
| **4** | **dev 환경**: dev EC2(`t3.small`·Docker·SSM·Swap 2GB·`/opt/finale`) + S3·CloudFront(CloudFront Function) + `deploy.yml` + 90일 파기 cron(`0 18 * * *` UTC) 및 `purge_dev` `profile` 권한 부여 | `dev` 병합 → S3 경유 `/opt/finale` 동기화 → 마이그레이션·health UP → 화면(`/api/*` 포함) 접속 · 없는 `/api/...` 404 유지 · Discord 알림 (**M1**) |
| **5** | **prod 환경**: prod EC2(`t3.small`·Swap 2GB) + S3·CloudFront + `production` 승인 배포 + 90일 파기 cron(`0 18 * * *` UTC) 및 `purge_prod` `profile` 권한 부여 | `dev → main` 리뷰 승인 → `production` 승인 → prod 배포(dev 동일 태그 재사용 확인) |
| **6** | **모니터링 서버**: monitoring EC2(`t3.small`·Swap 2GB·Prometheus·Loki·Grafana·CloudWatch Agent) + 앱 EC2 Alloy | SSM 포트 포워딩(`localhost:3000`) Grafana 접속, `env`별 지표/로그 및 `CWAgent` 지표 수신 |
| **7** | **대시보드·알람**: Grafana 대시보드·CloudWatch 소스·Discord 연락처, CloudWatch 자체 알람 3종 → SNS 이메일 | prod 앱 중지 시 Discord `#finale-alerts` 수신, CloudWatch 임계치 테스트 시 SNS 메일 수신 |
| **8** | **운영 점검 (`P1`)**: 시크릿, 공개 포트, prod CloudFront 주소 문서화 | prod CloudFront HTTPS 접속, EC2 `80` 외 미개방, `sg-monitoring` `3000`·`22` 미개방 |

1~4단계가 끝나면 다른 팀원이 `dev` 환경에서 바로 개발·검증할 수 있습니다. 모니터링(6~7단계)은 `T3` 일정에 맞춰 이어서 구축합니다.

## 7. dev DB 초기화 (수동, dev 전용)

개발 중 테스트 데이터가 꼬이거나 마이그레이션 번호를 정리해야 할 때만 수동으로 실행합니다. **`production` 환경에서는 실행할 수 없도록 막습니다.**

```yaml
# .github/workflows/db-reset-dev.yml (요지)
on: workflow_dispatch
jobs:
  reset:
    environment: dev
    # OIDC → SSM send-command:
    #   (스크립트는 마지막 dev 배포 때 S3 경유로 동기화된 것. 4.3과 같은 방식으로 chmod +x 후 실행)
    #   /opt/finale/db-reset.sh
    #     0) [ "$ENV_NAME" = dev ] || exit 1   (스크립트는 dev EC2에만 둔다: 4.3이 prod prefix에는 올리지 않음. clean 제한을 푸는 유일한 곳)
    #     1) deploy.sh와 같은 락 파일로 flock -w 300 획득 후 docker compose stop app (DB 커넥션·락 해제)
    #     2) 이 실행에서만 FLYWAY_CLEAN_DISABLED=false 로 flyway clean
    #        (DROP SCHEMA 대신 clean을 써야 public 스키마의 USAGE 권한과
    #         ALTER DEFAULT PRIVILEGES 설정이 남는다. 스키마를 지우면 둘 다 사라짐)
    #     3) flyway migrate → 카드 데이터 재적재
    #     3-2) purge_dev에 profile SELECT·DELETE 권한 재부여 (clean이 profile을 삭제하므로)
    #     4) docker compose start app
```

> 초기화하면 `dev` DB의 프로필과 추천 기록도 모두 삭제되므로, 실행 전에 `#finale-deploy` 채널에 미리 알립니다.

## 8. 남은 결정 (미정 · 협의 필요)

> 확정된 기준은 모두 [0. 결정 요약](#0-결정-요약)에 반영되어 있으며, 아래는 팀원 확인·구현 협의가 남은 항목입니다.

| 항목 | 현재 권장안 / 메모 | 확인 주체 · 시점 |
|:---|:---|:---|
| 앱 저장소 이름·위치 | `3Pingus` 아래 `finale-backend`, `finale-frontend` (가칭) | 12/11 (김경찬) |
| LLM 추출 DRAFT 위치 | 저장소·DB에 넣지 않음으로 12/12 확정(설계 13장 33번). 검수 중 작업본은 각자 PC나 검수 PR 브랜치. 스크립트는 `finale-docs/tools/extract/`(README 위치표) | 확정 |
| `finale-docs` 카드 검증 CI | `validate-cards.yml` 추가 제안 (4.1) | I1 (정윤상 제안, 김경찬 승인) |
| Mattermost 연동 | **후순위·선택** — 우선 Discord만 연결 후, 필요 시 웹훅 권한 확보 뒤 추가 | Discord 연동 후 (필요 시) |
| 적재기(`I5`) 실행 규격 | 4.8의 약속 4가지(`--finale.job=load-cards` 등). 12/14 회의 권장: Spring 앱 밖 배포용 스크립트로 두어 백엔드 코드와 분리(정하면 약속 1 수정) | I5 (정윤상 결정, 강석경 리뷰. 이전: 강석경 협의) |
| `owner_token` 쿠키 속성 | 만료 **90일(`Max-Age=7776000`)·사용 시 연장**은 12/12 확정. `HttpOnly; Secure; SameSite=Lax; Path=/` 및 **`Domain` 미지정**도 D2에서 확정(`api/spec.md` "owner_token 쿠키" 절, 12/12 PR 20) | 확정 (이전: D2 확인 중) |

## 9. 버전 관리 (최신 유지)

"최신 유지"는 위험한 `latest` 태그를 쓰는 대신, **고정된 버전을 Dependabot 자동 PR로 안전하게 올려 나가는 방식**입니다.

**`latest` 태그를 쓰지 않는 이유**
- 컨테이너를 재시작하는 순간 나도 모르게 버전이 바뀌어, 설정 형식이 바뀐 Loki·Alloy 등이 갑자기 기동 실패할 수 있습니다.
- 코드 내용이 같아도 베이스 이미지가 달라지면 `git tree` 해시 기반 이미지 재사용 규칙(4.1)이 깨집니다.
- 장애가 났을 때 직전에 어떤 버전을 쓰고 있었는지 추적하기 어렵습니다.

기본 원칙은 **`dev`가 최신 버전을 자동으로 먼저 받아 검증하고, `prod`는 `dev → main` 릴리스 때 검증된 버전만 따라가는 것**입니다.

| 대상 | `dev` 반영 방식 | `prod` 반영 방식 |
|:---|:---|:---|
| 베이스 이미지 (`eclipse-temurin:21-jre`, `flyway/flyway:<메이저>`) | 메이저 버전만 고정해 빌드 시 최신 패치를 받음 | `dev`에서 빌드한 동일 이미지를 그대로 재사용(4.1) |
| Gradle · npm 라이브러리, GitHub Actions | Dependabot PR → `ci` 통과 시 `dev`에 자동 병합(패치·마이너) | `dev → main` 릴리스 PR을 통해 반영 |
| 서버 이미지 (Alloy, Prometheus, Loki, Grafana) | 정확한 버전 고정 + Dependabot PR 자동 병합 → `dev`부터 갱신 | `prod` Alloy와 공용 모니터링 EC2는 릴리스 시점에 갱신 |
| 메이저 버전 업그레이드 (예: Loki 3 → 4) | **자동 병합 금지** — 사람이 릴리스 노트를 확인한 뒤 직접 병합 | 동일 |
| PostgreSQL (RDS) | `16` 유지 (마이너 패치는 AWS 자동 업그레이드) | 동일 |

*(특히 monitoring EC2는 `dev`·`prod` 공용이라 "dev 먼저 테스트"가 안 되므로, Git에 버전을 명시해 두고 신중히 올립니다.)*

Dependabot 자동 병합 (`.github/workflows/dependabot-automerge.yml`, 저장소 설정에서 Allow auto-merge 켜기):
```yaml
name: dependabot-automerge
on: pull_request
permissions: { contents: write, pull-requests: write }
jobs:
  automerge:
    if: github.actor == 'dependabot[bot]' && github.base_ref == 'dev'
    runs-on: ubuntu-latest
    steps:
      - id: meta
        uses: dependabot/fetch-metadata@v2
      - if: steps.meta.outputs.update-type != 'version-update:semver-major'
        run: gh pr merge --auto --squash "$PR_URL"
        env:
          PR_URL: ${{ github.event.pull_request.html_url }}
          GH_TOKEN: ${{ secrets.GITHUB_TOKEN }}
```
`--auto`라서 필수 체크(`ci`)가 통과해야만 병합된다. 1.1의 확정 규칙대로 **`dev`는 보호 규칙상 `ci`만 필수이고 리뷰는 강제하지 않으므로** Dependabot PR(패치·마이너)은 `ci` 통과만으로 자동 병합된다. 사람이 연 `dev` PR은 팀 약속으로 1명 리뷰 후 병합한다. Dependabot은 `target-branch: dev`로만 PR을 열고, 버전 변경은 **리뷰 1명이 필수인 `dev → main` 릴리스 PR**을 거쳐 prod에 들어가므로 사람이 한 번은 확인한다. 메이저 업데이트는 자동 병합하지 않고 사람이 릴리스 노트를 확인한 뒤 병합한다.

위 자동 병합 워크플로는 앱 저장소 2개에 똑같이 둔다.

`finale-backend/.github/dependabot.yml`
```yaml
version: 2
updates:
  - package-ecosystem: github-actions
    directory: "/"
    target-branch: dev
    schedule: { interval: weekly }
  - package-ecosystem: gradle
    directory: "/"
    target-branch: dev
    schedule: { interval: weekly }
    groups: { spring: { patterns: ["org.springframework*"] } }
  - package-ecosystem: docker          # Dockerfile의 FROM (Temurin, Flyway)
    directories: ["/", "/db"]
    target-branch: dev
    schedule: { interval: weekly }
  - package-ecosystem: docker-compose  # compose 파일의 image (Alloy, Prometheus, Loki, Grafana)
    directories: ["/infra/app", "/infra/monitoring"]
    target-branch: dev
    schedule: { interval: weekly }
```

`finale-frontend/.github/dependabot.yml`
```yaml
version: 2
updates:
  - package-ecosystem: github-actions
    directory: "/"
    target-branch: dev
    schedule: { interval: weekly }
  - package-ecosystem: npm
    directory: "/"
    target-branch: dev
    schedule: { interval: weekly }
```

> 서버용 compose 파일과 설정(`alloy/`, `prometheus/`, `loki/`, `grafana/`)은 **백엔드 저장소**의 `infra/app/`, `infra/monitoring/`에 두고, EC2에는 배포 때 복사한다. 그래야 Dependabot이 이미지 버전을 볼 수 있다.
> 앱 EC2 쪽(`infra/app/`의 `docker-compose.yml`, `deploy.sh`, `alloy/config.alloy` → `/opt/finale`)은 **`deploy.yml`이 배포 때마다 S3 경유로 동기화한다**(4.3, 12/11 확정). 그래서 Dependabot이 Alloy 버전을 올린 PR이 `dev`에 병합되면 다음 dev 배포에서 dev 앱 EC2에 반영되고, prod는 `dev → main` 릴리스 때 반영된다. (`deploy.sh`는 `docker compose up -d app`만 하므로 Alloy 컨테이너 갱신은 `deploy.sh`에 `docker compose up -d alloy`를 추가하거나 SSM으로 따로 실행해 맞춘다.)
> Dependabot의 `docker-compose` 지원이 저장소 설정에서 안 되면 Renovate로 대신한다.
> monitoring EC2는 `deploy.yml` 대상이 아니므로, 버전 PR이 병합되면 SSM으로 `docker compose pull && docker compose up -d`를 실행하는 작은 워크플로(`deploy-monitoring.yml`, 수동 실행)를 둔다.

## 10. 개인정보·로그 운영

12/6 리스크·정책 초안의 요구사항을 인프라 운영 기준에 맞춘 표입니다. 처리방침 문구와 실제 서버 동작이 다르면 문제가 되므로, 아래 기준이 바뀌면 처리방침(`P2`)도 반드시 함께 수정합니다.

| 정책 요구사항 | 인프라·운영에서 지키는 방식 |
|:---|:---|
| **추측 불가능한 식별자 사용** | DDL v2가 `profile.profile_id`·`owner_token`을 `uuid`로 둡니다. 추천 결과 조회 API도 순번 ID만으로 열리지 않게 `owner_token`을 함께 검증합니다(`D2`). |
| **마지막 사용일로부터 90일 후 자동 파기 (12/12 확정)** | 유효한 `owner_token` 쿠키가 붙은 모든 요청(조회 포함) 시 서버가 `profile.last_used_at`(하루 1회)과 쿠키 만료(90일, `Max-Age=7776000`)를 연장합니다. 매일 **03:00 KST(`0 18 * * *` UTC)** 앱 EC2(`dev`·`prod` 각각)의 호스트 `cron`이 `/opt/finale/purge-guest.sh`로 `DELETE FROM profile WHERE member_id IS NULL AND last_used_at < now() - interval '90 days'`를 실행합니다(부분 인덱스 `IX_profile_last_used_guest`, 하위 5개 테이블 `ON DELETE CASCADE`). 파기 전용 DB 계정(`purge_*`, `profile` `SELECT·DELETE`만)과 SSM 파라미터를 쓰며, 회원 프로필(`member_id IS NOT NULL`)은 대상이 아닙니다. |
| **파기 동작 확인 및 실패 감지** | `purge-guest.sh`가 실행 시각·삭제 행 수·성공/실패(`status=ok\|fail`)를 `/var/log/finale/purge.log`에 기록하고 Alloy(`loki.source.file`)가 Loki로 수집합니다. 실패(`status=fail`) 시 Grafana에서 Discord `#finale-alerts`로 알람을 보냅니다(하루 실패해도 다음 날 재실행되므로 재시도 로직 없음). Grafana DB 행 수 패널은 **미적용**입니다. |
| **접속 로그·IP 보관 기간** | Loki 로그는 **14일 보관 후 자동 삭제**합니다(5.3). CloudFront 표준 로그는 켜지 않아, 처리방침의 "접속 기록 14일 보관 후 파기" 문구와 일치시킵니다. |
| **사용자 입력값 로그 노출 금지** | 앱 로그에 요청 본문, `owner_token`, 쿠키 값을 남기지 않습니다. 오류 로그는 요청 경로·상태 코드·요청 ID만 기록합니다. |
| **국외 이전 방지** | 서버·DB·로그 저장소 모두 서울 리전(`ap-northeast-2`)에 두고 Grafana Cloud 같은 해외 SaaS는 쓰지 않습니다. CloudFront도 `/api/*`는 캐시하지 않습니다(4.7). |
| **LLM API 데이터 전송 범위** | 카드 상품설명서 PDF 추출에만 사용하며, 사용자 입력값을 LLM으로 보내는 기능은 MVP에 없습니다. API 키는 SSM(`/finale/<env>/LLM_API_KEY`)에 보관합니다. |
| **통신 구간 암호화** | 사용자 ↔ CloudFront는 HTTPS, CloudFront ↔ EC2는 리전 내부 HTTP 80(CloudFront 외 차단), EC2 ↔ RDS는 `sslmode=require`를 사용합니다. |
