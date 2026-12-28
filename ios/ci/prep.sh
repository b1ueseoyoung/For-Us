#!/bin/sh
# GitHub 의 맥에서 시뮬레이터를 켜고 Xcode 프로젝트를 만든다
set -eu
# 막 켜진 맥에서는 시뮬레이터 목록이 비어 있을 때가 있어서 나올 때까지 묻는다
UDID=
for i in $(seq 1 12); do
  UDID=$(xcrun simctl list devices available -j | python3 -c "import json,sys;d=json.load(sys.stdin)['devices'];r=sorted((k for k in d if 'iOS-26' in k),key=lambda k:[int(n) for n in k.split('iOS-')[1].split('-')]);print(next((v['udid'] for k in reversed(r) for v in d[k] if v['name']=='iPhone 17'),''))") || UDID=
  [ -n "$UDID" ] && break
  echo "시뮬레이터를 기다리는 중 $i"; sleep 5
done
[ -n "$UDID" ] || { echo "error: iPhone 17 시뮬레이터가 없다"; xcrun simctl list runtimes; exit 1; }
echo "UDID=$UDID" >> "$GITHUB_ENV"
xcrun simctl boot "$UDID"
# Intel 맥에서 brew 로 깔면 30분이 걸려서 만들어 둔 것을 받는다
cd "$RUNNER_TEMP"
curl -fsSL --retry 5 --retry-all-errors https://github.com/yonaskolb/XcodeGen/releases/download/2.49.1/xcodegen.zip -o xcodegen.zip
echo "85a9fc411a8d0c1679093b9cd56f6cc4d6b360758eb8a0819cc730e10730f63b  xcodegen.zip" | shasum -a 256 -c -
unzip -q xcodegen.zip
PATH="$RUNNER_TEMP/xcodegen/bin:$PATH" sh "$GITHUB_WORKSPACE/ios/setup.sh"
