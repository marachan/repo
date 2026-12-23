"""AltStore の「ソース」JSON を作る。使い方: make-source.py <owner/repo> <タグ> <バージョン> <ビルド番号> <ipa>"""
import datetime
import json
import os
import sys

repo, tag, version, build, ipa = sys.argv[1:]
base = f"https://github.com/{repo}/releases/download/{tag}"
icon = f"{base}/icon.png"
json.dump({
    "name": "コピペキーボード",
    "identifier": "com.copipekeyboard.source",
    "iconURL": icon,
    "apps": [{
        "name": "コピペキーボード",
        "bundleIdentifier": "com.copipekeyboard.app",
        "developerName": repo.split("/")[0],
        "localizedDescription": "コピー履歴と定型文をタップで貼り付けるキーボード",
        "iconURL": icon,
        "versions": [{
            "version": version,
            "buildVersion": build,
            "date": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "downloadURL": f"{base}/{os.path.basename(ipa)}",
            "size": os.path.getsize(ipa),
            "minOSVersion": "16.0",
        }],
        "appPermissions": {
            "entitlements": ["com.apple.security.application-groups"],
            "privacy": {},
        },
    }],
    "news": [],
}, sys.stdout, ensure_ascii=False, indent=2)
