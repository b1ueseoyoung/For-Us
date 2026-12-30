#!/bin/sh
# 검사용 서버를 켠다. 켜질 때 나오는 열쇠는 기록에 남기지 않는다: sh server/test/up.sh
# 사진 통의 열쇠는 supabase 가 개발용으로 늘 똑같이 내주는 것이다. Apple 과 Google 자리에는 흉내 서버를 둔다
set -eu
cd "$(dirname "$0")/.."
nohup node test/fake.mjs > /dev/null 2>&1 &
{ printf '%s\n' S3_ENDPOINT=http://127.0.0.1:54321/storage/v1/s3 S3_REGION=local S3_BUCKET=photos S3_KEY=625729a08b95bf1b7ff351a663f3a23c S3_SECRET=850181e4652dd023b7a98c58ae0d2d34bd487ee0cc3254aed6eda37307425907
  printf '%s\n' APNS_URL=http://host.docker.internal:9999 GEMINI_URL=http://host.docker.internal:9999 GEMINI_KEY=local PUSH_SECRET=local-push PRO_SECRET="Bearer local-pro" APPLE_TEAM=T APPLE_KEY_ID=K APPLE_BUNDLE=com.b1ueseoyoung.forus
  echo "APPLE_KEY=$(openssl genpkey -algorithm EC -pkeyopt ec_paramgen_curve:P-256 2>/dev/null | grep -v -- ----- | tr -d '\n')"
  echo "FCM_URL=http://host.docker.internal:9999"
  echo "FIREBASE='{\"project_id\":\"forus\",\"client_email\":\"bell@forus\",\"token_uri\":\"http://host.docker.internal:9999/token\",\"private_key\":\"$(openssl genpkey -algorithm RSA -pkeyopt rsa_keygen_bits:2048 2>/dev/null | grep -v -- ----- | tr -d '\n')\"}'"; } > supabase/functions/.env
supabase start -x studio,imgproxy,logflare,vector,mailpit,postgres-meta,supavisor > /tmp/up.log 2>&1 && ok=0 || ok=$?
grep -viE "secret|key|token|eyJ" /tmp/up.log | tail -30
exit $ok
