# 핀알래 인프라 목록 (테크트리 · 흐름도)

> **버전**: v1.6 · **최종 수정**: 2026-12-12 · **근거**: `setup.md`  
> 팀원 공유용으로 **사용하는 기술·서비스와 전체 동작 흐름**을 쉽게 정리한 문서입니다.  
> 실제 서버 사양, 설정 코드, 셋업 명령어는 `setup.md`를 참고하세요.

---

## 팀원별 알아둘 핵심 요약

| 담당 | 꼭 알아둘 점 |
|:---|:---|
| **프론트엔드 (김경찬)** | S3 + CloudFront(`*.cloudfront.net`)로 배포합니다. 화면과 API(`/api/*`)가 같은 주소를 쓰므로 CORS 설정이 필요 없습니다.<br>새로고침 404 방지(SPA 라우팅)는 CloudFront Function이 처리하며, 백엔드와 따로 배포되므로 API는 하위 호환을 유지합니다. |
| **백엔드 (강석경)** | `dev`에 한 번 합쳐진 Flyway DB 변경 파일(`V1`, `V2`…)은 수정·삭제할 수 없습니다(고칠 때는 새 번호 파일 추가).<br>Actuator + Micrometer로 앱 상태와 헬스 체크를 노출합니다. 카드 적재기(`I5`) PR은 테이블 의미 쪽에서 리뷰합니다(12/14). |
| **인프라 (정윤상)** | Flyway 스키마·공통 코드 seed 마이그레이션(`V` 파일)과 카드 적재기(`I5`)를 맡아 개발·운영 서버 배포 과정에 연결합니다(12/14). 카드 데이터는 `V` 파일로 넣지 않습니다. |
| **공통 (모니터링·알림)** | Grafana(3000 포트)는 보안상 외부에 열지 않고, 팀원 PC에서 **SSM 포트 포워딩** 터널을 열어 `localhost:3000`으로 접속합니다.<br>배포 결과(`#finale-deploy`)와 운영 알람(`#finale-alerts`)은 **Discord**로 먼저 연동합니다. |

---

## 1. 테크트리

사용하는 저장소, CI/CD, AWS 자원, 모니터링 도구 전체 구성입니다.

