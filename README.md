# ForUS

둘만의 메신저. 얘기만 하면 취향과 약속이 알아서 모입니다.

| 폴더 | 내용 |
|---|---|
| `prototype/` | 디자인과 모션을 정한 웹 시제품 |
| `ios/` | SwiftUI 앱 (iOS 17 이상). `Widget/` 은 홈과 잠금 화면 위젯, `Push/` 는 알림에 상대의 이름을 적는 확장 |
| `ios/Core/` | 화면과 상관없는 규칙: 개인정보 가리기, 날짜 읽기, 메모 정리, 색, 서버 통신 |
| `android/` | Kotlin 과 Compose 로 쓴 안드로이드 앱 (Android 10 이상). `core/` 는 아이폰의 `Core/` 와 같은 규칙, `app/` 은 화면과 위젯과 알림 |
| `server/` | Supabase. 두 사람을 잇고, 봉투를 배달하고, 지우는 일만 합니다. 사진, AI, 알림, 구독은 `functions/` |
| `legal/` | 개인정보 처리방침 초안. 앱 안에서도 이 파일을 그대로 보여 줍니다 |

진짜 서버에 붙이는 데 필요한 계정과 열쇠는 [SETUP.md](SETUP.md) 에 있습니다.

## 앱 열기 (맥)

```sh
brew install xcodegen
sh ios/setup.sh        # 글꼴을 받고 ForUS.xcodeproj 를 만듭니다
open ios/ForUS.xcodeproj
```

서버 주소가 없는 개발 빌드에는 가짜 상대가 들어 있습니다. 실행 인자로 처음 화면을 고릅니다.

| 인자 | 화면 |
|---|---|
| `-demo hello` | 가입 (기본) |
| `-demo name` / `-demo code` | 이름과 색 / 초대 코드 |
| `-demo chat` | 예시 대화가 있는 채팅 |
| `-past 1` | 지난 한 해의 예시 대화까지 넣기 (계절 리포트가 생긴다) |
| `-season autumn` | 그 계절의 리포트 배너 띄우기 |
| `-ai` | AI로 정리하기를 흉내 내기 (동의 화면부터) |
| `-ended` | 상대가 연결을 끊은 뒤 |
| `-glance` | 위젯과 알림까지 켜기 |
| `-locked` | 화면 잠금을 켠 채로 시작하기 |
| `-tints navy,charcoal` | 나와 상대의 색을 골라 시작하기 |
| `-dark` / `-speed 0.2` | 어두운 화면 / 모션 다섯 배 느리게 |

## 앱 열기 (안드로이드)

```sh
sh android/setup.sh    # 글꼴을 받습니다
```

Android Studio 로 `android/` 를 엽니다. 서버 주소가 없는 개발 빌드에는 여기에도 가짜 상대가 들어 있고, 같은 이름의 값으로 처음 화면을 고릅니다.

```sh
adb shell am start -n com.b1ueseoyoung.forus/.MainActivity --es demo chat --es past 1
```

## 서버 켜기

```sh
cd server
supabase start      # Docker 필요
supabase test db
```

## 빌드와 검사

`app` 브랜치에 올리면 GitHub 이 서버 검사, 앱 검사, 화면 촬영을 돌립니다. 커밋 제목에 `[모션]` 을 넣으면 모션 녹화도 합니다.
앱 검사는 두 묶음으로 나눠 함께 돌립니다. 안드로이드는 에뮬레이터에서 화면을 찍습니다. 결과는 브랜치가 아닌 `refs/ci/server`, `refs/ci/screens-1`, `refs/ci/screens-2`, `refs/ci/motion`, `refs/ci/android-core`, `refs/ci/android-screens-1` 부터 `-3` 에 마지막 것만 남습니다.

```sh
git fetch origin refs/ci/screens-1
mkdir -p out && git archive FETCH_HEAD | tar -x -C out
```
