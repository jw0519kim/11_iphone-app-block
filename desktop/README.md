# MindGate for Desktop — 노트북에서 YouTube를 열 때

iPhone 버전(`../Sources`)과 같은 규칙을 **Chrome / Edge 확장 프로그램**으로 구현했습니다.

- `youtube.com`(또는 `instagram.com`)을 열면 페이지가 **뜨기 전에** MindGate 기록 화면으로 바뀝니다.
- **[No]는 항상** 누를 수 있고, **[Yes]는 1분 경과 + 50자(공백 제외)** 이상일 때만 활성화됩니다.
- `Yes`가 활성화되면 **Open for [시간] [분]** 으로 사이트를 열어둘 시간을 **1분 ~ 2시간 59분**(1분 단위) 고릅니다. 기본값이 없어서 매번 골라야 `Yes`가 눌립니다.
  `Yes` → 원래 열려던 주소로 이동 + 그 시간만큼 통과권. `No` → MindGate 홈.
- 통과권이 남아 있으면 탭·브라우저를 껐다 켜도 바로 열리고, **시간이 다 되면 보고 있던 탭도 즉시(최대 1분 이내)** 기록 화면으로 바뀌어 다시 1분 / 50자를 요구합니다.
- 쓴 기록은 **다운로드 폴더 안 `Before Opening Apps` 폴더**에 `2026-11-28 14-05 YouTube.txt`로 저장됩니다
  (Windows 파일명에는 `:`를 못 써서 `14-05`). 확장 프로그램 내부에도 백업됩니다.

## 1. 왜 확장 프로그램인가

| 방법 | 판단 |
|---|---|
| **브라우저 확장 (채택)** | 노트북의 YouTube는 사실상 브라우저(또는 브라우저 기반 PWA). 페이지 로드 전에 가로채고, 원래 주소로 돌려보내고, 탭 소리까지 제어 가능 |
| hosts 파일 차단 | 막기만 가능. "1분 쓰고 Yes면 열기"가 안 됨 |
| PowerShell로 브라우저 창 제목 감시 | 이미 페이지가 뜬 뒤라 늦고, 소리가 남. 우회도 쉬움 |

> Windows용 "YouTube 앱"은 Chrome/Edge에서 설치한 PWA이므로 같은 확장이 그대로 적용됩니다.

## 2. iPhone 기능과의 대응

| iPhone (`Sources/`) | 노트북 (`desktop/extension/`) |
|---|---|
| 단축어 자동화 "앱이 열릴 때" | `declarativeNetRequest` 리디렉션 — 네트워크 요청 단계에서 `gate.html`로 교체 |
| `Check Pass` (고른 시간 통과권) | `passes` 저장 + 통과권 동안만 해당 사이트 규칙 제거, 만료 시 `alarms`로 규칙 복원 + 열린 탭을 기록 화면으로 |
| 만료 알림 → 기록 화면 | 알림 없이 열린 탭을 바로 기록 화면으로 전환 (iPhone보다 강함) |
| 나가면 타이머 멈춤 (foreground 전용) | 탭이 **보이고 창에 포커스가 있을 때만** 1초씩 증가 |
| 다시 YouTube를 눌러도 또 MindGate, 글 이어짐 | 세션(글·경과 시간)을 `chrome.storage.local`에 저장 → 탭을 닫든 브라우저를 끄든 복원 |
| 출구 없는 화면 | 홈 화면을 열어도 세션이 있으면 기록 화면으로 되돌림, 탭 닫기 시 경고 |
| `AudioGuard` (소리 차단) | 세션 중 모든 YouTube/Instagram 탭의 `video`/`audio`를 일시정지. 끝나도 자동 재생 안 함 |
| 메모 앱 `Before Opening Apps` 폴더 | 다운로드 폴더 `Before Opening Apps\날짜 시간 앱.txt` (UTF-8 BOM, 메모장에서 한글 정상) |
| `HomeView` | `home.html` — 지난 기록, 참은 횟수, 남은 통과권, 저장 설정 (툴바의 MindGate 아이콘 클릭) |

