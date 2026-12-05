# MindGate — 앱을 열기 전에 내 마음부터 적기

YouTube·Instagram·게임 아이콘을 누르면 MindGate가 대신 열리고,
앱 화면은 모두 영어입니다. 메모 화면 하단의 `Do you really want to open the app?` 카드에서
**[No]는 항상 누를 수 있고**, **[Yes]는 1분 경과 + 50자(공백 제외) 이상**일 때만 활성화됩니다.
`Yes`를 눌러야만 원래 앱이 열리고, 쓴 기록은 **메모(Notes) 앱의 `Before Opening Apps` 폴더**에
`2026-11-28 14:05 YouTube` 같은 제목으로 저장됩니다.

| 버전 | 위치 | 방식 | 설치 |
|---|---|---|---|
| **iPhone** | `Sources/` | SwiftUI 앱 + 단축어 자동화 | 아래 4~5장 |
| **노트북(PC)** | `desktop/` | Chrome / Edge 확장 프로그램 | [9장](#9-노트북pc-버전--chrome--edge-확장-프로그램), 자세히는 [`desktop/README.md`](desktop/README.md) |

두 버전 모두 규칙(1분 / 50자 / 직접 고르는 사용 시간 1분~2시간 59분), 화면 문구, 기록 형식이 같습니다.

---

## 1. iOS에서 가능한 것과 불가능한 것

| 원하는 동작 | iOS에서 | 이 앱의 해법 |
|---|---|---|
| 다른 앱 아이콘 탭을 가로채기 | 일반 앱 API로는 불가 | **단축어(Shortcuts) 개인용 자동화 "앱 → 열릴 때"** 트리거 사용 |
| 1분 동안 홈 스와이프·앱 전환 자체를 막기 | 불가 (홈 제스처는 OS가 처리. 사용 가능한 건 '사용법 유도(Guided Access)'뿐이며 사용자가 직접 켜야 함) | **빠져나가도 소용없게** 설계 (아래) |

"무슨 짓을 해도 안 꺼지게"는 다음 4가지로 실질적으로 구현합니다.

1. **나가면 시간이 멈춤** — 타이머는 MindGate가 화면 앞에 있을 때만 흐릅니다(글을 입력하는 동안에도 계속 흐름). 홈에서 1분 기다려도 소용없음.
2. **다시 YouTube를 눌러도 또 MindGate** — 통과권이 없으면 자동화가 매번 다시 MindGate를 엽니다. 쓰던 글·경과 시간은 그대로 이어집니다.
3. **강제 종료해도 복원** — 앱 스위처에서 밀어서 꺼도 세션이 저장돼 있어 다시 기록 화면으로 시작합니다.
4. **화면에 출구가 없음** — 기록 화면에는 뒤로가기/닫기/다른 탭이 없고, 공백으로 50자를 채우는 꼼수도 막혀 있습니다.

`Yes`가 활성화되면 카드에 **Open for [시간] [분]** 선택이 나타나 앱을 열어둘 시간을 **1분 ~ 2시간 59분, 1분 단위**로 고릅니다
(**기본값 없음** — 매번 직접 골라야 `Yes`가 눌립니다). `Yes`를 누르면 **그 시간만큼**(알람에 맞춰 다음 정각 분까지) 통과권이 생기고, 그 외의 유예 시간은 없습니다.

- **시간이 남아 있으면** 앱을 껐다 켜도, 다른 앱에 갔다 와도 MindGate 없이 바로 열립니다(`Check Pass` = 참).
  통과권이 없으면 "YouTube 열림 → 자동화 → MindGate → YouTube 열림 → …" 무한 루프가 생기기 때문에도 필요합니다.
- **시간이 다 되면** 다음에 앱을 열 때 다시 MindGate(1분 / 50자)가 뜹니다.
  **앱을 쓰는 도중에** 끝나면 그 시각에 바로 *"Time's up for YouTube"* 알림이 오고, MindGate를 거칠 때까지 **1분마다 다시** 옵니다(최대 15회). 누르면 바로 기록 화면이 열립니다.
- MindGate 홈의 **Open now**에서 지금 열려 있는 앱과 **언제까지**인지 확인할 수 있습니다.
  > iOS는 일반 앱이 실행 중인 다른 앱 위로 스스로 튀어나오는 것을 허용하지 않습니다(스크린 타임 API만 가능, 7장 참고).
  > 사용 중 만료 때 자동으로 전환하려면 [5-C 알람 연동](#5-c-시간이-다-되면-자동으로-mindgate로-전환-알람-연동)을 설정하세요. 설정하지 않으면 **알림**으로만 알리고, 앱을 나갔다 다시 열면 자동화가 MindGate를 띄웁니다. 처음 실행할 때 **알림 허용**을 눌러 주세요.

## 2. 흐름

```
[YouTube 아이콘 탭]
      │  (단축어 자동화: 앱이 열릴 때)
      ▼
MindGate: Check Pass ──참──▶ 아무것도 안 함 → YouTube 그대로 사용
      │ 거짓
      ▼
MindGate: Open Journal → 1분 타이머 + 50자 작성
      │ [No]는 언제나 가능 / 두 조건 충족 시 [Yes] 활성화
      ▼
 "정말 앱을 여실건가요?"
   ├─ Yes (사용 시간 선택) → 통과권 + 만료 알림 예약 → 단축어로 메모 앱 저장 → youtube:// 로 이동
   │        └ 시간 만료 → "Time's up" 알림 → 누르면 다시 기록 화면
   └─ No  → (쓴 내용이 있으면) 단축어로 메모 앱 저장 → MindGate 홈 화면
```

## 3. 파일 구성

| 파일 | 역할 |
|---|---|
| `Sources/MindGateApp.swift` | 앱 진입점, 화면 전환, `mindgate://gate?app=youtube` URL 처리 |
| `Sources/GateStore.swift` | 세션 상태, foreground 전용 타이머, 조건 판정, Yes/No 처리, 강제종료 복원 |
| `Sources/GateView.swift` | 기록 화면 + 화면 안 Yes/No 카드 |
| `Sources/GateIntents.swift` | 단축어에 노출되는 `Check Pass` / `Open Journal`, 알람 연동 동작 3개 |
| `Sources/AudioGuard.swift` | (선택, 기본 꺼짐) 기록 중 다른 앱 소리 정지 — 켜면 음악도 멈춤 |
| `Sources/NotesExporter.swift` | 단축어를 통해 메모 앱 폴더에 저장 (제목: 날짜 시간 앱이름) |
| `Sources/PassStore.swift` | 'Yes' 이후 고른 시간만큼 통과권 (루프 방지, 재실행해도 유지) |
| `Sources/PassExpiryNotifier.swift` | 통과권 만료 알림 예약, 알림을 누르면 기록 화면 열기 |
| `Sources/JournalStore.swift` | 앱 내부 백업 기록(JSON, 파일 보호) |
| `Sources/HomeView.swift` | 지난 기록, 참은 횟수, 단축어 이름·게임 URL 스킴 설정 |
| `Sources/TargetApp.swift` | 대상 앱 목록·URL 스킴, 규칙 상수(60초/50자/사용 시간 1~179분) |
| `project.yml` | XcodeGen 프로젝트 정의 |
| `.github/workflows/build.yml` | Mac 없이 GitHub의 클라우드 Mac에서 서명 안 된 .ipa 빌드 |
| `desktop/extension/` | 노트북용 Chrome/Edge 확장 프로그램 (9장) |
| `desktop/harden.ps1` | (선택) 노트북 브라우저의 시크릿·게스트 모드 끄기 |
| `desktop/README.md` | 노트북 버전 상세 설명 |

## 4-A. Mac 없이 빌드·설치 (Windows + GitHub Actions + Sideloadly)

**1) GitHub에 올리기**
1. github.com에서 새 저장소 생성 (예: `mindgate`). **Public이면 macOS 빌드가 무료**, Private이면 월 무료 사용량에서 차감됩니다.
2. 이 프로젝트 폴더(`11_iphone app block`)를 그대로 저장소 최상위로 올립니다 (`project.yml`, `Sources/`, `.github/`가 루트에 있어야 함).
   ```powershell
   cd "C:\jaewon_kim\02_projects\11_iphone app block"
   git init -b main
   git add .
   git commit -m "MindGate 첫 버전"
   git remote add origin https://github.com/<내 아이디>/mindgate.git
   git push -u origin main
   ```

**2) 빌드**
- push하면 자동 실행됩니다. 수동 실행: 저장소 → **Actions** → *Build unsigned IPA* → **Run workflow**
- 5~10분 뒤 초록 체크가 뜨면 실행 화면 하단 **Artifacts → MindGate-ipa** 다운로드 → 압축 풀면 `MindGate.ipa`
- 빨간 X(실패)면 **xcodebuild-log** 아티팩트나 *Build* 단계 로그의 `error:` 줄을 확인하세요.

