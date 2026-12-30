# 진짜로 쓰려면 준비할 것

코드는 다 있고, 아래 계정과 열쇠를 넣으면 진짜 서버에 붙습니다. 계정을 만들고 열쇠를 넣는 일은 직접 하셔야 합니다.
1~3까지만 해도 두 사람이 글을 주고받을 수 있고, 나머지는 하나씩 켜면 됩니다. 켜지 않은 기능은 그 기능만 동작하지 않습니다.

> **비밀 열쇠는 이 저장소에 올리지 마세요.** 앱에 넣는 것은 `ios/Config.xcconfig` 와 `android/gradle.properties` 의 공개용 값 세 개와 `google-services.json` 뿐이고, 나머지는 Supabase 의 Secrets 에만 넣습니다.

| 순서 | 만들 것 | 켜지는 기능 | 돈 |
|---|---|---|---|
| 1 | Supabase 프로젝트 | 대화 | 무료로 시작 |
| 2 | Apple Developer 가입 | 아이폰에 설치, Apple 로그인, 위젯, 알림 | 한 해 US$99 |
| 3 | 앱에 서버 주소 넣기 | 둘이 이어짐 | |
| 4 | Cloudflare R2 | 사진 | 무료로 시작 |
| 5 | Google AI(유료 등급) | AI로 정리하기 | 쓴 만큼 |
| 6 | 카카오, Google 로그인 | 다른 로그인 | 무료 |
| 7 | RevenueCat | 구독 | 무료로 시작 |
| 8 | TestFlight | 아이폰 앱을 나눠 써 보기 | 2번에 포함 |
| 9 | Firebase, Google Play | 안드로이드 알림, Play 스토어 | Firebase 는 무료, Play 는 등록비 |

아래에서 `<ref>` 는 Supabase 프로젝트 번호(주소의 `<ref>.supabase.co`)입니다.

## 1. Supabase

