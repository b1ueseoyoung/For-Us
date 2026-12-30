<h1 align="center">💬 ForUS</h1>
<p align="center"><b>둘만의 메신저. 얘기만 하면 약속과 취향이 모입니다.</b><br><br>
  챗봇도, 캐릭터 스티커도, 광고도 없이<br>
  <b>둘이 나눈 말에서 기억할 것만 골라 두는</b> 커플 메신저입니다.</p>

<p align="center">
  <a href="#1-아이폰-앱-맥"><img alt="아이폰 앱 실행하기" src="https://img.shields.io/badge/iPhone-SwiftUI-FFB98D?style=for-the-badge&logo=apple&logoColor=white&labelColor=17181B"></a>
  <a href="#2-안드로이드-앱"><img alt="안드로이드 앱 실행하기" src="https://img.shields.io/badge/Android-Compose-CDB6FF?style=for-the-badge&logo=android&logoColor=white&labelColor=17181B"></a>
  <a href="#3-서버-내-컴퓨터에서"><img alt="서버 실행하기" src="https://img.shields.io/badge/Server-Supabase-F092B9?style=for-the-badge&logo=supabase&logoColor=white&labelColor=17181B"></a><br>
  <sub>iOS 17 이상 · Android 10 이상 · 개발 중이라 아직 스토어에는 없어요</sub>
</p>

<p align="center">
  <img src="docs/images/app-overview.webp" width="880" alt="ForUS 아이폰 화면 4장. 두 사람의 색으로 칠한 대화, 약속과 그날 사진이 담긴 달력, 상대가 좋아하는 것을 적은 메모장, 가을 리포트 표지"><br>
  <sub><b>채팅과 기억함, 탭은 두 개뿐</b> — 두 사람이 고른 색이 말풍선이 되고, 겹친 색이 우리 색이 됩니다. 화면 속 민호와 지우의 대화는 지어낸 예시예요.</sub>
</p>

## 무엇이 다른가

| ✦ 누른 말만 기억해요 | 🎨 두 사람의 색으로 칠해요 | 📮 서버는 배달만 해요 |
| :-- | :-- | :-- |
| "토요일 7시에 성수역에서 볼까?" 아래에 **약속으로 기억하기**가 뜨고, 누르면 두 사람 달력에 들어가요. 버튼을 띄우는 일은 휴대폰 안의 규칙이 하고, 누르지 않으면 아무 일도 없어요. | 각자 고른 색을 섞어 우리 색을 만들어요. 말풍선, 달력, 위젯, 계절 리포트까지 전부 두 사람의 색으로 그려져서 커플마다 다르게 생긴 앱이 돼요. | 대화와 사진은 두 사람의 휴대폰에 저장해요. 메시지는 상대가 받으면 서버에서 바로 지우고, 받지 못하면 7일 뒤에 지워요. 메모장은 서버로 보내지 않아요. |

## 핵심 기능

### 1. 대화에서 약속과 취향 기억하기

- **약속**은 두 사람이 함께 보는 달력으로, **좋아하는 거 · 못 먹는 거 · 가고 싶은 곳**은 나만 보는 메모장으로 가요.
- 버튼이 뜨지 않은 말도 길게 누르면 기억할 수 있어요. 달력에서 약속을 열면 그 말을 했던 자리로 돌아갈 수 있어요.
- 메모장은 진짜 메모장처럼 제목 아래 1, 2, 3으로 이어 적고, 대화에서 가져온 줄에는 ✦ 표시가 붙어요.

<p align="center">
  <img src="docs/images/app-remember.webp" width="880" alt="약속이 기억되는 순서. 말풍선 아래 약속으로 기억하기 버튼, 두 사람 달력에 넣었다는 알림, 약속 상세의 대화에서 보기와 고치기, 상대가 좋아하는 것과 못 먹는 것을 적은 메모장"><br>
  <sub>왼쪽부터 <b>버튼이 뜬 말</b> → <b>달력에 들어감</b> → <b>약속 상세</b> → <b>상대의 메모장</b></sub>
</p>

### 2. 계절이 바뀌면 오는 리포트

계절이 끝나면 기억함에 배너가 하나 떠요. X로 지울 수 있고, 지난 리포트는 내 프로필에 모여 있어요. 봄 · 여름 · 가을 · 겨울은 움직임도, 세는 것도 달라요.