**3) iPhone에 설치 (Windows)**
1. PC에 Apple 공식 **iTunes**(또는 Apple Devices 앱) 설치 — Sideloadly가 iPhone 드라이버로 사용
2. PC에 **Sideloadly** 설치 (sideloadly.io) → iPhone을 USB로 연결 → `MindGate.ipa`를 끌어다 놓기
3. Apple ID 입력 → **Start** (로그인은 직접 하세요. 무료 계정이면 별도 개발용 Apple ID를 추천)
4. iPhone: **설정 → 일반 → VPN 및 기기 관리**에서 내 Apple ID 개발자 앱 **신뢰**
5. iPhone: **설정 → 개인정보 보호 및 보안 → 개발자 모드** 켜기 → 재시동
6. MindGate를 **한 번 실행** → 이제 단축어 앱에 MindGate 동작이 보입니다 (5-A, 5-B로 진행)

> 무료 Apple ID: **7일마다 만료** → Sideloadly로 다시 설치(기록은 앱 데이터에 남음). 이렇게 설치한 앱은 최대 3개.
> 연 $99 Apple Developer Program에 가입하면 1년짜리 서명이 가능합니다.

**4) iPad에 설치**
같은 `MindGate.ipa`가 iPhone·iPad 겸용(유니버설)이라 iPad 화면 비율에 맞춰 전체 화면으로 실행됩니다(가로·세로·Split View 지원).
1. iPad를 USB로 연결하고 위 1~6단계를 그대로 반복 (신뢰·개발자 모드는 기기마다 따로)
2. 5-A, 5-B 단축어도 iPad에서 확인하세요. 단축어는 iCloud로 넘어올 수 있지만 **앱 열릴 때 트리거는 기기마다 따로** 켜야 할 수 있습니다.
3. 통과권·앱 내부 기록은 기기마다 따로 저장됩니다. 7일 만료도 기기마다 따로 적용됩니다.

