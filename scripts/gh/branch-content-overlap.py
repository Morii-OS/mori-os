#!/usr/bin/env python3
"""Does an unmerged branch contain anything main does not already have?

pr-base-branch-state.sh shows which base branches are still ahead of main; 21 open pull requests sit
on top of those branches. Before any of them can be retargeted at main it has to be known whether the
branch commit underneath them is already landed content - rewritten twice and merged through a later
pull request, which is what happened in the identity migration - or genuinely unlanded work that would
be orphaned by a retarget.

For each branch this reads the compare diff against main, takes the added lines of each changed file,
and measures how many of them appear verbatim in that file on main today. Blank lines and lines shorter
than four characters are ignored, because matching those says nothing. A file that does not exist on
main counts as entirely new content, and is reported separately from files that could not be read:
conflating the two is how "the branch says nothing new" gets measured off an API error.

    branch-content-overlap.py PAIRS.tsv OUT.tsv [REF]

Output columns: repo, branch, files, added_lines, already_in_main, new_files, coverage, verdict,
head_subject. verdict is `landed` (>=95% present), `partial` (>=25%), `new` (<25%), `empty` (no
comparable lines) or `unreadable`. Nothing here merges, retargets or closes anything.
"""
import base64
import json
import os
import sys
import urllib.parse
import urllib.request

TOKEN = os.environ.get("GH_TOKEN") or os.environ.get("MoriFG") or ""
API = "https://api.github.com"
fails = 0


def get(url, accept="application/vnd.github+json"):
    req = urllib.request.Request(url, headers={
        "Authorization": "Bearer " + TOKEN,
        "Accept": accept,
        "User-Agent": "mori-phase4-pr-triage",
    })
    try:
        with urllib.request.urlopen(req, timeout=60) as r:
            return r.read().decode("utf-8", "replace")
    except urllib.error.HTTPError as exc:
        return "HTTP-ERROR %d" % exc.code if exc.code >= 500 else "HTTP-ERROR %d" % exc.code
    except Exception as exc:                                   # noqa: BLE001
        return "HTTP-ERROR %s" % exc


def is_error(body):
    return body is None or body.startswith("HTTP-ERROR")


def file_at(repo, path, ref):
    """("ok", text) | ("absent", None) | ("error", reason) for one file on one ref."""
    body = get("%s/repos/Morii-OS/%s/contents/%s?ref=%s"
               % (API, repo, urllib.parse.quote(path, safe=""), urllib.parse.quote(ref, safe="")))
    if body.startswith("HTTP-ERROR 404"):
        return "absent", None
    if is_error(body):
        return "error", body
    try:
        d = json.loads(body)
    except Exception:                                          # noqa: BLE001
        return "error", "unparseable contents response"
    if isinstance(d, list):                                    # the path is a directory, not a file
        return "absent", None
    return "ok", base64.b64decode(d.get("content", "")).decode("utf-8", "replace")


def added_by_file(patch_body):
    """{path: [added lines]} from a compare response's files array."""
    out = {}
    for entry in patch_body.get("files", []):
        out[entry["filename"]] = [l[1:] for l in (entry.get("patch") or "").splitlines()
                                  if l.startswith("+") and not l.startswith("+++")]
    return out


def main():
    global fails
    if len(sys.argv) < 3:
        sys.stderr.write("usage: branch-content-overlap.py PAIRS.tsv OUT.tsv [REF]\n")
        return 2
    ref = sys.argv[3] if len(sys.argv) > 3 else "main"
    with open(sys.argv[1]) as handle:
        pairs = [ln.split("\t")[:2] for ln in handle.read().splitlines() if ln.strip() and not ln.startswith("repo\t")]

    with open(sys.argv[2], "w") as out:
        out.write("repo\tbranch\tfiles\tadded\talready_in_main\tnew_files\tcoverage\tverdict\thead_subject\n")
        for repo, branch in pairs:
            enc = urllib.parse.quote(branch, safe="")
            body = get("%s/repos/Morii-OS/%s/compare/main...%s?per_page=100" % (API, repo, enc))
            if is_error(body):
                out.write("%s\t%s\t?\t?\t?\t?\t?\tunreadable\t%s\n" % (repo, branch, body))
                sys.stderr.write("  %s %s: compare failed: %s\n" % (repo, branch, body))
                fails += 1
                continue
            cmp = json.loads(body)
            commits = cmp.get("commits", [])
            subject = commits[-1]["commit"]["message"].splitlines()[0] if commits else "(no commits)"
            added = added_by_file(cmp)
            total = present = newfiles = 0
            for path, lines in added.items():
                useful = [l.strip() for l in lines if len(l.strip()) >= 4]
                if not useful:
                    continue
                total += len(useful)
                state, current = file_at(repo, path, ref)
                if state == "error":
                    sys.stderr.write("  %s %s: cannot read %s on %s (%s)\n" % (repo, branch, path, ref, current))
                    fails += 1
                    continue
                if state == "absent":
                    newfiles += len(useful)                    # file is not on main at all: new content
                    continue
                have = set(l.strip() for l in current.splitlines())
                present += sum(1 for l in useful if l in have)
            cov = round(100.0 * present / total, 1) if total else 0.0
            verdict = ("empty" if not total else
                       "landed" if cov >= 95 else
                       "partial" if cov >= 25 else "new")
            out.write("%s\t%s\t%d\t%d\t%d\t%d\t%s\t%s\t%s\n" % (
                repo, branch, len(added), total, present, newfiles, cov, verdict, subject[:70]))
            out.flush()
            sys.stderr.write("%s %s %s %.1f%% (%d/%d, %d in files main lacks) commits=%d | %s\n" % (
                repo, branch, verdict, cov, present, total, newfiles, len(commits), subject[:60]))
    sys.stderr.write("wrote %s (%d rows, %d api failures)\n" % (sys.argv[2], len(pairs), fails))
    return 1 if fails else 0


if __name__ == "__main__":
    sys.exit(main())