| 계절 | 배경 | 이 계절에만 세는 것 |
| --- | --- | --- |
| 🌸 **봄** | 꽃잎 | 주마다 자라난 말, 누가 먼저 말을 걸었는지, 함께 걸은 길 |
| 🌊 **여름** | 물결과 불꽃 | 제일 뜨거웠던 날, 답장 빠르기, ㅋ의 개수, 자정을 넘긴 밤 |
| 🍂 **가을** | 낙엽 | 제일 많이 거둔 얘기, 누가 더 길게 썼는지, 제일 길게 쓴 말 |
| ❄️ **겨울** | 눈 | 추울 때 건넨 따뜻한 말, 마음을 제일 많이 받은 말, 잘 통하는 시간 |

<p align="center">
  <img src="docs/images/app-report.webp" width="880" alt="네 계절의 리포트. 위는 봄 우리, 여름 우리, 가을 우리, 겨울 우리 표지이고, 아래는 봄 내내 자라난 말 269개의 꽃밭, 자정을 넘긴 밤 46번의 불꽃놀이, 제일 많이 거둔 얘기의 열매, 눈처럼 쌓인 말 94개"><br>
  <sub>꽃 한 송이는 한 주, 눈송이 하나는 한마디. 두 사람의 대화를 휴대폰 안에서 세어 그려요.</sub>
</p>

- 마지막에는 그 계절의 두 사람을 한마디로 불러 줘요. **장바구니 공동체, 봄볕 산책단, 인간 핫팩 한 쌍**처럼 21가지 가운데 대화에 가장 두드러진 것이 나와요.
- 사진을 골라 **한 장 요약 · 티켓 · 폴라로이드**로 만들어 공유할 수 있어요. 남에게 보일 수 있는 그림이라 건강 얘기 같은 주제는 일부러 세지 않아요.

<p align="center">
  <img src="docs/images/app-share.webp" width="880" alt="가을 리포트의 뒷부분. 민호 846자와 지우 746자를 견주는 장면, 장바구니 공동체라고 부르는 마지막 장, 영화 티켓과 폴라로이드 모양으로 공유 그림을 꾸미는 화면"><br>
  <sub>맞혀 보는 장면 → 우리를 부르는 한마디 → <b>티켓</b>과 <b>폴라로이드</b>로 꾸미기</sub>
</p>

### 3. 사소한 고민 같이 정하기

| 방법 | 이럴 때 | 동작 |
| --- | --- | --- |
| **룰렛** | 오늘 뭐 먹지? | 메뉴를 넣고 돌리면 상대의 화면에도 같은 결과가 나와요 |
| **사다리타기** | 설거지 누가 하지? | "누가 할래?" 같은 말에는 사다리 버튼이 바로 떠요 |
| **데이트 코스** | 어디부터 가지? | 갈 곳을 적으면 순서와 시간을 짜고, 그대로 두 사람 달력에 넣어요 |

<p align="center">
  <img src="docs/images/app-decide.webp" width="880" alt="대화 속 룰렛에서 피자가 나온 화면, 빨래와 설거지를 나눈 사다리타기, 서울숲에서 우동집을 거쳐 성수 카페로 가는 데이트 코스, 그 코스가 들어간 달력"><br>
  <sub>모두 대화 안에서 열리고, 결과도 대화에 남아요.</sub>
</p>

### 4. 색, 프로필, 위젯

- 살구 · 라일락 · 하늘 · 연두 · 민트 · 레몬 · 딥 블루 · 차콜 가운데 고른 색이 앱 전체의 색이 돼요.
- 며칠째인지, 다음 기념일이 언제인지, 상대가 남긴 한마디가 프로필에 모여요.
- 대화 글자 크기, 어두운 화면, 화면 잠금, 알림에 내용 숨기기도 있어요.

<p align="center">
  <img src="docs/images/app-color.webp" width="880" alt="내 색을 고르는 프로필, 285일째와 다가오는 기념일을 보여 주는 우리 화면, 라일락색으로 채운 상대의 프로필, 어두운 화면의 대화"><br><br>
  <img src="docs/images/app-widget.webp" width="700" alt="홈 화면 위젯. 두 사람의 색이 겹친 동그라미와 285일째, 상대의 마지막 말, 다음 약속을 밝은 화면과 어두운 화면에서 보여 주는 모습"><br>
  <sub><b>홈 화면 위젯</b> — 며칠째인지, 마지막으로 받은 말, 다음 약속을 보여 줘요. 아이폰은 잠금 화면에도 놓을 수 있어요.</sub>
