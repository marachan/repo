"""AltStore の「ソース」JSON を作る。今回ビルドしなかったアプリは、前回の内容をそのまま載せる。
使い方: make-source.py <owner/repo> <バージョン> <ビルド番号> <IPA のフォルダ> <前回の apps.json、なければ空文字>"""
import datetime
import json
import os
import sys

repo, version, build, dist, previous = sys.argv[1:]
base = f"https://github.com/{repo}/releases/download/v{version}"
config = json.load(open(os.path.join(os.path.dirname(__file__), "apps.json")))
old = {a["bundleIdentifier"]: a for a in json.load(open(previous))["apps"]} if previous else {}

apps = []
for app in config:
    ipa = os.path.join(dist, app["scheme"] + ".ipa")
    if not os.path.exists(ipa):
        if app["bundleIdentifier"] in old:
            apps.append(old[app["bundleIdentifier"]])
        continue
    apps.append({
        "name": app["name"],
        "bundleIdentifier": app["bundleIdentifier"],
        "developerName": repo.split("/")[0],
        "localizedDescription": app["description"],
        "iconURL": f"{base}/{app['id']}.png",
        "versions": [{
            "version": version,
            "buildVersion": build,
            "date": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "downloadURL": f"{base}/{app['scheme']}.ipa",
            "size": os.path.getsize(ipa),
            "minOSVersion": app["minOS"],
        }],
        "appPermissions": {"entitlements": app["entitlements"], "privacy": app["privacy"]},
    })

json.dump({
    "name": "自作アプリ",
    "identifier": "com.copipekeyboard.source",
    "iconURL": apps[0]["iconURL"],
    "apps": apps,
    "news": [],
}, sys.stdout, ensure_ascii=False, indent=2)
