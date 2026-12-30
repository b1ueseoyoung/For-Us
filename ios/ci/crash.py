# 앱이 꺼진 기록에서 이유와 멈춘 자리만 뽑는다: python3 crash.py < 기록.ips
import json, sys

_, body = sys.stdin.read().split("\n", 1)
d = json.loads(body)
print("==", d.get("procName"), d.get("exception", {}).get("type"), d.get("termination", {}).get("indicator"))
for lines in d.get("asi", {}).values(): print("  ", " ".join(lines)[:600])
images = d["usedImages"]
for f in d["threads"][d.get("faultingThread", 0)]["frames"][:25]:
    print("  ", images[f["imageIndex"]].get("name"), f.get("symbol", "?")[:160], f.get("sourceFile", ""), f.get("sourceLine", ""))