> 이전(iPhone 전용) 버전을 iPad에 설치했다면, 같은 Apple ID로 새 ipa를 다시 설치하면 기록을 유지한 채 iPad 화면 비율로 바뀝니다.

## 4-B. Mac이 있을 때 빌드 (Xcode 15 이상)

**방법 A — XcodeGen**
```bash
brew install xcodegen
xcodegen generate
open MindGate.xcodeproj
```

**방법 B — 수동**
1. Xcode → New Project → iOS App (SwiftUI, 이름 MindGate, iOS 17+)
2. 기본 생성된 `ContentView.swift`, `MindGateApp.swift` 삭제 후 `Sources/*.swift` 전부 추가
3. Target → Info → **URL Types**에 Scheme `mindgate` 추가
4. Info → `LSApplicationQueriesSchemes`에 `youtube`, `instagram`, `shortcuts` 추가

그다음 Signing에서 본인 Apple ID(무료 계정도 가능, 7일마다 재설치)로 서명하고 iPhone에 설치 → **한 번 실행**해야 단축어 앱에 MindGate 동작이 나타납니다.

## 5-A. 메모 저장용 단축어 만들기 (1회)

iOS는 다른 앱이 메모 앱에 직접 쓰는 API를 주지 않으므로, 메모 앱 저장은 단축어가 대신합니다.