추가로 노트북에만 있는 구멍도 막았습니다.

- **뒤로/앞으로 가기 캐시**, **YouTube 내부 이동(SPA)**, YouTube 서비스워커가 직접 띄운 페이지처럼
  네트워크를 거치지 않는 이동은 `webNavigation`으로 한 번 더 잡습니다.
  → 통과권이 끝나면 열려 있던 YouTube 탭은 영상 시청 중이어도 기록 화면으로 바뀝니다(만료 알람 + 1분 주기 점검).
- 기록 화면을 여러 탭에 띄워도 포커스된 탭 하나만 시간이 흐르고, 글은 탭끼리 동기화됩니다.
- 다른 사이트에 **삽입된 YouTube 영상(embed)** 은 막지 않습니다(최상위 페이지만 대상).

## 3. 설치 (Chrome 또는 Edge, 1회)

1. 주소창에 `chrome://extensions` (Edge는 `edge://extensions`) 입력
2. 오른쪽 위(Edge는 왼쪽) **개발자 모드** 켜기
3. **압축해제된 확장 프로그램을 로드합니다** → 이 폴더 선택:
   `C:\jaewon_kim\02_projects\11_iphone app block\desktop\extension`
4. 퍼즐 아이콘 → **MindGate for Desktop** 고정(📌) — 클릭하면 홈 화면
5. **설정 → 다운로드 → "다운로드 전에 각 파일의 저장 위치 확인"을 끄기**
   (켜져 있으면 Yes/No 때마다 저장 창이 뜹니다)
6. MindGate 카드의 **세부정보** → **시크릿 모드에서 허용**(Edge: **InPrivate에서 허용**) 켜기
   — 켜지 않으면 시크릿 창에서는 막히지 않습니다. 꺼져 있으면 홈 화면 맨 위에 경고가 뜹니다.
7. `youtube.com` 접속 → 기록 화면이 뜨면 성공 (시크릿 창 `Ctrl+Shift+N`에서도 한 번 확인)

## 3-0. 업데이트 (코드가 바뀐 뒤 노트북에 반영하기)

확장은 이 폴더의 파일을 **그대로** 읽어 실행하므로, 파일만 최신으로 만들고 브라우저에서 새로고침하면 됩니다.
다시 설치할 필요는 없고 **기록·통과권·설정도 그대로 남습니다.**

1. 최신 코드 받기 — 이 노트북에서 직접 고쳤다면 건너뛰고, GitHub 등에서 받는다면:
   ```powershell
   cd "C:\jaewon_kim\02_projects\11_iphone app block"
   git pull
   ```
2. `chrome://extensions` (Edge: `edge://extensions`) → MindGate 카드의 **↻(새로고침)** 클릭
3. 카드의 버전이 올라갔는지 확인 (예: 1.0.0 → **1.1.0**)
4. 이미 열려 있던 YouTube 탭·기록 화면 탭은 **한 번 닫았다가 다시 열기** (예전 코드로 떠 있으므로)
5. Chrome과 Edge 둘 다 설치했다면 **각 브라우저에서 따로** 2~4를 반복

> 새로고침 후 오류가 나면 카드의 **오류** 버튼이나 **서비스 워커** 링크로 내용을 확인하세요.
> 1.1.0으로 올리면 "시크릿 모드에서 허용"이 꺼져 있을 때 홈 화면이 자동으로 열려 켜는 방법을 안내합니다.

> 확장은 이 폴더에서 직접 실행되므로 **프로젝트 폴더를 옮기거나 지우지 마세요.**
> 브라우저 시작 시 "개발자 모드 확장 프로그램 사용 중지" 알림이 뜨면 **닫기만** 하세요.

## 3-1. 쓴 기록 보기

