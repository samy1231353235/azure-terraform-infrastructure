"""Offline checks of tracked text and reachable Git blobs. No secret values printed."""
import ast
import pathlib
import re
import subprocess
import sys
import urllib.parse
import xml.etree.ElementTree as ET

root = pathlib.Path.cwd()
patterns = {
    "GitHub token": re.compile(rb"\b(?:gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{50,})\b"),
    "private key": re.compile(rb"-----BEGIN (?:[A-Z0-9]+ )*PRIVATE KEY-----"),
    "AWS access key": re.compile(rb"\b(?:AKIA|ASIA)[A-Z0-9]{16}\b"),
    "Azure storage connection key": re.compile(rb"(?i)AccountKey=[A-Za-z0-9+/]{70,}={0,2}"),
}
def git(*args):
    return subprocess.check_output(["git", *args])

def secret_hits(data):
    return [name for name, pattern in patterns.items() if pattern.search(data)]

def checks():
    errors = []
    paths = [pathlib.Path(p.decode("utf-8")) for p in git("ls-files", "-z").split(b"\0") if p]
    for path in paths:
        if not path.is_file():
            continue
        if path.is_symlink():
            errors.append(f"Unexpected symlink: {path}")
            continue
        if path.stat().st_size > 2_000_000:
            continue
        data = path.read_bytes()
        for name in secret_hits(data):
            errors.append(f"{path}: possible {name}")
        if path.suffix.lower() == ".py":
            try:
                ast.parse(data, filename=str(path))
            except SyntaxError as exc:
                errors.append(f"{path}:{exc.lineno}: Python syntax error")
        if path.suffix.lower() == ".xml":
            try:
                ET.fromstring(data)
            except ET.ParseError as exc:
                errors.append(f"{path}: XML syntax error: {exc}")
        if path.name.lower() in ("readme.md", "security.md") or path == pathlib.Path("docs/portfolio.md"):
            for target in re.findall(r"(?<!!)\[[^\]\n]+\]\(([^)\n]+)\)", data.decode("utf-8", errors="replace")):
                target = target.split("#", 1)[0]
                if not target or re.match(r"^[a-zA-Z][a-zA-Z0-9+.-]*:", target):
                    continue
                dest = path.parent / urllib.parse.unquote(target)
                if not dest.exists():
                    errors.append(f"{path}: missing local link {target}")
    return errors

def history():
    errors = []
    objects = git("rev-list", "--objects", "--all").splitlines()
    scanned = skipped = 0
    for entry in objects:
        oid = entry.split(b" ", 1)[0].decode("ascii")
        if git("cat-file", "-t", oid).strip() != b"blob":
            continue
        if int(git("cat-file", "-s", oid)) > 2_000_000:
            skipped += 1
            continue
        data = git("cat-file", "blob", oid)
        scanned += 1
        for name in secret_hits(data):
            errors.append(f"Historical blob {oid[:12]}: possible {name}")
    print(f"History: {scanned} blobs inspected; {skipped} large blobs skipped.")
    return errors

if __name__ == "__main__":
    problems = checks()
    if "--history" in sys.argv:
        problems += history()
    for problem in problems:
        print(problem)
    print(f"Repository checks: {len(problems)} finding(s).")
    sys.exit(bool(problems))
