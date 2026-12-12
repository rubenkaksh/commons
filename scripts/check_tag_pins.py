#!/usr/bin/env python3
"""List every consumer's pinned commons/forkable git tag and flag drift.

Usage: check_tag_pins.py <root> [<root> ...]   (default: ~/projects/sandbox/workspaces)
Rule 13: a pin may be at most ONE MINOR behind the latest tag of that repo.
Exit 1 if any pin is further behind (or not a tag). Never edits anything.
"""
import os, re, subprocess, sys

REPOS = {"commons": "https://github.com/rubenkaksh/commons.git",
         "forkable_flutter": "https://github.com/rubenkaksh/forkable_flutter.git"}

def latest(url):
    out = subprocess.run(["git", "ls-remote", "--tags", url], capture_output=True, text=True).stdout
    tags = [tuple(map(int, m.groups())) for m in re.finditer(r"refs/tags/v(\d+)\.(\d+)\.(\d+)$", out, re.M)]
    return max(tags) if tags else None

def pins(text):
    # a dependency block: name: / git: / url: ... / ref: ...
    for m in re.finditer(r"^\s*(\w+):\s*\n\s*git:\s*\n((?:\s+.*\n){1,5})", text, re.M):
        body = m.group(2)
        url = re.search(r"url:\s*(\S+)", body)
        ref = re.search(r"ref:\s*(\S+)", body)
        if url:
            yield m.group(1), url.group(1), ref.group(1) if ref else None

def main():
    roots = sys.argv[1:] or [os.path.expanduser("~/projects/sandbox/workspaces")]
    latest_tag = {k: latest(u) for k, u in REPOS.items()}
    bad = 0
    for root in roots:
        for d, dirs, files in os.walk(root):
            dirs[:] = [x for x in dirs if x not in (".git", "build", ".dart_tool", "node_modules", ".symlinks")]
            if "pubspec.yaml" not in files:
                continue
            path = os.path.join(d, "pubspec.yaml")
            for name, url, ref in pins(open(path).read()):
                repo = next((k for k in REPOS if k in url), None)
                if not repo:
                    continue
                lt = latest_tag[repo]
                m = re.fullmatch(r"v(\d+)\.(\d+)\.(\d+)", ref or "")
                if not m or not lt:
                    status = "NOT-A-TAG"; bad += 1
                else:
                    p = tuple(map(int, m.groups()))
                    behind = (lt[0] - p[0]) * 1000 + (lt[1] - p[1]) if lt[0] == p[0] else 9999
                    status = "ok" if behind <= 1 else f"DRIFT ({behind} minor behind v{lt[0]}.{lt[1]}.{lt[2]})"
                    bad += status != "ok"
                print(f"{status:34} {name:16} {ref}  {os.path.relpath(path, root)}")
    sys.exit(1 if bad else 0)

main()
