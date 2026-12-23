"""前回のリリースから変わったアプリだけを選び、GitHub Actions の matrix 用 JSON を出す。
使い方: plan.py <前回のタグ、なければ空文字>"""
import json
import os
import subprocess
import sys

tag = sys.argv[1]
apps = json.load(open(os.path.join(os.path.dirname(__file__), "apps.json")))


def changed(app):
    if not tag:
        return True
    result = subprocess.run(["git", "diff", "--quiet", tag, "HEAD", "--", *app["paths"], ":(exclude,glob)**/*.md"])
    if result.returncode > 1:
        sys.exit("git diff に失敗しました")
    return result.returncode == 1


print(json.dumps([{k: a[k] for k in ("id", "dir", "scheme", "signing")} for a in apps if changed(a)]))