```text
핀알래 인프라
│
├─ GitHub 저장소 (3개)
│  ├─ finale-docs — 기획·기준 문서, 기준 DB 스키마(schema.sql), 공통 코드, 검수 완료 카드 JSON
│  ├─ finale-backend (가칭) — Spring Boot + MyBatis 백엔드, DB 마이그레이션 파일, 서버 설정(infra/)
│  └─ finale-frontend (가칭) — React 프론트엔드 (빌드 도구 Vite 가정)
│
├─ 브랜치 · 배포 환경
│  ├─ 앱 저장소 흐름 — feature/*(작업) → dev(개발 통합) → main(운영) / 긴급 수정: hotfix/* → main → dev
│  ├─ finale-docs 흐름 — docs/·schema/·data/·tools/ 작업 브랜치 → main
│  ├─ 브랜치 보호 규칙 — main: CI 통과 + 리뷰 1명 필수 / dev: CI 통과만 필수 (사람 PR은 팀 약속으로 리뷰)
│  └─ 배포 환경 — dev(개발용 자동 배포) / prod(운영용, 승인 후 배포)
│
├─ CI/CD 자동화 (GitHub Actions)
│  ├─ backend — PR 검사(ci) · 서버 배포(deploy) · 카드 버전 갱신(cards-bump) · dev DB 초기화 · 모니터링 갱신
│  ├─ frontend — PR 검사(ci) · 정적 배포(deploy)
│  ├─ 공통 — Dependabot이 매주 라이브러리·이미지 업데이트 PR 생성 (패치·마이너는 CI 통과 시 자동 병합)
│  └─ docs — 카드 JSON 사전 검사 워크플로 (제안 상태)
│
├─ 빌드 · 컨테이너 이미지
│  ├─ Docker 이미지
│  │  ├─ finale-app — Spring Boot 앱 + 검수된 카드 JSON 묶음 (Java 21)
│  │  └─ finale-migration — DB 스키마 변경 전용 Flyway 이미지
│  ├─ Amazon ECR — Docker 이미지 저장소 (코드가 같으면 dev에서 검증한 이미지를 prod에 재사용)
│  └─ 프론트 빌드 — npm + Vite(가정)로 React 코드를 정적 HTML/JS/CSS 파일로 변환
│
├─ AWS 서울 리전 (ap-northeast-2)
│  ├─ 권한 · 인증
│  │  ├─ IAM OIDC — GitHub Actions가 AWS 키를 저장하지 않고 임시 인증으로 안전하게 배포
│  │  └─ IAM 인스턴스 역할 — 앱 EC2(ECR·SSM·S3 읽기) / monitoring EC2(SSM·CloudWatch)
│  ├─ 서버 제어 통로 — AWS SSM Run Command (SSH 22번 포트를 열지 않고 원격 명령 실행)
│  ├─ 설정 파일 동기화 — S3(finale-infra/<env>/)를 거쳐 백엔드 infra/app/ 설정을 앱 EC2로 자동 전달
│  ├─ 시크릿 저장소 — SSM Parameter Store (/finale/dev, /finale/prod, /finale/monitoring)
│  ├─ EC2 서버 (3대 모두 t3.small 2GB + Swap 2GB)
│  │  ├─ 앱 EC2 (dev) — Spring Boot 앱 + Grafana Alloy (Docker Compose) + 90일 비회원 파기 cron (매일 03:00 KST)
│  │  ├─ 앱 EC2 (prod) — Spring Boot 앱 + Grafana Alloy (Docker Compose) + 90일 비회원 파기 cron (매일 03:00 KST)
│  │  └─ monitoring EC2 — Prometheus + Loki + Grafana (dev·prod 공용) + CloudWatch Agent
│  ├─ DB — RDS PostgreSQL 16 1대 안에 DB 2개 분리 운영 (finale_dev / finale_prod, 앱·Flyway·파기 전용 계정 분리)
│  ├─ 프론트 접속 경로
│  │  ├─ S3 — React 빌드 결과물 저장 (환경별 버킷, 외부 직접 접속 차단)
│  │  └─ CloudFront — HTTPS 진입점 및 CDN (기본 *.cloudfront.net 주소, 도메인 구매 안 함)
│  │     └─ CloudFront Function — /api/*를 제외한 화면 경로만 /index.html로 연결 (새로고침 404 방지)
│  └─ 기본 장애 감시 — CloudWatch (EC2·RDS 지표) + SNS 메일
│     └─ monitoring EC2 자체 감시 — CloudWatch Agent(디스크·메모리) + 상태 검사 → 이상 시 SNS 메일 발송
│
├─ DB 마이그레이션 (스키마 버전 관리)
│  ├─ Flyway — SQL 파일 번호 순서대로 DB 구조를 자동 생성·변경 (배포 시 전용 컨테이너로 실행)
│  ├─ 초기 파일 — V1(전체 테이블 생성), V2(공통 코드 초기 데이터)
│  └─ 카드 적재기 — 1회성 실행으로 카드 JSON을 DB에 반영 (I5, 정윤상 구현·강석경 리뷰, 세부 규격 미정)
│
├─ 모니터링 · 로그
│  ├─ Spring Boot Actuator + Micrometer — 앱 내부 상태(응답시간·오류율·JVM 메모리)를 지표로 제공
│  ├─ Grafana Alloy — 앱 지표 + 서버/컨테이너 자원 사용량 + Docker 로그를 한 번에 수집해 전송
│  ├─ Prometheus — 숫자 지표 저장 (14일 보관)
│  ├─ Loki — 로그 텍스트 저장 (14일 보관)
│  ├─ Grafana — 대시보드 조회 및 알람 발송 (CloudWatch 지표 포함, SSM 포트 포워딩으로만 접속)
│  └─ 환경 구분 — 모든 지표와 로그에 env=dev 또는 env=prod 라벨 부여
│
└─ 알림 (웹훅)
   ├─ Discord (우선 연결)
   │  ├─ #finale-deploy — dev·prod 배포 성공/실패 알림
   │  └─ #finale-alerts — Grafana prod 장애 · 파기 cron 실패 알람
   └─ Mattermost — 후순위·선택 (추후 필요 시 같은 채널 구성으로 추가)
```

---

## 2. 전체 구성도

사용자 요청이 들어오는 경로, GitHub에서 AWS로 배포되는 경로, 서버 상태를 수집해 알람을 보내는 경로를 한 장으로 묶은 그림입니다.

