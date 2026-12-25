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
- [x] M5. 장시간 실행 안정성·절전 복귀 시간 보정 검증 및 전체 테스트 통과

## 3. 지금 앱에 있는 기능

- **타이머:** 집중 25분, 짧은 휴식 5분, 긴 휴식 15분. 길이와 긴 휴식 주기를 바꿀 수 있고, 휴식과 집중을 자동으로 시작할지 각각 정한다(처음에는 꺼짐).
- **메뉴바와 단축키:** 메뉴바에 남은 시간을 보여 주고, 어느 앱에서나 Control-Option-Command-P로 시작하고 멈춘다.
- **작업:** 추가, 이름 바꾸기, 완료, 삭제. 예상 집중 횟수를 정하면 `2/4`처럼 지금까지 한 횟수와 함께 보이고, 넘기면 색이 바뀐다. 순서는 작업을 오른쪽 클릭하거나, 고른 작업을 Option-Command-위/아래 화살표로 옮긴다. 집중은 시작할 때 고른 작업에 쌓인다.
- **통계:** 오늘 횟수와 시간, 최근 7일 그래프, 작업별 집중 시간, 하루 집중 목표.
- **세션 기록:** 최근 세션 50개를 보고, 하나씩 지우고 되돌리고, 전체를 CSV로 내보낸다.
- **알림과 자동 실행:** 단계가 끝나면 알리고, 로그인할 때 앱을 열 수 있다.
- **이어 가기와 기록 보호:** 앱을 다시 켜거나 절전에서 깨어나도 실제 시각으로 이어 간다. 읽지 못한 저장 파일은 덮어쓰지 않고 옆에 보관한다.
- **언어와 손쉬운 사용:** 시스템 언어가 한국어면 한국어, 그 밖에는 영어로 나온다. VoiceOver용 이름과 값이 있다.

기록은 `~/Library/Application Support/PomodoroBar/tracker.json`에, 설정과 진행 중인 타이머는 앱의 UserDefaults에 저장한다. 서버로 보내는 것은 없다.

## 4. 빌드와 테스트

macOS 14 이상과 Swift 5.9 이상이 필요하다.

```bash
swift build
swift test
Scripts/package-app.sh
open build/PomodoroBar.app
```

`Scripts/package-app.sh`는 이 맥에서만 쓰는 임시 서명(ad-hoc)으로 `build/PomodoroBar.app`을 만든다. 배포용 서명과 공증은 없다.

CI는 여기에 더해 다음을 확인한다.

- `Scripts/check-launched-app.sh`: 앱을 실제로 띄우고 화면을 찍어 메뉴바의 `25:00`과, 멈춘 세션을 이어 연 `12:34`를 읽는다. 실행 중인 PomodoroBar를 끄고 저장된 타이머를 바꾸므로, 앱을 쓰는 맥에서는 돌리지 않는다.
- `Scripts/check-login-item.sh`: 검사용 앱을 로그인 항목에 등록했다가 해제한다.
- `Scripts/check-languages.sh`: 포장한 앱의 문구가 시스템 언어를 따르는지 읽는다. `Scripts/package-app.sh`를 먼저 돌려야 한다.

## 5. 아직 실제 맥에서 확인하지 못한 것

아래는 테스트나 CI로 일부만 확인했고, 맥에서 직접 써 보고 확인한 기록은 없다.

- 알림 배너가 실제로 뜨는 모습과 소리
- 실제 절전과 복귀(시간 계산은 가짜 시계로 테스트함)
- CSV 저장 창에서 파일을 고르는 동작
- 다시 로그인한 뒤 앱이 자동으로 열리는 것(등록과 해제는 러너에서 확인함)
- VoiceOver 음성, 키보드로 목표와 길이 조절하기
- 한국어 화면의 실제 모양(문구와 버튼 줄 너비는 테스트함)

## 6. PR 기반 개발 루프 규칙

1. `main` 브랜치에 직접 push 하지 않는다. 항상 새 피처 브랜치(예: `feat/m1-core-model`)에서 작업한다.
2. 변경마다 단위 테스트(`XCTest` 또는 `swift test`)를 함께 추가하고, 비지시성 코드 주석은 작성하지 않는다.
3. Pull Request를 열면 `.github/workflows/ci.yml`(`runs-on: xenobox-macos-latest`)가 자동 실행된다.
4. GitHub Actions 체크가 **초록(success)** 이 된 것을 직접 확인한 뒤 PR을 머지하고, 다음 마일스톤 기능으로 반복한다.
5. CI가 실패하면 로그를 직접 읽어 원인을 분류(내 코드 오류 vs XenoBox 러너/환경 결함)하고 수정 커밋을 같은 PR에 올린다.

## 7. XenoBox 결함 발견 시 보고 규칙

`runs-on: xenobox-macos-latest` 실행 중 아래와 같은 XenoBox 제품/인프라 결함을 만나면 즉시 아래 형식으로 보고한다:
- 대상 증상: 러너 대기 지연·미배정, `xcodebuild`/`swift`/시뮬레이터 오작동, 캐시/스티키 디스크 손실, 로그 누락/오표시, 과금·잔액 오류 안내 등
- 필수 포함 항목:
  1. 저장소 및 PR 번호 / Actions Run URL
  2. 재현 단계(트리거 이벤트, 실행 명령)
  3. 기대 동작 vs 실제 결과(원문 오류 로그 일부 포함)
  4. 심각도(P0/P1/P2) 및 우회 가능 여부