1. **메모** 앱에서 폴더 **`Before Opening Apps`** 를 만듭니다.
2. **단축어** 앱 → **단축어** 탭 → **+** → 이름을 정확히 **`MindGate Save Note`** 으로 지정
3. 단축어 세부사항(ⓘ)에서 *입력 받기*를 켜고 유형을 **텍스트**로 둡니다.
4. 액션 **`메모 생성`** 추가 → 본문: **단축어 입력**, 폴더: **Before Opening Apps**
5. 저장. (MindGate가 본문 첫 줄에 `2026-11-28 14:05 YouTube`를 넣으므로 메모 앱이 그 줄을 제목으로 씁니다.)

> 폴더 이름을 바꾸려면 메모 앱에서 새 폴더를 만들고 이 단축어의 [메모 생성] 폴더만 바꾸면 됩니다.
> 단축어 이름을 바꿨다면 MindGate 홈 → *메모 저장 단축어 이름*에 같은 이름을 입력하세요.
> 저장 순간 단축어 앱이 잠깐(0.5초 정도) 보였다가 YouTube 또는 MindGate로 넘어갑니다. x-callback 방식의 정상 동작입니다.

## 5-B. 앱 가로채기 자동화 설정 (iPhone에서, 앱마다 1회)

1. **단축어** 앱 → 하단 **자동화** → **+** (새로운 자동화)
2. **앱** 선택 → *앱 선택*에서 **YouTube** 체크 → **열려 있음** 선택 → **즉시 실행** 선택 → 다음
3. **새로운 빈 자동화** → 아래 액션 추가:
   1. `Check Pass` (MindGate) → 앱: **YouTube**
   2. `만약(If)` → 입력: *Check Pass* 결과, 조건: **거짓(false)**
   3. If 블록 안에: `Open Journal` (MindGate) → 앱: **YouTube**
4. 저장. **"실행 시 알림"은 꺼두세요.**
5. Instagram, 게임도 같은 방식으로 각각 만듭니다 (앱 파라미터만 Instagram/게임으로).

> 게임은 URL 스킴이 앱마다 달라서, MindGate 홈의 *Game URL scheme*에 입력하면 'Yes' 후 자동으로 열립니다.
> 모르면 비워두세요. 'Yes'를 누른 뒤 홈에서 게임 아이콘을 다시 누르면 고른 시간 동안은 통과됩니다.
> 게임이 여러 개면 2번 단계에서 여러 앱을 체크해도 됩니다.

## 5-C. 시간이 다 되면 자동으로 MindGate로 전환 (알람 연동)

iOS는 앱이 스스로 앞으로 나오는 것을 막으므로, **시계 알람**을 신호로 씁니다. 만료 시각에 알람이 울리고, 단축어 자동화가 MindGate로 전환합니다.
알람은 분 단위라서 통과권은 **다음 정각 분까지**(최대 59초 추가) 유지됩니다.