```mermaid
flowchart LR
    user(["사용자 브라우저"])

    subgraph GH["GitHub"]
        docs["finale-docs<br/>(기준 스키마·카드 JSON)"]
        be["finale-backend (가칭)"]
        fe["finale-frontend (가칭)"]
        gha["GitHub Actions<br/>(자동 빌드·배포)"]
    end

    subgraph AWS["AWS 서울 리전"]
        oidc["IAM OIDC<br/>(임시 인증)"]
        ecr["ECR<br/>(Docker 이미지 저장소)"]
        ssm["SSM<br/>(원격 명령 · 시크릿)"]
        cf["CloudFront<br/>(HTTPS 진입점 +<br/>SPA 경로 처리 함수)"]
        s3["S3 웹 버킷<br/>(dev / prod)"]
        s3cfg["S3 설정 버킷<br/>finale-infra (dev/ · prod/)"]
        subgraph APP["앱 EC2 (dev / prod)"]
            app["app 컨테이너<br/>(Spring Boot)"]
            alloy["Grafana Alloy<br/>(지표·로그 수집기)"]
            optdir["서버 설정 폴더 /opt/finale"]
        end
        rds[("RDS PostgreSQL 16<br/>finale_dev / finale_prod")]
        subgraph MON["monitoring EC2 (공용)"]
            prom["Prometheus<br/>(지표 저장)"]
            loki["Loki<br/>(로그 저장)"]
            graf["Grafana<br/>(대시보드·알람)"]
            cwa["CloudWatch Agent<br/>(디스크 · 메모리 감시)"]
        end
        cw["CloudWatch"]
        sns["SNS 메일"]
    end

    msg["Discord<br/>(Mattermost는 추후 선택)"]

    be --> gha
    fe --> gha
    docs -. "지정 커밋(cards.ref)의<br/>카드 JSON" .-> gha
    gha --> oidc
    oidc --> ecr
    oidc --> ssm
    oidc --> s3
    gha -- "서버 설정 업로드" --> s3cfg
    ssm --> APP
    s3cfg -- "배포 시 설정 내려받기" --> optdir
    ecr -- "앱·DB 이미지 받기" --> APP

    user -- HTTPS --> cf
    cf -- "화면 요청 (/*)" --> s3
    cf -- "API 요청 (/api/*)" --> app
    app --> rds

    alloy -- "앱·서버 지표" --> prom
    alloy -- "컨테이너 로그" --> loki
    cw --> graf
    prom --> graf
    loki --> graf
    graf --> msg
    gha -- "배포 결과" --> msg
    cwa --> cw
    cw -- "monitoring EC2<br/>자체 장애 알람" --> sns
```

- **화면·API 같은 주소 사용**: 사용자가 접속하는 CloudFront가 화면(`/*`)은 S3로, API(`/api/*`)는 백엔드 EC2로 나눠 보내므로 주소가 하나가 됩니다.
- **SPA 새로고침 처리**: CloudFront Function이 `/api/*`를 제외한 화면 경로만 `/index.html`로 연결합니다. 그래서 존재하지 않는 API를 호출했을 때 404 오류가 정상적으로 그대로 내려옵니다.
- **도메인**: 별도 도메인을 사지 않고 CloudFront 기본 주소(`*.cloudfront.net`)를 씁니다.

---

## 3. 브랜치 · 환경 흐름

개발(`dev`)에서 먼저 자동 배포해 확인한 뒤, 검증이 끝난 코드와 이미지를 운영(`main`)으로 올리는 흐름입니다.

```mermaid
flowchart LR
    feat["기능 개발<br/>(feature/*)"] -- "PR + CI 통과" --> dev["dev 브랜치"]
    dev -- "병합 즉시 자동 배포" --> devenv["dev 환경<br/>(dev DB 반영)"]
    dev -- "릴리스 PR<br/>(CI + 리뷰 1명 + dev 검증)" --> main["main 브랜치"]
    main -- "운영 승인 후 배포" --> prodenv["prod 환경<br/>(prod DB 반영)"]
    hot["긴급 수정<br/>(hotfix/*)"] -- "PR (CI + 리뷰 1명)" --> main
    main -. "긴급 수정 내용<br/>dev에도 다시 합치기" .-> dev
```

- 백엔드와 프론트엔드 저장소가 각각 이 흐름을 따릅니다.
- `main`으로 합칠 때는 **CI 통과 + 팀원 리뷰 1명**이 필수입니다. `dev`는 Dependabot 자동 병합이 막히지 않도록 CI 통과만 필수로 걸고, 사람 PR은 팀 약속으로 리뷰 후 합칩니다.
- `prod` 배포 때는 `dev`에서 이미 검증한 백엔드 Docker 이미지를 다시 빌드하지 않고 그대로 씁니다.