</p>

### 5. 아이폰과 안드로이드에서 똑같이

두 앱은 각각 SwiftUI와 Compose로 따로 만들었지만 날짜를 읽는 법, 메모를 정리하는 법, 색을 섞는 법은 같은 규칙을 써요. 한 사람은 아이폰, 한 사람은 안드로이드여도 같은 대화와 같은 달력을 보도록 만들었어요.

<p align="center">
  <img src="docs/images/app-android.webp" width="880" alt="안드로이드 앱 화면 4장. 대화, 달력, 룰렛, 가을 리포트가 아이폰과 같은 모습으로 보인다"><br>
  <sub>안드로이드 에뮬레이터에서 찍은 화면이에요.</sub>
</p>

### 6. 설치하지 않고 웹으로

아이폰 사파리에서 열어 홈 화면에 추가하면 앱처럼 열려요. 서버와 규칙이 앱과 같아서, 한 사람은 앱을 쓰고 한 사람은 웹을 써도 대화가 이어져요.

| 되는 것 | 아직 없는 것 |
| --- | --- |
| 글 주고받기, 반응, 기억하기, 달력, 메모장, 계절 리포트, 인터넷이 끊겨도 열기 | 사진 주고받기, 알림, 룰렛과 사다리타기, 데이트 코스, 위젯 |

## AI와 개인정보

기본은 **AI 없이 휴대폰 안의 규칙**이에요. `AI로 정리하기`를 켠 사람이 버튼을 눌렀을 때만, 고른 말 하나가 개인정보를 가린 뒤에 나가요.

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/flow-dark.png">
    <img src="docs/images/flow-light.png" width="100%" alt="기억하기가 지나는 길. 말풍선을 휴대폰 규칙이 읽어 약속으로 기억하기 버튼을 붙이고, 누르면 두 사람 달력이나 나만 보는 메모장에 들어간다. AI를 켠 사람만 동의와 나이와 남은 횟수를 확인한 뒤 개인정보를 가리고 remember 함수를 거쳐 Gemini Flash-Lite에 물어 결과를 돌려받는다">
  </picture>
</p>

| 무엇 | 어떻게 |
| --- | --- |
| **보내는 것** | 기억하기를 누른 말 하나, 또는 데이트 코스에 적은 장소와 이동 시간. 나머지 대화는 보내지 않아요 |
| **가리는 것** | 전화번호 · 이메일 · 비밀번호 · 계좌번호 · 카드번호 · 주민등록번호 · 상세 주소를 휴대폰에서 먼저 지워요 |
| **쓸 수 있는 사람** | 동의한 만 18세 이상. 나이는 휴대폰 안에서만 셈하고 생일은 보내지 않아요 |
| **횟수** | 한 사람이 한 달에 30번. AI가 답하지 못하면 쓴 횟수를 돌려주고 휴대폰 규칙으로 정리해요 |
| **남는 것** | ForUS 서버는 보낸 글도 답도 저장하지 않아요 |

받은 말이 불편하면 꾹 눌러 신고하고 바로 연결을 끊을 수 있어요. 신고할 때는 고른 이유와 그 말 하나만 보내요.

자세한 내용은 [개인정보 처리방침 초안](legal/privacy.md)과 [이용약관 초안](legal/terms.md)에 있어요.

## 구조

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/arch-dark.png">
    <img src="docs/images/arch-light.png" width="100%" alt="ForUS 전체 구조. 아이폰 앱과 안드로이드 앱이 같은 규칙을 한 벌씩 갖고, 서울의 Supabase가 로그인과 우편함과 함수 7개를 맡는다. 함수는 APNs와 FCM으로 알림을 보내고 Google Gemini에 정리를 부탁하고 RevenueCat의 구독 소식을 받는다. 사진은 함수가 내준 주소로 휴대폰과 Cloudflare R2 사이를 곧장 오간다">
  </picture>
</p>

## 기술 스택