**1) `MindGate Save Note` 단축어에 알람 만들기 추가** (5-A의 [메모 생성] 아래에)
1. `Get Alarm Time` (MindGate)
2. `만약(If)` → 입력: *Get Alarm Time* 결과, 조건: **값이 있음(has any value)**
3. If 블록 안에: `알람 생성(Create Alarm)` → 시각: *Get Alarm Time* 결과, 이름: `MindGate`
4. **알람 소리는 None(없음)**: [알람 생성] 액션을 펼쳐 **Sound** 항목이 있으면 **None**을 고릅니다.
   항목이 없으면 단축어를 한 번 실행해 만들어진 알람의 Sound를 시계 앱에서 확인하세요. 시계 앱에서 마지막으로 고른 소리를 따라가는지는
   iOS 버전에 따라 다를 수 있으니, 알람을 하나 편집해 Sound를 **None**으로 저장한 뒤 다시 실행해 확인합니다.
   진동까지 없애려면 같은 화면의 **Haptics**도 **None**으로 둡니다. 소리가 없어도 알람 화면은 뜹니다.

**2) 알람 자동화 만들기** (1회, 앱 공통)
1. 자동화 → **+** → **알람** → **아무 알람이나(Any Alarm)** → **울릴 때(Goes Off)**
2. `Check Time's Up` (MindGate)
3. `만약(If)` → 입력: *Check Time's Up* 결과, 조건: **참(true)**
4. If 블록 안에: `Open Journal When Time's Up` (MindGate)
5. **Automation 켬**, **Notify 끔** (구버전 화면이면 **즉시 실행**)

다른 알람(기상 알람 등)이 울릴 때는, 통과권이 방금(5분 이내) 끝난 경우가 아니면 아무 일도 일어나지 않습니다.
타이머는 이 트리거를 실행하지 않습니다. 울린 `MindGate` 알람이 시계 앱 목록에 남으면 직접 지우세요.

## 6. 소리 — 듣던 음악은 끊기지 않음 (기본)

MindGate는 기본적으로 **오디오를 전혀 건드리지 않습니다.** 블루투스 헤드폰으로 듣던 음악(Apple Music, Spotify 등)은
MindGate가 떠 있는 동안에도 계속 나옵니다.

- YouTube·Instagram은 MindGate가 앞으로 오면 **스스로 영상을 멈추므로**, 대부분 따로 막을 필요가 없습니다.
- 예외: YouTube Premium **백그라운드 재생 / PiP**는 계속 재생됩니다.

**선택 기능 — Pause other audio while writing** (MindGate 홈 → *Audio*, 기본 꺼짐)
켜면 기록하는 동안 다른 앱과 섞이지 않는 `.playback` 오디오 세션을 켜서(`AudioGuard`) Premium 백그라운드 재생까지 멈춥니다.
하지만 iOS에는 **특정 앱의 소리만 골라 끄는 API가 없어서**, 이 신호는 소리를 내는 **모든 앱**에 가므로 듣던 음악도 함께 멈추고 자동으로 다시 재생되지 않습니다.
음악을 지키려면 꺼 두세요.

**한계(iOS 구조상 못 막는 것):** 자동화가 MindGate를 띄우기까지 약 0.3~1초 동안은 YouTube가 먼저 열립니다.
그 사이 YouTube가 **소리 있는 영상(예: 쇼츠)** 을 자동 재생하면, MindGate가 아니라 **YouTube 자신이** 음악을 멈춥니다.
이건 YouTube 앱의 동작이라 MindGate가 막을 수 없습니다. 이 경우 음악 앱(또는 헤드폰 재생 버튼)으로 다시 재생하세요.

## 7. 남는 허점과 강화 방법

- **자동화를 직접 끄거나 삭제하면** 우회됩니다. 이건 iOS가 사용자에게 보장하는 권한이라 막을 수 없습니다. 더 강하게 하려면:
  - **스크린 타임 → 콘텐츠 및 개인정보 보호 제한 → 암호**를 다른 사람이 설정해 두고 단축어 앱 사용을 제한하는 식으로 스스로 묶어둘 수 있습니다.
  - **고급 버전:** Apple의 Screen Time API(`FamilyControls` + `ManagedSettings` + `DeviceActivity`)로 대상 앱 자체를 *차단 방패(Shield)*로 막고, 'Yes'를 눌렀을 때만 고른 시간 동안 방패를 해제하는 방식(사용 중 만료 시 앱 위로 바로 방패가 뜸). 우회가 훨씬 어렵지만 **Family Controls 권한(Apple 승인 필요)**, 유료 개발자 계정, 앱 확장 3개가 필요합니다. 원하면 이 버전도 작성할 수 있습니다.