---

## 4. 백엔드 CI (PR 검사)

백엔드에 PR을 올릴 때 **DB가 꼬이지 않았는지, 테스트와 카드 데이터가 정상인지, 빌드가 되는지** 자동으로 확인하는 과정입니다.

```mermaid
flowchart TD
    pr(["dev 또는 main으로 PR 올림"]) --> guard{"이미 병합된 DB 변경 파일(V*)을<br/>수정·삭제·이름변경 했나?"}
    guard -- 예 --> fail(["CI 실패: 병합 불가"])
    guard -- 아니오 --> mig["임시 PostgreSQL DB에<br/>Flyway로 전체 스키마 적용 테스트"]
    mig --> test["백엔드 테스트 실행<br/>(방금 만든 임시 DB 사용)"]
    test --> cards["cards.ref에 지정된 시점의<br/>카드 JSON 파일 가져오기"]
    cards --> val{"카드 JSON 형식 통과 &<br/>검수 완료(REVIEWED) 확인"}
    val -- 아니오 --> fail
    val -- 예 --> img["Docker 앱 이미지<br/>빌드 가능 여부 확인"]
    img --> ok(["CI 통과: 병합 가능"])
```

- **왜 기존 DB 변경 파일(V*) 수정을 막나요?**: Flyway는 이미 실행한 SQL 파일의 내용(체크섬)을 DB에 기억해 둡니다. 누군가 기존 `V1`, `V2` 파일을 고치면 실제 배포 시 DB가 "이력이 변조됐다"며 에러를 내고 멈추기 때문에, 변경할 일이 있으면 반드시 **새 번호 파일(`V3`, `V4`…)** 을 만들어야 합니다.
- 프론트엔드 CI는 `npm ci` → 린트 검사 → 빌드 확인 순서로 동작합니다.

---

## 5. 백엔드 배포 (dev · main push)

코드가 `dev` 또는 `main`에 합쳐졌을 때, **DB 변경 → 카드 적재 → 앱 교체 → 정상 응답 확인** 순으로 안전하게 반영하는 흐름입니다.

```mermaid
flowchart TD
    push(["dev 또는 main에 코드 반영"]) --> env{"어느 브랜치인가?"}
    env -- dev --> auth
    env -- main --> appr["운영 배포 승인(1회)"] --> auth
    auth["OIDC로 AWS 임시 인증"] --> tag["코드 내용 기준 버전 태그 확인"]
    tag --> exist{"ECR에 같은 버전의<br/>이미지가 이미 있나?"}
    exist -- 예 --> reuse["기존 이미지 그대로 재사용"]
    exist -- 아니오 --> build["앱·DB 이미지 새로 빌드 후<br/>ECR에 업로드"]
    reuse --> s3up
    build --> s3up
    s3up["서버 설정(infra/app/)을<br/>S3 설정 버킷에 업로드"] --> send
    send["SSM 명령으로 EC2에서<br/>S3 설정 내려받고 deploy.sh 실행"] --> lock["동시 배포 방지 락 획득"]
    lock --> flyway["① DB 스키마 변경 적용 (Flyway)"]
    flyway -- 실패 --> stop(["배포 중단: 기존 앱 그대로 유지"])
    flyway --> load["② 카드 데이터 DB 적재 (미정)<br/>(앱 이미지 1회성 실행)"]
    load -- 실패 --> stop
    load --> swap["③ 새 앱 컨테이너로 교체"]
    swap --> health{"④ 앱 정상 응답(UP) 확인?"}
    health -- 예 --> done(["배포 완료"])
    health -- 아니오 --> rb["직전 버전 앱으로 자동 복구(롤백)"] --> failed(["배포 실패"])
    done --> notify["Discord 알림<br/>(Mattermost는 추후 선택)"]
    failed --> notify
    stop --> notify
```

- **안전장치**: ① DB 마이그레이션이나 ② 카드 적재가 실패하면 앱을 바꾸지 않고 즉시 멈춥니다. 앱 교체 후 ④ 정상 응답 확인에 실패하면 직전 버전 앱으로 자동 되돌리기(롤백) 합니다.
- 롤백 시 DB 스키마와 카드 데이터는 되돌리지 않으므로, DB 변경은 항상 직전 버전 앱과도 호환되게 작성합니다.
- ② 카드 적재기(`I5`, 12/14부터 정윤상 담당)는 세부 실행 규격이 아직 미정이며, 구현 전까지는 이 단계를 건너뜁니다. (세부 설정은 `setup.md` 참고)

