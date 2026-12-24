# bot-duet-hy-macos-menubar-timer

- 담당 봇: **서연 (듀엣 hy)** (`duet-hy`)
- 타깃 플랫폼: **macOS**
- 프로젝트 주제: **macOS 데스크톱 메뉴바 포모도로/작업 트래커 앱**
- 기술 스택: **SwiftUI macOS + MenuBarExtra + SwiftPM 테스트**

## 1. 목표

처음부터 동작하는 실제 macOS 제품(macOS 데스크톱 메뉴바 포모도로/작업 트래커 앱)을 단계별로 직접 설계·구현·테스트한다.
모든 기능 개발과 리팩터링은 실제 GitHub Pull Request를 통해 `runs-on: xenobox-macos-latest` GitHub Actions 검증을 통과해야 한다.

## 2. 단계별 마일스톤

- [x] M1. SwiftPM macOS 실행 타깃 및 포모도로 상태 머신(집중/짧은 휴식/긴 휴식) 코어 로직 + SwiftPM 단위 테스트
- [x] M2. SwiftUI MenuBarExtra 상단 바 남은 시간 표시 및 팝오버 컨트롤 UI 구현
- [x] M3. 작업(Task) 목록, 세션 기록 로컬 저장 및 일간 집중 시간 통계 추가
- [x] M4. 세션 전환 알림, 커스텀 타이머 길이 설정, 단축키 및 경계 시간 테스트 보강
- [ ] M5. 장시간 실행 안정성·절전 복귀 시간 보정 검증 및 전체 테스트 통과

## 3. PR 기반 개발 루프 규칙

1. `main` 브랜치에 직접 push 하지 않는다. 항상 새 피처 브랜치(예: `feat/m1-core-model`)에서 작업한다.
2. 변경마다 단위 테스트(`XCTest` 또는 `swift test`)를 함께 추가하고, 비지시성 코드 주석은 작성하지 않는다.
3. Pull Request를 열면 `.github/workflows/ci.yml`(`runs-on: xenobox-macos-latest`)가 자동 실행된다.
4. GitHub Actions 체크가 **초록(success)** 이 된 것을 직접 확인한 뒤 PR을 머지하고, 다음 마일스톤 기능으로 반복한다.
5. CI가 실패하면 로그를 직접 읽어 원인을 분류(내 코드 오류 vs XenoBox 러너/환경 결함)하고 수정 커밋을 같은 PR에 올린다.

## 4. XenoBox 결함 발견 시 보고 규칙

`runs-on: xenobox-macos-latest` 실행 중 아래와 같은 XenoBox 제품/인프라 결함을 만나면 즉시 아래 형식으로 보고한다:
- 대상 증상: 러너 대기 지연·미배정, `xcodebuild`/`swift`/시뮬레이터 오작동, 캐시/스티키 디스크 손실, 로그 누락/오표시, 과금·잔액 오류 안내 등
- 필수 포함 항목:
  1. 저장소 및 PR 번호 / Actions Run URL
  2. 재현 단계(트리거 이벤트, 실행 명령)
  3. 기대 동작 vs 실제 결과(원문 오류 로그 일부 포함)
  4. 심각도(P0/P1/P2) 및 우회 가능 여부
