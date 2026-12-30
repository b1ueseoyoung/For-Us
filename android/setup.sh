#!/bin/sh
# 한 번 실행하면 아이폰 앱과 같은 글꼴을 받는다. 빌드하기 전에 필요하다
set -eu
cd "$(dirname "$0")"
mkdir -p app/src/main/res/font app/src/main/assets
for w in Medium SemiBold Bold ExtraBold Heavy; do
  f="app/src/main/res/font/suite_$(printf %s "$w" | tr 'A-Z' 'a-z').otf"
  [ -s "$f" ] || curl -fsSL --retry 5 --retry-all-errors "https://cdn.jsdelivr.net/gh/sun-typeface/SUITE@2/fonts/static/otf/SUITE-$w.otf" -o "$f"
done
f=app/src/main/assets/OFL.txt
[ -s "$f" ] || curl -fsSL --retry 5 --retry-all-errors "https://raw.githubusercontent.com/sun-typeface/SUITE/main/LICENSE" -o "$f"