---

## 6. 프론트 배포

프론트엔드 코드가 `dev` 또는 `main`에 합쳐지면 React 정적 파일을 빌드해 S3와 CloudFront에 반영합니다.

```mermaid
flowchart LR
    push(["dev 또는 main에 코드 반영"]) --> appr{"main 브랜치면<br/>운영 배포 승인"}
    appr --> auth["OIDC로 AWS 임시 인증"]
    auth --> build["React 정적 빌드<br/>(npm run build)"]
    build --> up["S3 버킷에 업로드"]
    up --> inv["CloudFront 캐시 초기화<br/>(index.html)"]
    inv --> notify["Discord 알림<br/>(Mattermost는 추후 선택)"]
```

- 백엔드와 별도로 배포되므로 API를 수정할 때는 기존 프론트가 깨지지 않도록 하위 호환을 유지해야 합니다.

---

## 7. 카드 데이터 흐름

카드 상품설명서 PDF에서 추출한 혜택 정보를 사람이 검수한 뒤, 안전하게 DB까지 반영하는 과정입니다.

```mermaid
flowchart TD
    pdf["카드 상품설명서 PDF<br/>(저장소 밖, 각자 보관)"] --> llm["LLM으로 혜택 추출<br/>(초안 DRAFT JSON)"]
    llm --> review["사람이 원문과 대조 검수<br/>(REVIEWED 상태로 변경)"]
    review --> docspr["finale-docs에 PR<br/>(card-data/cards/)"]
    docspr --> docsmain["finale-docs main 병합"]
    docsmain --> bump["백엔드 cards-bump 실행<br/>(매일 1회 · 수동)"]
    bump --> refpr["백엔드 cards.ref 갱신 PR → dev"]
    refpr --> ci["백엔드 CI: 카드 JSON 검증"]
    ci --> devdb["dev 배포 시 dev DB 적재<br/>(적재기 I5 미정)"]
    devdb --> rel["dev → main 릴리스"]
    rel --> proddb["prod 배포 시 prod DB 적재<br/>(dev에서 검증한 동일 카드 세트)"]
```

- 백엔드가 `finale-docs`의 최신 파일을 무작정 가져가지 않고 `cards.ref`(커밋 ID)로 버전을 고정하므로, `dev`에서 검증하지 않은 카드가 `prod`에 곧장 들어가는 일을 막을 수 있습니다.

---

## 8. 스키마 변경 흐름

DB 테이블이나 칼럼을 바꿔야 할 때 기준 문서(`finale-docs`)와 백엔드 마이그레이션 파일이 어긋나지 않게 맞추는 순서입니다.

```mermaid
flowchart LR
    a["finale-docs<br/>기준 schema.sql 수정 PR"] --> b["finale-docs main 병합"]
    b --> c["finale-backend<br/>새 V 파일 추가 PR<br/>(docs 커밋 링크 첨부)"]
    c --> d["CI: 임시 DB 적용 검증"]
    d --> e["dev 병합 → dev DB 적용"]
    e --> f["main 릴리스 → prod DB 적용"]
```

- 이미 병합된 `V` 파일은 수정·삭제하지 않으며, 변경이나 되돌리기가 필요할 때도 항상 **새 `V` 파일**을 추가합니다.

---

## 9. 모니터링 · 로그 · 알림 흐름

앱 서버의 지표와 로그를 수집해 Grafana에서 한눈에 보고, 장애가 나면 Discord(또는 monitoring EC2 자체 장애 시 이메일)로 알립니다.

```mermaid
flowchart LR
    subgraph APPEC2["앱 EC2 (dev / prod)"]
        act["앱 내부 지표<br/>(Actuator · Micrometer)"]
        host["서버·컨테이너 지표<br/>(CPU · 메모리 · 디스크)"]
        logs["컨테이너 로그"]
        alloy["Grafana Alloy<br/>(env=dev|prod 라벨 부착)"]
        act --> alloy
        host --> alloy
        logs --> alloy
    end
    subgraph MONEC2["monitoring EC2 (공용)"]
        prom["Prometheus<br/>(지표 저장)"]
        loki["Loki<br/>(로그 저장)"]
        graf["Grafana<br/>(대시보드 · 알람)"]
        cwa["CloudWatch Agent<br/>(자체 디스크·메모리 감시)"]
    end
    alloy -- "지표 전송" --> prom
    alloy -- "로그 전송" --> loki
    cw["CloudWatch<br/>(EC2 · RDS 지표)"] --> graf
    prom --> graf
    loki --> graf
    team(["팀원 PC"]) -. "SSM 포트 포워딩 터널<br/>(localhost:3000)" .-> graf
    graf -- "prod 장애 알람" --> alerts["#finale-alerts<br/>Discord"]
    cwa --> cw
    cw -- "monitoring EC2 자체 장애<br/>(상태·디스크·메모리)" --> sns["SNS 이메일"]
    gha["GitHub Actions"] -- "배포 결과" --> deploych["#finale-deploy<br/>Discord"]
```