MindGate는 별도 프로그램이 아니라 **브라우저 안에서만** 동작합니다(바탕화면·시작 메뉴에 없음).

- **평소:** 툴바의 **M** 아이콘 → 홈 화면에서 지난 기록 전체, 참은 횟수, 남은 통과권을 봅니다.
  홈 화면 주소(`chrome-extension://<확장 ID>/home.html`)를 즐겨찾기 바에 추가하면 한 번에 열립니다.
  확장 ID는 확장 관리 페이지의 MindGate 카드에 표시됩니다.
- **백업:** `다운로드\Before Opening Apps\*.txt` — 확장을 삭제하면 브라우저 안 기록은 함께 지워지므로
  이 파일이 사본 역할을 합니다. 필요 없으면 홈 화면 Settings에서 끌 수 있습니다.

## 4. 파일 구성

| 파일 | 역할 |
|---|---|
| `extension/manifest.json` | 권한·호스트 정의 (MV3) |
| `extension/config.js` | 규칙(60초/50자/사용 시간 1~179분), 대상 사이트 목록, 노트 제목·본문 형식 |
| `extension/background.js` | 리디렉션 규칙, 통과권, SPA/캐시 이동 감시, 소리 차단, Yes/No 처리, .txt 저장 |
| `extension/gate.html` · `gate.js` | 기록 화면 + "Do you really want to open the app?" 카드 |
| `extension/home.html` · `home.js` | 홈 화면 (지난 기록·설정) |
| `extension/style.css` | 화면 스타일 (라이트/다크 자동) |
| `harden.ps1` | (선택) 시크릿/InPrivate·게스트 모드 끄기 — 관리자 PowerShell |

## 5. 값 바꾸기 (`extension/config.js`)

```js
export const RULES = {
  requiredSeconds: 60, // 최소 기록 시간
  requiredChars: 50,   // 최소 글자 수(공백 제외)
  minPassMinutes: 1,       // 'Yes' 시간 선택 최솟값
  maxPassMinutes: 179,     // 최댓값 (2시간 59분), 기본값은 없음(매번 선택)
};
```

다른 사이트(예: TikTok)를 추가하려면 `TARGETS`에 항목을 넣고, `manifest.json`의 `host_permissions`에
`"*://*.tiktok.com/*"`를 추가한 뒤 확장을 새로고침하세요. `ruleId`는 겹치지 않게.

## 6. 남는 허점과 강화 방법

- **시크릿 창 / InPrivate**: 1.1.0부터 시크릿 창에서도 동작하지만(`"incognito": "split"`),
  브라우저 정책상 **"시크릿 모드에서 허용"은 사용자가 직접 켜야** 하고 언제든 다시 끌 수 있습니다.
  더 확실하게 하려면 관리자 PowerShell에서 `harden.ps1`을 실행해 Chrome·Edge의 시크릿·게스트 모드 자체를 끄세요(`-Undo`로 복구).
  적용 여부는 `chrome://policy`(Edge: `edge://policy`)에서 `IncognitoModeAvailability = 1`로 확인합니다.
  ```powershell
  cd "C:\jaewon_kim\02_projects\11_iphone app block\desktop"
  powershell -ExecutionPolicy Bypass -File .\harden.ps1
  ```
- **확장 끄기/삭제, 다른 브라우저(Firefox 등) 사용**: iPhone에서 자동화를 끄는 것과 같은 성격이라 완전히는 못 막습니다.
  더 강하게 하려면 Windows **가족 보호(Microsoft Family Safety)** 로 다른 브라우저 실행을 막거나,
  Chrome 정책 `ExtensionInstallForcelist`로 강제 설치(이 경우 확장을 패키징해 업데이트 URL로 배포해야 함)할 수 있습니다.
- 기록 화면 탭을 닫는 건 가능하지만 통과권이 생기지 않으므로 다시 YouTube를 열면 같은 글·시간에서 이어집니다.
