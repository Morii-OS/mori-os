#!/usr/bin/env python3
"""Writes the close-as-superseded comment for one stale README pull request.

Nothing here posts anything. It turns the measurements taken by collect-pr-containment.sh,
pr-content-overlap.py and the README landing-commit lookup into one accurate comment per pull
request, so the reason recorded on GitHub is the evidence and not a summary of it.

    pr-superseded-comment.py DATA.json OUT.md

DATA.json is a list of objects with the fields used below; OUT.md collects the bodies, each preceded
by a `=== repo#number` line, so they can be reviewed before anything is sent.
"""
import json
import sys

TEMPLATE = """Closing as **superseded** (Phase 4 PR triage, 2026-12-26). This is a content measurement, not an age judgement.

**What this pull request carries.** {files} file{file_s}, {measured} added lines: the identity rewrite of `README.md`.

**{head_line}.** {present} of {measured} added lines of this branch's `README.md` are present, verbatim, in the `README.md` currently on `main`. {blob_note}{section_note}The rewrite that is on `main` came from **{landed}** - "{landed_title}" - merged {landed_at}.{regression}

**Its base branch cannot deliver it anyway.** This pull request targets `{base}`, and comparing `{base}` against `main` gives **{ahead} commits ahead, {behind} behind**{base_note}. Merging it advances that branch and puts nothing on the default branch, which is where the README that users read actually comes from.

**Nothing was deleted or rewritten.** The branch stays where it is; if any wording unique to it is still wanted, it can be taken from `{head}` and sent as a fresh change against `main`.
"""


def build(d):
    """One comment body from one measurement record."""
    if d.get("blob_identical"):
        blob_note = ("The file on this branch is byte-identical to the file on `main` (blob `%s`), so there is "
                     "nothing left to merge. " % d["blob"])
    else:
        blob_note = ""
    if d.get("mode") == "rewritten":
        head_line = ("This is the same README rewrite, in an earlier wording - `main` has a newer one")
    else:
        head_line = "That content is already on `main`"
    if d.get("has_section"):
        section_note = "`main` already carries the `## Part of Mori OS` section with its naming, provenance and build paragraphs. "
    else:
        section_note = ("The `README.md` on `main` presents the project as Mori OS and names its upstream in its own "
                        "structure rather than under a literal `## Part of Mori OS` heading. ")
    regression = ""
    if d.get("missing_line"):
        regression = ("\n\nThe single line this branch would still add is `%s`, and `main` carries the corrected form "
                      "of it - so this pull request must not be merged, it would undo a merged fix."
                      % d["missing_line"])
    if d["ahead_of_base_branch"] == "0":
        base_note = ", i.e. every commit on it is already in `main` and the branch is spent"
    elif d.get("base_note_kind") == "ci":
        base_note = ("; the two commits it does still hold are the CI change, unrelated to this README, and they are "
                     "the business of another pull request")
    else:
        base_note = ""
    return TEMPLATE.format(
        head_line=head_line,
        files=d["files"],
        file_s="" if d["files"] == 1 else "s",
        added=d["added"],
        present=d["present"],
        measured=d["measured"],
        blob_note=blob_note,
        section_note=section_note,
        landed=d["landed_pr"],
        landed_title=d["landed_title"],
        landed_at=d["landed_at"],
        regression=regression,
        base=d["base"],
        head=d["head"],
        ahead=d["ahead_of_base_branch"],
        behind=d["behind_of_base_branch"],
        base_note=base_note,
    )


def main():
    if len(sys.argv) < 3:
        sys.stderr.write("usage: pr-superseded-comment.py DATA.json OUT.md\n")
        return 2
    with open(sys.argv[2], "w") as out:
        for d in json.load(open(sys.argv[1])):
            d.setdefault("mode", "landed")
            out.write("=== %s#%s\n%s\n" % (d["repo"], d["number"], build(d)))
    return 0


if __name__ == "__main__":
    sys.exit(main())
