#!/bin/sh
# 맥에서 한 번 실행하면 글꼴을 받고 ForUS.xcodeproj 를 만든다. (필요한 것: Xcode, brew install xcodegen)
set -eu
cd "$(dirname "$0")"
mkdir -p App/Fonts
for w in Medium SemiBold Bold ExtraBold Heavy; do
  f="App/Fonts/SUITE-$w.otf"
  [ -s "$f" ] || curl -fsSL --retry 5 --retry-all-errors "https://cdn.jsdelivr.net/gh/sun-typeface/SUITE@2/fonts/static/otf/SUITE-$w.otf" -o "$f"
done
[ -s App/Fonts/OFL.txt ] || curl -fsSL --retry 5 --retry-all-errors "https://raw.githubusercontent.com/sun-typeface/SUITE/main/LICENSE" -o App/Fonts/OFL.txt
xcodegen generate