![SwiftUI](https://img.shields.io/badge/SwiftUI-iOS_17+-0D96F6?logo=swift&logoColor=white) ![Kotlin](https://img.shields.io/badge/Kotlin-2.5-7F52FF?logo=kotlin&logoColor=white) ![Jetpack Compose](https://img.shields.io/badge/Jetpack_Compose-2026.12-4285F4?logo=jetpackcompose&logoColor=white) ![Supabase](https://img.shields.io/badge/Supabase-Seoul-3FCF8E?logo=supabase&logoColor=white) ![PostgreSQL](https://img.shields.io/badge/PostgreSQL-17-4169E1?logo=postgresql&logoColor=white) ![Deno](https://img.shields.io/badge/Edge_Functions-Deno-000000?logo=deno&logoColor=white) ![Gemini](https://img.shields.io/badge/Gemini-Flash--Lite-8E75B2?logo=googlegemini&logoColor=white) ![GitHub Actions](https://img.shields.io/badge/GitHub_Actions-CI-2088FF?logo=githubactions&logoColor=white)

- **아이폰 (`ios/`)**: SwiftUI, SwiftData, WidgetKit, MapKit, 알림 확장. 화면과 상관없는 규칙은 Swift 패키지 `ForUSCore`로 나눴어요.
- **안드로이드 (`android/`)**: Kotlin, Jetpack Compose, OkHttp. 규칙은 순수 Kotlin 모듈 `core`에 있어요.
- **웹 (`web/`)**: 순수 JavaScript, IndexedDB, 서비스 워커. 프레임워크도 빌드 도구도 쓰지 않았어요.
- **서버 (`server/`)**: Supabase(Postgres · Auth · Realtime), Deno로 쓴 Edge Functions 7개. 남의 우편함은 데이터베이스 권한에서 막아요.
- **글꼴**: [SUITE](https://github.com/sun-typeface/SUITE) (OFL), 웹의 메모장과 리포트 손글씨는 온글잎 박다현체

## 검사 결과

> [!IMPORTANT]
> 아래는 GitHub Actions의 시뮬레이터, 에뮬레이터, 내 컴퓨터용 Supabase에서 돌린 결과예요(2026-12-30). 실제 휴대폰 두 대로 주고받는 것은 아직 확인하지 못했어요.

| 대상 | 무엇을 보나 | 결과 |
| --- | --- | :---: |
| 아이폰 앱 | 저장, 리포트 집계, 화면을 하나씩 눌러 보기 | 73 / 73 |
| 아이폰 규칙 (`ForUSCore`) | 날짜 읽기, 개인정보 가리기, 서버 통신 | 42 / 44 (2건은 리눅스에서 돌지 않아 건너뜀) |
| 안드로이드 규칙 (`core`) | 아이폰과 같은 답이 나오는지, 서버 통신 | 45 / 45 |
| 안드로이드 앱 | 저장, 끊겼다 이어지기, 화면을 하나씩 눌러 보기 | 69 / 69 |
| 데이터베이스 | 남의 방과 우편함을 볼 수 없는지, 초대 코드와 횟수 | 46 / 46 |
| 서버 함수 | 함수 하나씩, 그리고 켜 둔 서버에서 이어서 | 15 / 15 |
| 웹 버전 | 브라우저 둘을 두 사람처럼 움직여 가입부터 연결 끊기까지. 하나는 진짜 Supabase를 켜고 | 21 / 21 |

### 얼마나 맞히나

두 앱의 규칙에 같은 시험 문장 571개를 풀게 했어요. 문장은 모두 지어낸 것이고, 절반 가까이는 줄임말과 오타, 붙여 쓴 말이 섞인 채팅 말투예요.

| 무엇을 | 따로 떼어 둔 문장 | 처음 보는 채팅 말투 |
| --- | :---: | :---: |
| `기억하기`를 권한 말 가운데 맞게 권한 비율 | 87.9% (51/58) | 82.8% (24/29) |
| 권해야 할 말 가운데 찾아낸 비율 | 81.0% (51/63) | 80.0% (24/30) |
| 날짜, 시각, 장소, 제목까지 모두 맞은 비율 | 84.1% (53/63) | 83.3% (25/30) |
| 가려야 할 개인정보를 가린 비율 | 95.8% (23/24) | 92.0% (23/25) |
| 가릴 것이 없는 말을 그대로 둔 비율 | 100% (78/78) | 100% (15/15) |

- **따로 떼어 둔 문장**은 규칙을 고칠 때 보지 않은 3분의 1이에요. 마지막 줄만 전체 문장의 점수예요.
- **처음 보는 채팅 말투**는 규칙을 고친 뒤에 100문장을 새로 써서 딱 한 번 푼 점수예요. 실제 대화에 가장 가까운 숫자라고 보고 있어요. 그때 틀린 것도 고쳐서 지금은 시험 문장에 들어 있어요.
- 개인정보를 전부 가리지는 못해요. 그래서 AI에 보내는 말은 사용자가 고른 한마디뿐이고, 보내기 전에 동의를 받아요.
- Gemini가 정리한 답의 정확도는 아직 재지 못했어요.

문장과 채점 기준은 [`eval/`](eval)에 있어요.

### 대화가 쌓이면

대화 30,000건과 사진 500장을 넣고 쟀어요. 아이폰은 시뮬레이터의 검사용 빌드, 안드로이드는 에뮬레이터라 실제 휴대폰과는 달라요. 아이폰은 같은 앱을 두 번 돌렸는데 다섯 배쯤 차이가 나서 두 번 잰 값을 모두 적었어요. 웹은 컴퓨터의 Edge에서 글만 30,000건 넣고 쟀어요.

| 하는 일 | 아이폰 | 안드로이드 | 웹 |
| --- | :---: | :---: | :---: |
| 켜고 최근 대화 읽기 | 21~38ms | 5ms | - |
| 글 보내기 | 32~71ms | 5ms | 51ms |
| 2년 전 첫 말까지 거슬러 가기 | 1.0~5.6초 | 0.3초 | - |
| 대화 11,000건인 계절의 리포트 만들기 | 2.3~12초 | 2초 | - |

### 얼마나 버티나

코어 4개짜리 GitHub 컴퓨터 한 대에 서버를 켜고, 지어낸 사람 20,000명(10,000쌍)으로 쟀어요. 부르는 쪽도 같은 컴퓨터라 인터넷을 오가는 시간은 빠져 있어요.

| 상황 | 결과 |
| --- | --- |
| 한 사람이 보내고 받기 | 가운뎃값 2ms, 100번 가운데 95번은 3ms 안 |
| 배달하지 못한 말이 500,000개 쌓였을 때 | 가운뎃값 2ms 그대로 |
| 400쌍이 쉬지 않고 주고받을 때 | 1초에 234개 배달, 가운뎃값 292ms, 실패 0 |
| 같은 말을 50번 동시에 보내기 | 1개만 남음 |
| AI를 60번 동시에 부르기 | 한 달 몫인 30번만 쓰임 |

지금 쓰는 Supabase 무료 요금제는 앱을 켜 둔 사람을 [동시에 200명까지](https://supabase.com/docs/guides/realtime/limits) 실시간으로 이어 줘요.

실시간 연결이 끊기면 앱이 서버에 직접 물어봐요. 처음 30초는 2초마다 묻고, 새것이 없으면 4초, 8초, 16초로 늘려요. 조용한 한 시간에 1,800번 묻던 것이 240번쯤으로 줄었어요.

네 번에 한 번꼴로 통신이 실패하게 해 두고 두 휴대폰이 글과 사진 60개를 주고받는 검사도 해요. 빠지거나 겹치는 것 없이, 두 휴대폰에 같은 순서로 남아야 통과예요.

**지금까지 된 것과 남은 것**

- [x] 아이폰 앱과 안드로이드 앱, 서울 서버
- [x] Google 로그인 (컴퓨터 브라우저로 서버까지 확인, 앱 안에서는 아직)
- [x] AI로 정리하기 (지어낸 문장으로만 시험)
- [ ] 실제 휴대폰에서 써 보기, TestFlight
- [ ] 사진 보관소와 푸시 알림 연결
- [ ] Apple · 카카오 로그인, 구독 결제
- [ ] App Store와 Google Play에 내놓기

## 실행하기

개발 빌드에는 가짜 상대가 들어 있어서 서버나 계정 없이 둘러볼 수 있어요. 아래처럼 `demo` 값을 붙이면 예시 대화로 열리고, 떼면 진짜 서버에 붙어요.

### 1. 아이폰 앱 (맥)

```bash
brew install xcodegen
sh ios/setup.sh        # 글꼴을 받고 ForUS.xcodeproj 를 만들어요
open ios/ForUS.xcodeproj
```

Xcode의 `Edit Scheme → Run → Arguments`에 `-demo chat`과 `-past 1`을 넣고 실행하면 지난 한 해의 예시 대화가 있는 화면이 열려요.

### 2. 안드로이드 앱

```bash
sh android/setup.sh    # 글꼴을 받아요
```

Android Studio로 `android/`를 열어 설치한 뒤 같은 이름의 값을 붙여 켜요.

```bash
adb shell am start -n com.b1ueseoyoung.forus/.MainActivity --es demo chat --es past 1
```

### 3. 웹 버전

```sh
node web/build.mjs site/app              # 게시할 파일 모으기
node --test "web/test/*.test.mjs"        # 가짜 서버와 브라우저 둘로 검사하기 (Chrome 이나 Edge 필요)
node web/test/server.mjs site/app 8140   # 가짜 서버로 켜 보기 (build.mjs 에 http://127.0.0.1:8140 key 를 함께 준 뒤)
```

### 4. 서버 (내 컴퓨터에서)

```bash
cd server
supabase start         # Docker 가 필요해요
supabase test db
```

내 서버에 앱을 붙이는 법, 로그인과 사진과 알림에 필요한 계정은 [`SETUP.md`](SETUP.md)에 순서대로 적어 두었어요.

<details>
<summary><b>처음 화면을 고르는 값</b></summary>

아이폰은 `-demo chat`, 안드로이드는 `--es demo chat`처럼 붙여요.

| 값 | 화면 |
| --- | --- |
| `demo hello` | 가입 |
| `demo name` / `demo code` | 이름과 색 / 초대 코드 |
| `demo chat` | 예시 대화가 있는 채팅 |
| `past 1` | 지난 한 해의 예시 대화까지 넣기 (계절 리포트가 생겨요) |
| `season autumn` | 그 계절의 리포트 배너 띄우기 |
| `ai` | AI로 정리하기를 흉내 내기 (동의 화면부터) |
| `ended` | 상대가 연결을 끊은 뒤 |
| `glance` | 위젯과 알림까지 켜기 (아이폰만) |
| `locked` | 화면 잠금을 켠 채로 시작하기 |
| `tints navy,charcoal` | 나와 상대의 색을 골라 시작하기 |
| `dark` | 어두운 화면 |
| `speed 0.2` | 움직임을 다섯 배 느리게 (아이폰만) |

</details>

<details>
<summary><b>폴더 구조</b></summary>

```text
For-Us/
├─ ios/                 SwiftUI 앱
│  ├─ App/              화면
│  ├─ Core/             화면과 상관없는 규칙 (ForUSCore)
│  ├─ Widget/           홈 화면과 잠금 화면 위젯
│  └─ Push/             알림에 상대의 이름을 적는 확장
├─ android/
│  ├─ app/              Compose 화면, 위젯, 알림
│  └─ core/             아이폰의 Core 와 같은 규칙
├─ server/supabase/
│  ├─ migrations/       두 사람을 잇고, 봉투를 배달하고, 지우는 데이터베이스
│  └─ functions/        사진 주소 · 기억하기 · 데이트 코스 · 알림 · 구독 · 초대 링크 · 계정 지우기
├─ prototype/           디자인과 움직임을 정한 웹 시제품
├─ eval/                기억하기와 개인정보 가리기를 채점하는 시험 문장
├─ legal/               개인정보 처리방침과 이용약관 초안 (앱에서도 이 파일을 보여 줘요)
└─ docs/images/         이 문서의 그림
```

</details>

<details>
<summary><b>빌드와 검사가 도는 방법</b></summary>

`app` 브랜치에 올리면 GitHub Actions가 서버 검사, 앱 검사, 화면 촬영을 돌려요. 아이폰 검사는 두 묶음, 안드로이드 화면은 세 묶음으로 나눠 함께 돌아요. 커밋 제목에 `[모션]`을 넣으면 움직임 녹화까지, `[서버]`를 넣으면 아이폰 검사를 빼고 돌아요.

결과는 브랜치가 아닌 `refs/ci/…`에 마지막 것만 남아요: `server`, `screens-1`, `screens-2`, `motion`, `android-core`, `android-screens-1`부터 `-3`.

```bash
git fetch origin refs/ci/screens-1
mkdir -p out && git archive FETCH_HEAD | tar -x -C out
```

</details>
