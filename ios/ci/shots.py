# 테스트가 찍은 화면을 이름대로 꺼내고 작게 줄인다: python3 shots.py 원본폴더 결과폴더
import json, os, re, subprocess, sys

raw, out = sys.argv[1:]
for test in json.load(open(f"{raw}/manifest.json")):
    for a in test["attachments"]:
        name = re.sub(r"_\d+_[0-9A-F-]{36}\.\w+$", "", a["suggestedHumanReadableName"])
        if not a["exportedFileName"].endswith((".png", ".jpg", ".jpeg", ".heic")): continue
        fail = "FAIL-" if a.get("isAssociatedWithFailure") else ""
        side = "3000" if re.match(r"5[015]-", name) else "1300"  # 장면을 모아 둔 그림은 크게 남긴다
        subprocess.run(["sips", "-s", "format", "jpeg", "-s", "formatOptions", "80", "-Z", side, f"{raw}/{a['exportedFileName']}", "--out", f"{out}/{fail}{re.sub(r'[^0-9A-Za-z가-힣-]+', '_', name)}.jpg"], stdout=subprocess.DEVNULL)
