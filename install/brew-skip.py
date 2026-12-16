#!/usr/bin/env python3
"""Print the Brewfile without the entries already installed by other means.

Usage: brew-skip.py BREWFILE  (filtered Brewfile on stdout, one line per
skipped entry on stderr). An entry Homebrew itself installed is kept, so
brew bundle still upgrades it. Otherwise:

  brew "NAME"  skipped when a command NAME is on PATH outside the system
               folders (macOS's own bash or git do not count);
  cask "NAME"  skipped when one of its apps is in /Applications or
               ~/Applications, or one of its commands is on PATH.

BREW (default "brew") and DOTFILES_APP_DIRS (colon-separated) are for tests.
"""
import json
import os
import re
import shutil
import subprocess
import sys

SYSTEM_DIRS = {"/bin", "/usr/bin", "/sbin", "/usr/sbin"}
ENTRY = re.compile(r'^\s*(brew|cask)\s+"([^"]+)"')


def brew(*args):
    out = subprocess.run([os.environ.get("BREW", "brew"), *args],
                         capture_output=True, text=True, check=False)
    return out.stdout if out.returncode == 0 else ""


def command_elsewhere(name):
    """Path of NAME on PATH, ignoring the system folders, or None."""
    dirs = [d for d in os.environ.get("PATH", "").split(os.pathsep)
            if d and os.path.normpath(d) not in SYSTEM_DIRS]
    return shutil.which(name, path=os.pathsep.join(dirs))


def cask_artifacts(tokens):
    """{token: (apps, commands)} from brew's cask metadata."""
    found = {}
    if not tokens:
        return found
    try:
        casks = json.loads(brew("info", "--cask", "--json=v2", *tokens) or "{}").get("casks", [])
    except ValueError:
        return found
    for cask in casks:
        apps, commands = [], []
        for artifact in cask.get("artifacts", []):
            for app in artifact.get("app", []):
                if isinstance(app, str):
                    apps.append(os.path.basename(app))
            # A command: {"binary" or "command_wrapper": [source, ...], "target": installed path}
            for key in ("binary", "command_wrapper"):
                if artifact.get(key):
                    first = next((b for b in artifact[key] if isinstance(b, str)), "")
                    commands.append(os.path.basename(artifact.get("target") or first))
        found[cask.get("token", "")] = (apps, [c for c in commands if c])
    return found


def main(path):
    with open(path, encoding="utf-8") as f:
        lines = f.read().splitlines()
    formulae = set(brew("list", "--formula", "-1").split())
    casks = set(brew("list", "--cask", "-1").split())
    app_dirs = os.environ.get(
        "DOTFILES_APP_DIRS", "/Applications:" + os.path.expanduser("~/Applications")).split(":")

    entries = [(i, m.group(1), m.group(2)) for i, line in enumerate(lines)
               if (m := ENTRY.match(line))]
    missing_casks = [name for _, kind, name in entries
                     if kind == "cask" and name.split("/")[-1] not in casks]
    artifacts = cask_artifacts(missing_casks)

    skip = set()
    for i, kind, name in entries:
        short = name.split("/")[-1]
        if kind == "brew" and short not in formulae:
            where = command_elsewhere(short)
        elif kind == "cask" and short not in casks:
            apps, commands = artifacts.get(short, ([], []))
            where = next((os.path.join(d, a) for a in apps for d in app_dirs
                          if os.path.isdir(os.path.join(d, a))), None)
            where = where or next((p for c in commands if (p := command_elsewhere(c))), None)
        else:
            continue
        if where:
            skip.add(i)
            print(f"  skipped {kind} {short}: already installed at {where}", file=sys.stderr)

    for i, line in enumerate(lines):
        if i not in skip:
            print(line)


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("usage: brew-skip.py BREWFILE")
    main(sys.argv[1])
