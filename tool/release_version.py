"""Select a new patch version for main or reuse the existing tag for a retry."""
import os
import re
import subprocess
from pathlib import Path


def git(*args):
    return subprocess.check_output(["git", *args], text=True).strip()


def version_tuple(version):
    return tuple(map(int, version.split(".")))


base = re.search(r"^version: (\d+\.\d+\.\d+)\+", Path("pubspec.yaml").read_text(encoding="utf-8"), re.M)[1]
tags = [tag[1:] for tag in git("tag").splitlines() if re.fullmatch(r"v\d+\.\d+\.\d+", tag)]
same_commit = set(git("tag", "--points-at", "HEAD").splitlines())
previous = max((version_tuple(tag) for tag in tags), default=(0, 0, 0))
existing = [tag for tag in tags if "v" + tag in same_commit]
if existing:
    version = max(existing, key=version_tuple)
elif version_tuple(base) > previous:
    version = base
else:
    major, minor, patch = previous
    version = f"{major}.{minor}.{patch + 1}"
major, minor, patch = version_tuple(version)
# Monotonic across workflow renames and reruns, including a new major/minor.
if minor >= 1000 or patch >= 1000 or major >= 2100:
    raise ValueError("Version exceeds the Android versionCode allocation")
with open(os.environ["GITHUB_OUTPUT"], "a", encoding="utf-8") as output:
    print(f"version={version}", file=output)
    print(f"android_code={major * 1_000_000 + minor * 1000 + patch}", file=output)
