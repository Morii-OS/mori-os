#!/usr/bin/env python3
"""Does an open pull request still contain anything main does not already have?

Ahead/behind counts (collect-pr-containment.sh) answer whether the *commits* are in main. They do
not answer the question that decides a stale chain: whether the *content* landed by another route.
The identity migration is the case in point. Several repositories had their README rewritten twice -
once on a branch whose pull request is still open against a sibling branch, once through a later
merged pull request. Git says the open branch is one commit ahead of main, so the pull request looks
live; the file in main already says the same thing, so merging it would land nothing.

For every open pull request this reads the patch, takes the added lines of each changed file, and
measures how many of them are already present, verbatim, in the current base branch. Blank lines and
lines shorter than four characters are ignored, because matching those says nothing.

    pr-content-overlap.py LIST.tsv OUT.tsv [REF]

REF defaults to each pull request's own base branch; pass `main` to ask the question "is this
already on main" rather than "is this already on the branch it wants to merge into".

Output columns: repo, number, files, added_lines, already_in_base, coverage, verdict.
verdict is `landed` (>=95% of added lines already present), `partial` (>=25%), `new` (<25%) or
`unreadable`. `landed` is the measurement a close-as-superseded decision can be defended on; nothing
here closes anything.
"""
import base64
import json
import os
import sys
import urllib.parse
import urllib.request

TOKEN = os.environ.get("GH_TOKEN") or os.environ.get("MoriFG") or ""
API = "https://api.github.com"


def get(url, raw=False):
    req = urllib.request.Request(url, headers={
        "Authorization": "Bearer " + TOKEN,
        "Accept": "application/vnd.github.v3.diff" if raw else "application/vnd.github+json",
        "User-Agent": "mori-phase4-pr-triage",
    })
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return r.read().decode("utf-8", "replace")
    except Exception as exc:                                   # noqa: BLE001 - a fetch failure is a result
        sys.stderr.write("  fetch failed %s: %s\n" % (url.rsplit("/", 2)[-2:], exc))
        return None


def pr_json(repo, number):
    body = get("%s/repos/Morii-OS/%s/pulls/%s" % (API, repo, number))
    return json.loads(body) if body else None


def file_at(repo, path, ref):
    """Contents of one file on one ref, or None."""
    body = get("%s/repos/Morii-OS/%s/contents/%s?ref=%s" % (API, repo, urllib.parse.quote(path), urllib.parse.quote(ref)))
    if not body:
        return None
    try:
        d = json.loads(body)
        if isinstance(d, list):                                # the path is a directory, not a file
            return ""
        return base64.b64decode(d.get("content", "")).decode("utf-8", "replace")
    except Exception:                                          # noqa: BLE001
        return None


def added_by_file(patch):
    """{path: [added lines]} from a unified diff, ignoring deletions and context."""
    out, path = {}, None
    for line in (patch or "").splitlines():
        if line.startswith("diff --git "):
            path = line.split(" b/")[-1].strip()
            out.setdefault(path, [])
            continue
        if line.startswith("+++") or line.startswith("---") or line.startswith("@@"):
            continue
        if line.startswith("+") and path is not None:
            out[path].append(line[1:])
    return out


def main():
    ref_override = sys.argv[3] if len(sys.argv) > 3 else ""
    if len(sys.argv) < 3:
        sys.stderr.write("usage: pr-content-overlap.py LIST.tsv OUT.tsv\n")
        return 2
    with open(sys.argv[1]) as handle:
        pairs = [ln.split("\t")[:2] for ln in handle.read().splitlines() if ln.strip()]
    with open(sys.argv[2], "w") as out:
        out.write("repo\tnumber\tfiles\tadded\talready_present\tcoverage\tverdict\n")
        for repo, number in pairs:
            pr = pr_json(repo, number)
            if not pr:
                out.write("%s\t%s\t?\t?\t?\t?\tunreadable\n" % (repo, number))
                continue
            patch = get(pr["url"], raw=True)
            base = ref_override or pr.get("base", {}).get("ref") or "main"
            added = added_by_file(patch)
            total = present = 0
            for path, lines in added.items():
                useful = [l.strip() for l in lines if len(l.strip()) >= 4]
                if not useful:
                    continue
                current = file_at(repo, path, base)
                if current is None:
                    sys.stderr.write("  %s#%s: cannot read %s on %s\n" % (repo, number, path, base))
                    total += len(useful)
                    continue
                have = set(l.strip() for l in current.splitlines())
                total += len(useful)
                present += sum(1 for l in useful if l in have)
            cov = round(100.0 * present / total, 1) if total else 0.0
            verdict = ("empty" if not total else
                       "landed" if cov >= 95 else
                       "partial" if cov >= 25 else "new")
            out.write("%s\t%s\t%d\t%d\t%d\t%s\t%s\n" % (
                repo, pr.get("number"), len(added), total, present, cov, verdict))
            out.flush()
            sys.stderr.write("%s#%s %s %.1f%% (%d/%d lines) base=%s\n" % (
                repo, number, verdict, cov, present, total, base))
    return 0


if __name__ == "__main__":
    sys.exit(main())