1. [supabase.com](https://supabase.com) 에서 프로젝트를 만듭니다. 지역은 서울(ap-northeast-2)을 고릅니다.
2. 데이터베이스와 함수를 올립니다. 맥이나 PC 에서 [Supabase CLI](https://supabase.com/docs/guides/cli) 로 합니다.

   ```sh
   cd server
   supabase login
   supabase link --project-ref <ref>
   supabase db push
   supabase functions deploy
   ```
3. Authentication 의 URL Configuration → **Redirect URLs** 에 `forus://auth` 와 웹 버전의 주소 `https://<GitHub 이름>.github.io/For-Us/app/` 를 넣습니다. 마지막 `/` 까지 같아야 로그인한 뒤에 돌아옵니다.
4. Authentication 의 Sign In / Providers 에서 **Email 을 끕니다.** 앱에는 이메일 가입이 없습니다.

## 2. Apple

1. [Apple Developer Program](https://developer.apple.com/programs/) 에 가입합니다.
2. Certificates, Identifiers & Profiles 에서 아래를 만듭니다.
   - App Group: `group.com.b1ueseoyoung.forus`
   - App ID 세 개: `com.b1ueseoyoung.forus`(Sign in with Apple, Push Notifications, App Groups 켜기), `com.b1ueseoyoung.forus.widget` 과 `com.b1ueseoyoung.forus.push`(App Groups 켜기). 셋 모두 위의 App Group 에 넣습니다.
   - Key 하나: **Apple Push Notifications service** 와 **Sign in with Apple** 을 함께 켭니다. `.p8` 파일은 한 번만 받을 수 있습니다.
3. Supabase 의 Authentication → Providers → Apple 을 켜고 **Client IDs** 에 `com.b1ueseoyoung.forus` 를 넣습니다. 비밀 열쇠 칸은 비워 둡니다.
4. Supabase 의 Edge Functions → **Secrets** 에 넣습니다.

   | 이름 | 값 |
   |---|---|
   | `APPLE_TEAM` | 팀 ID 10자리 |
   | `APPLE_KEY_ID` | 위에서 만든 Key 의 ID |
   | `APPLE_KEY` | `.p8` 파일의 내용에서 첫 줄과 끝 줄을 빼고 한 줄로 이은 것 |
   | `APPLE_BUNDLE` | `com.b1ueseoyoung.forus` |
   | `PUSH_SECRET` | 직접 지은 긴 무작위 글자 |
5. 새 메시지가 오면 알림 함수를 부르도록, Supabase 의 SQL Editor 에서 한 번 실행합니다.

   ```sql
   insert into public.hooks values ('push', 'https://<ref>.supabase.co/functions/v1/push', '위에서 지은 PUSH_SECRET');
   ```

## 3. 앱에 서버 주소 넣기

`ios/Config.xcconfig` 에 적고 `sh ios/setup.sh` 를 다시 실행합니다.

```
FORUS_HOST = <ref>.supabase.co
FORUS_KEY = Supabase 의 publishable key (sb_publishable_ 로 시작)
```

안드로이드는 `android/gradle.properties` 에 같은 값을 적습니다.

```
forus.host=<ref>.supabase.co
forus.key=Supabase 의 publishable key
```

값이 있으면 앱은 진짜 서버에 붙습니다. 개발 빌드에서 가짜 상대를 다시 보려면 실행 인자에 `-demo hello` 를 넣습니다.

## 4. 사진: Cloudflare R2

1. R2 에서 버킷 `forus-photos` 를 만듭니다. 공개(Public access)는 켜지 않습니다.
2. 버킷의 Settings → **Object Lifecycle Rules** → Add rule 에서 7일 뒤에 지우도록 합니다.
3. R2 의 Overview → API Tokens 의 **Manage** 에서 이 버킷에만 **Object Read & Write** 인 토큰을 만듭니다.
4. Supabase Secrets 에 넣습니다: `S3_ENDPOINT`(`https://<계정 ID>.r2.cloudflarestorage.com`), `S3_REGION`(`auto`), `S3_BUCKET`(`forus-photos`), `S3_KEY`(Access Key ID), `S3_SECRET`(Secret Access Key).

## 5. AI로 정리하기: Google AI

1. [AI Studio](https://aistudio.google.com) 에서 API 키를 만들고 **결제를 연결합니다.** 무료 등급은 보낸 글이 학습에 쓰일 수 있어서 약속한 내용과 어긋납니다.
2. 프로젝트의 **Logs(기록)** 를 끕니다. 2026년 10월 26일 뒤에 만든 프로젝트는 처음부터 켜져 있습니다. 앱도 요청마다 기록하지 말라고(`store: false`) 보냅니다.
3. Supabase Secrets 에 `GEMINI_KEY` 를 넣습니다.
4. AI 의 정확도를 재려면 같은 키를 GitHub 저장소의 Settings → Secrets and variables → Actions 에도 `GEMINI_KEY` 라는 Secret 으로 넣습니다. 제목에 `[정확도]` 가 들어간 커밋을 `app` 에 올리면 `eval/` 의 시험 문장으로 재서 결과를 남깁니다. 시험 문장은 모두 지어낸 것입니다.

**나이.** [Google 의 약관](https://ai.google.dev/gemini-api/terms)은 18세 미만이 쓸 만한 앱에 이 AI 를 쓰지 못하게 합니다. 그래서 AI 를 켤 때 생일을 묻고, 만 18세 이상이라고 확인한 계정의 부탁만 서버가 받습니다. 대화는 만 14세부터 쓸 수 있으므로, 이렇게 나누는 것으로 약관에 맞는지는 앱을 내놓기 전에 확인해 주세요. 가장 확실한 방법은 앱 전체를 만 18세 이상으로 두는 것입니다.

Google 은 유료 등급에서도 부정 사용을 막으려고 보낸 글을 최대 55일 보관합니다. 동의 화면과 처리방침에 그대로 적어 두었습니다.

## 6. 카카오, Google 로그인

두 곳 모두 돌아올 주소(Redirect URI)는 `https://<ref>.supabase.co/auth/v1/callback` 입니다.

- **카카오**: [Kakao Developers](https://developers.kakao.com) 에서 앱을 만들고 카카오 로그인을 켭니다. REST API 키와 Client Secret 을 Supabase 의 Kakao 칸에 넣습니다. 이메일 동의 항목은 비즈 앱이라야 쓸 수 있으므로, 쓰지 않는다면 Supabase 의 Kakao 설정에서 **Allow users without an email** 을 켭니다.
- **Google**
  1. [Google Auth Platform](https://console.cloud.google.com/auth/overview) 에서 앱 이름을 `ForUS`, 사용자 유형을 **External(외부)** 로 정합니다.
  2. [클라이언트 만들기](https://console.cloud.google.com/auth/clients/create)에서 **Web application(웹 애플리케이션)** 을 고르고, Authorized redirect URIs(승인된 리디렉션 URI)에 위의 주소를 넣습니다. 만든 직후에 나오는 Client Secret 은 [그때 한 번만 전부 보입니다](https://support.google.com/cloud/answer/15549257).
  3. Supabase 의 Google 칸에 Client ID 와 Client Secret 을 넣고 켭니다. 두 값은 저장소에 올리지 않습니다.
  4. 이름, 이메일, 프로필만 읽으므로 게시 상태가 Testing(테스트)이어도 [누구나 로그인할 수 있습니다](https://support.google.com/cloud/answer/15549945).
- 심사 전에 로그인 단추에 카카오와 Google 의 공식 로고를 넣어야 합니다. 두 회사의 디자인 규정이 정한 그림을 써야 해서 아직 비워 두었습니다.

## 7. 구독: RevenueCat

1. App Store Connect 에 앱을 만들고 자동 갱신 구독 두 개를 만듭니다: 한 달 3,900원, 1년 29,000원.
2. App Store Connect 의 Users and Access → Integrations → In-App Purchase 에서 키(`.p8`)를 받아 RevenueCat 의 App Store 앱 설정에 올리고 Issuer ID 를 넣습니다.
3. RevenueCat 에서 Entitlement `pro` 를 만들어 두 상품을 붙이고, Offering 하나에 한 달과 1년 Package 를 넣습니다.
4. Integrations → Webhooks 에서 주소 `https://<ref>.supabase.co/functions/v1/pro` 와 Authorization header 값을 넣고, 그 값을 그대로 Supabase Secrets 의 `PRO_SECRET` 에도 넣습니다.
5. RevenueCat 의 Apple 용 공개 키(`appl_` 로 시작)를 `ios/Config.xcconfig` 의 `FORUS_SHOP` 에 적습니다.

## 8. TestFlight 로 올리기

처음 두 사람 아이폰에 깔 때는 2번의 1과 2(App Group, App ID 세 개), 그리고 여기까지만 하면 됩니다. Key 와 알림은 나중에 해도 됩니다.

1. [App Store Connect](https://appstoreconnect.apple.com/apps) 에서 앱을 새로 만듭니다. 번들 ID 는 `com.b1ueseoyoung.forus` 입니다. 앱이 [먼저 있어야](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-a-new-app) 빌드를 올릴 수 있습니다.
2. Users and Access → Integrations 에서 [API 사용을 신청하고](https://developer.apple.com/help/app-store-connect/get-started/app-store-connect-api) Team Key 를 Admin 역할로 만듭니다.
3. GitHub 저장소의 Settings → Secrets and variables → Actions 에 아래 네 개를 넣습니다. 서버 주소는 `ios/Config.xcconfig` 에 적힌 것을 씁니다.
4. `app-0.1.0` 처럼 `app-` 로 시작하는 태그를 올리면 GitHub 의 맥이 빌드해서 TestFlight 로 보냅니다. **열쇠가 없어서 아직 한 번도 돌려 보지 못했습니다.**
5. 상대방을 Users and Access 에 초대하고 TestFlight 의 [내부 테스터](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers)로 넣습니다. 두 사람 모두 아이폰에 TestFlight 앱을 깔면 ForUS 를 받을 수 있습니다. 올린 빌드는 90일 동안 쓸 수 있습니다.

| 종류 | 이름 | 값 |
|---|---|---|
| Secret | `ASC_KEY` | App Store Connect API 키(`.p8`)의 내용. 역할은 Admin |
| Variable | `ASC_KEY_ID`, `ASC_ISSUER` | 그 키의 ID 와 Issuer ID |
| Variable | `APPLE_TEAM` | 팀 ID |

## 9. 안드로이드: Firebase 와 Google Play

앱 파일(APK)을 안드로이드 휴대폰에 직접 깔아 쓰는 데는 아무 계정도 필요 없습니다. 로그인은 카카오와 Google 만 있고, Apple 로그인은 아직 넣지 않았습니다.

**알림**

1. [Firebase](https://console.firebase.google.com) 에서 프로젝트를 만들고 Android 앱을 `com.b1ueseoyoung.forus` 로 추가합니다. Google Analytics 는 켜지 않습니다.
2. 받은 `google-services.json` 을 `android/app/` 에 넣습니다. 앱에 담겨 나가는 공개용 값입니다.
3. 프로젝트 설정 → 서비스 계정에서 새 비공개 키(JSON)를 만들고, 파일의 내용 전체를 Supabase Secrets 의 `FIREBASE` 에 넣습니다. **이 파일은 저장소에 올리지 않습니다.**
4. 2번의 `PUSH_SECRET` 과 `public.hooks` 도 필요합니다. 아이폰 알림을 먼저 켰다면 이미 되어 있습니다.

**Google Play**

1. [Play Console](https://play.google.com/console) 에 개발자로 등록합니다. 개인 계정은 테스터 12명이 14일 동안 이어서 써 본 뒤에야 정식으로 내놓을 수 있습니다([Google 의 안내](https://support.google.com/googleplay/android-developer/answer/14151465)).
2. 올릴 파일을 서명할 열쇠를 이 PC 에서 만듭니다. 비밀번호를 물으면 직접 지어서 적고, 만든 `upload.p12` 와 비밀번호는 안전한 곳에 따로 보관합니다. JDK 가 있어야 합니다.

   ```sh
   keytool -genkeypair -keystore upload.p12 -storetype PKCS12 -alias upload -keyalg RSA -keysize 2048 -validity 10000 -dname "CN=ForUS"
   ```
3. GitHub 저장소의 Settings → Secrets and variables → Actions 에 Secret 두 개를 넣습니다. `ANDROID_KEY_PASSWORD` 는 위에서 지은 비밀번호이고, `ANDROID_KEY` 는 파일을 글자로 바꾼 것입니다. PowerShell 에서 아래를 실행하면 복사됩니다.

   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("$PWD\upload.p12")) | Set-Clipboard
   ```
4. `play-0.1.0` 처럼 `play-` 로 시작하는 태그를 올리면 Actions 의 play 에 `ForUS-play` 파일이 생깁니다. 안에 든 `app-release.aab` 를 Play Console 의 **내부 테스트**에 올립니다. 내부 테스트는 [100명까지, 12명을 채우지 않고도](https://support.google.com/googleplay/android-developer/answer/9845334) 할 수 있습니다.
5. Play Console 의 앱 콘텐츠에 적을 것입니다.

   | 항목 | 적을 것 |
   |---|---|
   | 카테고리 | 커뮤니케이션 |
   | 개인정보처리방침 | `https://<GitHub 이름>.github.io/For-Us/privacy.html` |
   | 계정 삭제 주소 | `https://<GitHub 이름>.github.io/For-Us/delete.html` |
   | 데이터 보안: 모으는 것 | 이메일, 사용자 ID, 이름, 메시지, 사진, 구매 내역, 기기 번호. 전송할 때 암호화하고, 지워 달라고 할 수 있음 |
   | 사용자 제작 콘텐츠 | 있음. 앱 안에서 신고와 차단(연결 끊기)을 할 수 있음 |
   | 앱 액세스 | 두 사람이 연결해야 쓸 수 있으므로 심사용 계정 두 개와 연결하는 방법을 적음 |
6. 구독은 Play Console 에 한 달 3,900원, 1년 29,000원 상품을 만들고, RevenueCat 에 Play Store 앱을 추가해 같은 `pro` 에 붙입니다. 공개 키(`goog_` 로 시작)를 `android/gradle.properties` 의 `forus.shop` 에 적습니다.

## 내놓기 전에

- `legal/` 의 개인정보 처리방침, 이용약관, 계정 지우기에 운영자 이름, 연락처, 시행일을 적습니다. 초안이므로 법률 검토를 받으세요.
- 저장소의 Settings → Pages 에서 **Source 를 GitHub Actions** 로 고릅니다. 그 뒤로는 `main` 의 `legal/` 이나 `web/` 이 바뀔 때마다 `https://<GitHub 이름>.github.io/For-Us/` 에 올라갑니다. 웹 버전은 그 아래 `app/` 입니다.
- 구독을 켜려면 App Store Connect 의 사용권 계약(EULA)에 `legal/terms.md` 를 넣습니다.
- 신고는 Supabase 의 SQL Editor 에서 봅니다. 확인한 뒤 그 계정을 막으려면 Authentication → Users 에서 `about` 의 번호를 찾아 Ban 하거나 지웁니다.

  ```sql
  select at, why, kind, said, said_at, from_user, about from public.flags order by at desc;
  ```
- 앱을 내놓은 뒤 App Store 주소를 Supabase Secrets 의 `STORE_URL` 에 넣으면, 앱이 없는 사람이 초대 링크를 눌렀을 때 그리로 갑니다. Play 스토어 주소는 `PLAY_URL` 에 넣습니다.