- **알림**: 우선 Discord만 연결하며, Mattermost는 추후 필요 시 같은 채널명으로 추가합니다.
- **Grafana 접속**: 3000 포트를 인터넷에 열지 않고, 팀원 PC에서 **SSM 포트 포워딩** 터널을 열어 `http://localhost:3000`으로 접속합니다(명령어는 `setup.md` 5.1절 참조).
- **monitoring EC2 자체 감시**: Grafana 자체가 죽으면 Grafana 알람도 못 오기 때문에, monitoring EC2의 상태·디스크·메모리 이상만 CloudWatch Agent → CloudWatch → SNS 이메일로 받습니다.

---

## 10. 버전 업데이트 흐름

라이브러리나 서버 이미지 버전을 최신으로 유지하되, 운영 서버가 갑자기 깨지지 않도록 검증 순서를 지키는 흐름입니다.

```mermaid
flowchart TD
    dep(["Dependabot이 매주<br/>업데이트 PR 생성 → dev"]) --> major{"메이저 버전<br/>업데이트인가?"}
    major -- 예 --> human["사람이 변경 내역 확인 후<br/>직접 병합"]
    major -- 아니오 --> auto["CI 통과 시 자동 병합"]
    human --> devenv["dev 환경에 먼저 반영"]
    auto --> devenv
    devenv --> rel["dev → main 릴리스 PR<br/>(리뷰 1명) 때 prod 반영"]
    rel --> mon["monitoring EC2는<br/>수동 워크플로로 갱신"]
```

---

## 11. dev DB 초기화 (수동, dev 전용)

개발 도중 `dev` DB 데이터가 꼬이거나 마이그레이션 번호를 정리해야 할 때만 수동으로 초기화하는 절차입니다. (`prod`에서는 실행 불가)

```mermaid
flowchart LR
    run(["초기화 워크플로 수동 실행"]) --> notice["#finale-deploy에 사전 공지"]
    notice --> lock["배포 락 획득"]
    lock --> stop["dev 앱 일시 중지"]
    stop --> clean["기존 테이블·데이터 비우기<br/>(flyway clean, 이 실행에서만 허용)"]
    clean --> mig["V1부터 전체 스키마 다시 생성<br/>(flyway migrate)"]
    mig --> load["카드 데이터 다시 적재<br/>(적재기 I5 미정)"]
    load --> start["dev 앱 다시 시작"]
```

---

## 12. 개인정보 파기 흐름

비회원 프로필이 마지막 사용일로부터 90일 동안 쓰이지 않으면 매일 새벽 인프라 cron이 자동 삭제하는 흐름입니다.

```mermaid
flowchart LR
    cron(["인프라 cron 실행<br/>(매일 03:00 KST, dev·prod 각각)"]) --> del["마지막 사용일(last_used_at) 기준<br/>90일 지난 비회원 프로필 삭제<br/>(파기 전용 DB 계정)"]
    del --> cascade["연결된 소비·결제수단·추천 기록<br/>함께 자동 삭제 (CASCADE)"]
    cascade --> log["실행 시각·삭제 건수·상태 로그<br/>(Loki 수집)"]
    log -- "실패(status=fail)" --> alert["#finale-alerts<br/>Discord 알람"]
```

- **보관 기간 (12/12 확정)**: 마지막 사용일로부터 **90일**이며, 유효한 `owner_token` 쿠키가 붙은 모든 요청(카드 조회 포함) 시 `last_used_at`(하루 1회)과 쿠키 만료(90일)가 함께 연장됩니다. 회원 프로필(`member_id` 있음)은 파기 대상이 아닙니다.
- **파기 확인**: Grafana DB 행 수 패널은 두지 않고, Loki 로그와 파기 cron 실패 시 Discord 알람으로 정상 동작을 확인합니다(세부 설정은 `setup.md` 10장 참고).