- 1분 동안 **물리적으로** 앱 전환을 막고 싶다면, 설정 → 손쉬운 사용 → **사용법 유도**를 켜두고 기록할 때 측면 버튼 3번 클릭으로 직접 잠글 수 있습니다(일반 앱이 자동으로 켜는 건 불가).

## 8. 수정하기 쉬운 값 (`TargetApp.swift`의 `Rules`)

```swift
static let requiredSeconds = 60       // 최소 기록 시간
static let requiredChars = 50         // 최소 글자 수(공백 제외)
static let minPassMinutes = 1         // 'Yes' 시간 선택 최솟값
static let maxPassMinutes = 179       // 최댓값 (2시간 59분), 기본값은 없음(매번 선택)
```

## 9. 노트북(PC) 버전 — Chrome / Edge 확장 프로그램

노트북에서 YouTube는 브라우저(또는 브라우저로 설치한 YouTube 웹앱)로 열리므로,
iPhone의 "단축어 자동화" 역할을 **브라우저 확장 프로그램**이 맡습니다.
`youtube.com` / `instagram.com` 페이지가 **뜨기 전에** 같은 기록 화면으로 바뀌고,
`Yes`를 누르면 원래 열려던 주소로 이동합니다.

| iPhone | 노트북 |
|---|---|
| 단축어 자동화가 앱 열기를 가로챔 | 사이트 접속 요청 자체를 기록 화면으로 바꿈 (영상 내부 이동·뒤로가기도 감지) |
| 고른 시간(1분~2시간 59분) 통과권, 사용 중 만료 시 알림 | 통과권이 있는 동안만 가로채기 해제, 만료되면 **열려 있던 탭도 즉시** 기록 화면으로 바뀜 |
| 앱을 나가면 타이머 멈춤 | 탭이 앞에 있고 창이 선택된 상태일 때만 시간이 흐름 |
| 강제 종료해도 이어서 작성 | 탭·브라우저를 닫아도 글과 경과 시간 유지 |
| YouTube 소리 차단 | 기록 중 모든 YouTube/Instagram 탭의 영상 일시정지 |
| 홈 화면(지난 기록) | 툴바의 **M** 아이콘 → 홈 화면 (지난 기록, 참은 횟수, 남은 통과권) |
| 메모 앱 `Before Opening Apps` 폴더 | `다운로드\Before Opening Apps\2026-11-28 14-05 YouTube.txt` (백업용 사본) |

### 설치 (브라우저마다 1회)

1. 주소창에 `chrome://extensions` (Edge는 `edge://extensions`) → **개발자 모드** 켜기
2. **압축해제된 확장 프로그램을 로드합니다** → `desktop\extension` 폴더 선택
3. 툴바 🧩 아이콘 → **MindGate for Desktop** 옆 📌 (고정)
4. 설정 → 다운로드 → **"다운로드 전에 각 파일의 저장 위치 확인" 끄기**
5. `youtube.com` 접속 → 기록 화면이 뜨면 완료

> 확장은 이 폴더에서 직접 실행되므로 **프로젝트 폴더를 옮기거나 지우지 마세요.**
> 코드를 고친 뒤에는 확장 관리 페이지에서 MindGate 카드의 ↻를 누르세요.
> 시크릿 창 우회를 막으려면 관리자 PowerShell에서 `desktop\harden.ps1`을 실행합니다.

설계 근거, 파일별 역할, 남는 허점은 [`desktop/README.md`](desktop/README.md)를 보세요.
