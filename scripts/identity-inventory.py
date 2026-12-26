#!/usr/bin/env python3
"""Mori identity independence pass: organisation-wide Cutefish inventory.

Walks every checked-out repository in /root/work/id, finds every case-insensitive
occurrence of "cutefish", and assigns each one to a category:

  A  technically required, build-internal, not consumable from outside
  B  legally or historically required
  C  unnecessary user-facing identity  <- the work of this pass
  D  compatibility-sensitive identifier that needs a migration plan

Writes a machine-readable TSV (one row per occurrence) and a per-repo summary.
Rules are deliberately explicit and ordered: the first match wins, so a line that
is both a licence header and a package name is recorded as B, because that is the
reason it cannot simply be deleted.
"""
import json
import os
import re
import sys
from collections import Counter, defaultdict

# All four paths are overridable so the same rule set can measure the merged
# implementation trees, the candidate trees, and the published default branches.
# Defaults follow the workspace layout in DEVELOPMENT_SETUP.md: the repositories are
# siblings of this one. Every path is overridable so the same rule set can measure the
# published default branches, a working branch, or one repository at a time.
_HERE = os.path.dirname(os.path.abspath(__file__))
_WORKSPACE = os.environ.get("MORI_SCAN_ROOT") or os.path.dirname(_HERE)
ROOT = _WORKSPACE
OUT_TSV = os.environ.get("MORI_SCAN_TSV", os.path.join(_WORKSPACE, "cutefish-occurrences.tsv"))
OUT_JSON = os.environ.get("MORI_SCAN_JSON", os.path.join(_WORKSPACE, "cutefish-inventory.json"))
LISTFILE = os.environ.get("MORI_SCAN_LIST") or None
LIST_DEFAULT = [
    "mori-os", "mori-compositor", "mori-toolkit", "mori-framework", "mori-core",
    "mori-display-manager", "mori-files", "mori-settings", "mori-terminal",
    "mori-text-editor", "mori-preview", "mori-video-player", "mori-calendar",
    "mori-calculator", "mori-clock", "mori-disk-utility", "mori-system-monitor",
    "mori-screenshot", "mori-installer", "mori-documentation",
    "mori-xdg-desktop-portal", "mori-qt-plugins", "mori-computer-use", "mori-webkit",
    "mori-icon-theme", "mori-wallpapers", "mori-packaging", "mori-boot-theme", ".github",
]

SKIP_DIRS = {".git", "node_modules", "__pycache__"}

# Binary-ish extensions: counted as files, not as text occurrences.
BINARY_EXT = {".png", ".jpg", ".jpeg", ".gif", ".svg", ".ico", ".icns", ".woff",
              ".woff2", ".ttf", ".otf", ".mp4", ".webm", ".qm", ".mo", ".so",
              ".a", ".o", ".deb", ".zip", ".tar", ".gz", ".xz", ".zst", ".pdf",
              ".kra", ".blend", ".ods"}

# ---------------------------------------------------------------- rule tables
# Each rule: (category, rule_name, compiled regex, extra predicate on path)
BINARY = re.compile(r"cutefish", re.I)

# B - legal / historical. Path-based first, then content-based.
B_PATH = re.compile(
    r"(^|/)(debian/copyright|copyright|LICENSE|COPYING\.|ACKNOWLEDGEMENTS|"
    r"NOTICE|THIRD-?PARTY|docs/ATTRIBUTION|PHASE[0-9]+-ACTION-LOG|"
    r"MORI-IDENTITY-INDEPENDENCE-REPORT|docs/LEGAL|debian/changelog)", re.I)
B_CONTENT = re.compile(r"Copyright\s*[\(©c]", re.I)
CHANGELOG_PATH = re.compile(r"(^|/)debian/changelog$|(^|/)CHANGELOG", re.I)

# D - compatibility-sensitive identifiers.
D_PATTERNS = [
    ("systemd-unit-or-service-file", re.compile(r"\bcutefish-[a-z0-9][a-z0-9+-]*\.(service|socket|timer|target|path|scope)\b")),
    ("session-match-key", re.compile(r"\b(OnlyShowIn|NotShowIn|UseIn)\s*=|\bDesktop\s*=.*Cutefish", re.I)),
    ("session-identifier", re.compile(r"XDG_CURRENT_DESKTOP|DESKTOP_SESSION|XDG_SESSION_DESKTOP|QT_QPA_PLATFORMTHEME|WAYLAND_DISPLAY=|SESSIONTYPE=")),
    ("x11-atom", re.compile(r"_CUTEFISH_[A-Z0-9_]+")),
    ("cgroup-scope-prefix", re.compile(r"app-cutefish-")),
    ("runtime-or-state-path", re.compile(r"/run/cutefish|/var/(lib|cache|log)/cutefish|\.local/share/cutefish|/backgrounds/cutefish|/icons/Cutefish|/icons/cutefish")),
    ("polkit-action-id", re.compile(r"org\.cutefish\.[A-Za-z0-9_.-]+")),
    ("portal-conf-key", re.compile(r"org\.freedesktop\.impl\.portal")),
    ("pkgconfig-or-library-name", re.compile(r"cutefish-webkit|-lcutefish|libcutefish|\.pc\b")),
    ("dbus-name", re.compile(r"\borg\.cutefish(\.[A-Za-z0-9_]+)+|\borg\.cutefish\b")),
    ("wayland-protocol", re.compile(r"\bcutefish_[a-z0-9_]+")),
    ("config-path", re.compile(r"Cutefish[0-9]?/|[~$]{?[A-Za-z_]+}?/\.config/[Cc]utefish|cutefish[0-9]?\.(conf|ini|json|desktop)")),
    ("binary-or-component-name", re.compile(r"\bcutefish-[a-z0-9][a-z0-9+-]*")),
    ("soname-or-target", re.compile(r"Cutefish[0-9]?::|find_package\(\s*Cutefish|target_link_libraries\([^\)]*Cutefish")),
]

# A - technical but internal to the repository.
A_PATTERNS = [
    ("cmake-target-internal", re.compile(r"\badd_(executable|library|test|subdirectory)\s*\(\s*cutefish|project\s*\(\s*cutefish", re.I)),
    ("source-path", re.compile(r"(^|[\s\"'(=/])(src|lib|apps|tools)/[^\s\"']*/?[Cc]utefish")),
    ("internal-symbol", re.compile(r"\b(Cutefish[A-Z][A-Za-z0-9]*|cutefish[A-Za-z0-9_]+)\b")),
]

# Project-record documents: they describe the migration itself, so the word
# "Cutefish" in them is the record, not branding.
RECORD_DOCS = re.compile(
    r"(^|/)(ARCHITECTURE|ROADMAP|MIGRATION_STATUS|REPOSITORY_MAP|DEVELOPMENT_SETUP|"
    r"PROJECT_VISION|UPSTREAM_ATTRIBUTION|CONTRIBUTING|CLOUD-HANDOFF-PHASE35|"
    r"CLOUD-PROMPT-PHASE35|PHASE[0-9A-Z.-]+|MORI-IDENTITY-INDEPENDENCE-REPORT)\.md$")

# Build-system files carried over from the upstream WebKit port.
PORT_BUILD_FILE = re.compile(r"(^|/)(Sources|Platform|Options|PlatformEnable)[A-Za-z]*Cutefish[A-Za-z]*\.(txt|cmake|in)$|"
                             r"[A-Za-z]*Cutefish\.(cpp|h|mm)$")

DEB_NAME = re.compile(r"\bcutefish-[a-z0-9][a-z0-9+-]*")
DEB_PATH = re.compile(r"(^|/)debian/|(^|/)(project-map|versions|control|install-check\.sh)$|"
                      r"(^|/)iso/|\.install$|\.changes$")

# C - user-facing identity.
C_PATTERNS = [
    ("readme-prose", re.compile(r"cutefish", re.I)),
]

TEXT_LIMIT = 2_000_000
# Hand decisions for rows no rule settles, committed beside the tool so a run anywhere
# reproduces the reported numbers. MORI_SCAN_MANUAL overrides it.
MANUAL_TSV = os.environ.get("MORI_SCAN_MANUAL", os.path.join(_HERE, "identity-manual-triage.tsv"))
# Repository-relative path of that table, used to keep the scanner from auditing itself.
MANUAL_RELATIVE = os.path.relpath(MANUAL_TSV, os.path.dirname(_HERE))

# The identity audit tooling is not part of any product surface, so it is left out of the
# inventory altogether. Every one of these files quotes Cutefish identifiers - that is what
# a checker is - and counting those quotes under any of the four categories made the
# organisation's totals move whenever the tool was edited rather than whenever a repository
# changed. The pass reports measure the shipped repositories, not the measuring stick.
AUDIT_TOOLING = {
    MANUAL_RELATIVE,
    "scripts/identity-inventory.py",
    "scripts/check-identity.py",
    "scripts/check-docs.sh",
}


def load_manual():
    """Hand decisions for rows no rule could settle, keyed repo|path:line."""
    table = {}
    if not os.path.exists(MANUAL_TSV):
        return table
    with open(MANUAL_TSV, encoding="utf-8") as fh:
        next(fh, None)
        for line in fh:
            parts = line.rstrip("\n").split("\t")
            if len(parts) >= 5:
                table[f"{parts[0]}|{parts[1]}:{parts[2]}"] = (parts[3], parts[4], parts[5] if len(parts) > 5 else "")
    return table


MANUAL = load_manual()
unmatched = []
unmatched = []


WORK_RECORD_PATH = re.compile(
    r"^(PHASE[0-9A-Z]*-ACTION-LOG|CLOUD-(PROMPT|HANDOFF)|MORI-IDENTITY-INDEPENDENCE-REPORT|PACKAGE_IDENTITY_MIGRATION)"
    r"[A-Za-z0-9_-]*\.md$")
PO_LEGAL = re.compile(r"SPDX|copyright|licen[cs]e|許可證|许可证|저작권|저작권", re.I)


def classify(path, rel, lines, rel_repo):
    """Return list of (line_no, text, category, rule)."""
    hits = []
    if BINARY_PATH(rel):
        # A whole binary artwork file: recorded as a file, category by path.
        return hits
    # Two kinds of document name Cutefish on purpose and are left verbatim.
    #
    # A document whose first line is  <!-- identity: upstream -->  declares itself
    # a preserved copy of upstream's text; scripts/check-docs.sh in mori-os exempts
    # it by that marker, so rewriting its prose would misrepresent somebody else's
    # document rather than clean up Mori's.
    head = "".join(lines[:3])
    if "<!-- identity: upstream -->" in head:
        return [(i, l.rstrip("\n"), "B", "upstream-mirror-verbatim")
                for i, l in enumerate(lines, 1) if BINARY.search(l)]
    # The organisation's own work records: phase logs, the agent briefs they quote,
    # and the reports written by the identity pass itself. They name the upstream
    # project because they are about it. Same exemption check-docs.sh applies.
    if WORK_RECORD_PATH.match(rel):
        return [(i, l.rstrip("\n"), "B", "work-record")
                for i, l in enumerate(lines, 1) if BINARY.search(l)]
    repo = rel_repo[0]
    if B_PATH.search(rel):
        for i, line in enumerate(lines, 1):
            if BINARY.search(line):
                hits.append((i, line.rstrip("\n"), "B", "legal-file"))
        return hits
    if CHANGELOG_PATH.search(rel):
        for i, line in enumerate(lines, 1):
            if BINARY.search(line):
                hits.append((i, line.rstrip("\n"), "B", "changelog-history"))
        return hits

    # A catalogue entry whose msgid is a licence notice is that notice, not a
    # branding string: the URL inside it is where the licensed source lives.
    # The translated half has to be judged by its msgid, because "licence" in
    # another language is not the ASCII word any pattern would find here.
    po_legal = set()
    if rel.endswith((".po", ".pot")):
        pending = 0
        for i, line in enumerate(lines, 1):
            if re.match(r"\s*msg(id|id_plurals)\b", line):
                pending = i
            elif re.match(r"\s*msgstr\b", line) or re.match(r'\s*"', line):
                if pending and PO_LEGAL.search(lines[pending - 1]):
                    po_legal.add(i)
            elif line.strip() and not line.startswith("#"):
                pending = 0
    for i, line in enumerate(lines, 1):
        if not BINARY.search(line):
            continue
        if i in po_legal:
            hits.append((i, line.rstrip("\n"), "B", "legal-notice-entry"))
            continue
        cat, rule = rule_for(rel, line)
        if cat == "R":
            key = f"{repo}|{rel}:{i}"
            if key in MANUAL:
                cat, rule = MANUAL[key][0], MANUAL[key][1] + "/manual"
            else:
                unmatched.append(key)
        hits.append((i, line.rstrip("\n"), cat, rule))
    return hits


def BINARY_PATH(rel):
    return os.path.splitext(rel)[1].lower() in BINARY_EXT


def rule_for(rel, line):
    low = line.lower()

    # Translation catalogues mirror source strings, so a translated "Cutefish"
    # is user-facing identity that follows the source string, not a free edit.
    # Checked before the identifier rules: prose inside a msgstr that happens to
    # spell a component name is still prose.
    if rel.endswith((".po", ".pot")):
        # A catalogue entry that carries a licence notice is that notice: the
        # URL inside it is where the licensed source lives, so it is attribution
        # and not a branding string. The entry is one physical line because the
        # catalogues are generated with --no-wrap.
        if re.search(r"SPDX|copyright\s*[\(©c]|licen[cs]e|許可證|许可证", line, re.I):
            return ("B", "legal-notice-line")
        if re.match(r"\s*#:", line):
            return ("A", "catalogue-source-reference")
        if re.match(r"\s*msg(id|str|id_plurals|str_plurals)\b", line) or re.match(r"\s*#\.\s", line):
            return ("C", "translated-ui-string")
        if re.match(r"\s*(Report-Msgid-Bugs-To|Language|Project-Id-Version|MIME-Version|Content-Type|"
                    r"Content-Transfer-Encoding|PO-Revision-Date|Last-Translator|X-Generator|"
                    r"POT-Creation-Date|Language-Team)\b", line):
            return ("C", "gettext-header")

    # --- B first: a legal notice stays B whatever else is on the line -------
    if re.search(r"SPDX|copyright|licen[cs]e", line, re.I):
        return ("B", "legal-notice-line")
    if re.search(r"\bUpstream-(Name|Contact|Homepage)\b|^\s*Source\s*:", line):
        return ("B", "dep5-upstream")

    # --- D: externally consumable identifiers -------------------------------
    for name, rx in D_PATTERNS:
        if rx.search(line):
            # A package name inside a README that documents the install command
            # is still a package name, so D wins over C here.
            return ("D", name)

    # --- B: remaining legal and historical ----------------------------------
    if re.search(r"^\s*(//|#|/\*|\*)\s*(This file (is|was) (part|copyrighted)|Copyright \(C\))", line, re.I):
        return ("B", "source-header")
    if re.search(r"(historical|history|derived from|based on|upstream).{0,80}(reference|commit|tag|release)", line, re.I):
        if re.search(r"github\.com/cutefishos", line) and re.search(r"commit|tag|releases/tag", line, re.I):
            return ("B", "provenance-link")

    # --- A: code identifiers, checked before the prose rules so that a C++
    #     namespace in a comment is not mistaken for user-facing branding -----
    if re.search(r"\b(cutefish|Cutefish)::|namespace\s+cutefish|using\s+namespace\s+cutefish|\bCUTEFISH_[A-Z0-9_]+\b|\bPLATFORM\(CUTEFISH\)", line, re.I):
        return ("A", "code-identifier")
    if re.search(r"(^|\s)(//|#)\s*(\}\s*)?//?\s*namespace\s+cutefish|namespace\s+[Cc]utefish\b", line):
        return ("A", "code-identifier")

    # --- A/D: include paths and generated headers are code, not branding ----
    if re.search(r'^\s*#\s*(include|import)\b|\b#include\b|\bwasm_import_module\b', line):
        return ("D", "include-path")
    if re.search(r'\b(cutefish|Cutefish)/[a-z0-9_/]+\.h\b', line):
        return ("D", "include-path")
    if re.search(r'^(\s*)(//|#)\s*(Adapted for|Upstream|Original|Based on|Derived from)\b', line):
        return ("B", "provenance-comment")

    # --- technical or historical detail that only looks like branding -------
    if re.search(r"""(~|\$\{?\w*\}?/|/etc/|/var/|/usr/)[^ \t"']*cutefish""", line) \
            or re.search(r"\bcutefish\.[a-z]+(\.[a-z]+)*\b", line) \
            or re.search(r"/org/cutefish|/org/freedesktop", line):
        return ("D", "identifier-in-text")
    if re.search(r"counterpart|stand-in|chromium/src|WebKit fork|upstream (commit|revision)", line, re.I):
        return ("B", "provenance-comment")
    # Added by the third pass, which found that the first two never read the `.github`
    # subtree of any repository (see the note in main()): a shell glob or a grep that
    # matches both package-name series is only correct while the rename is unfinished,
    # and a data directory still spelled the old way is a migration item, not branding.
    if re.search(r"\*cutefish\*|\bgrep -E '?mori\|cutefish'?", line) \
            or re.search(r"backgrounds/cutefish|\bcutefishos\.[a-z]+\.[a-z]+", line):
        return ("D", "binary-or-component-name")
    if re.search(r"(^|/)(tests?|test)/|_test\.(cpp|h|py)$|\.py$", rel) and not rel.endswith(".md"):
        return ("A", "test-fixture")

    # --- C: user-facing identity --------------------------------------------
    # An attribution sentence is the legal/historical record, not branding.
    if re.search(r"derived from|originally (written|published)|came from|provenance|"
                 r"upstream.{0,40}(publishes|repository|archive)|renamed when they moved|"
                 r"on the move from|not affiliated with|stands on work by|"
                 r"is built on (the )?(work of )?(the )?Cutefish", line, re.I):
        return ("B", "attribution-sentence")
    # Added by the 3.5 revision. A sentence about artwork that arrived with the copy -
    # "this capture is inherited, it shows Cutefish's own desktop" - is the provenance
    # record for a file, which is what section 8 of the brief asks to preserve. Without
    # this rule the classifier read those sentences as branding and a repository could
    # not document where its screenshots came from without scoring worse for it.
    #
    # Naming upstream's CI repository is the same kind of statement - which reusable
    # workflow a build calls is a fact about provenance, not Mori presenting itself as
    # Cutefish. A `uses:` directive is the exception: that one is a live dependency on
    # another organisation's workflow, and it stays classified as such.
    if re.search(r"cutefishos/\.github", line, re.I) and not re.search(r"^\s*(-\s*)?uses\s*:", line):
        return ("B", "provenance-prose")
    if re.search(r"inherited|reference capture|came with the repository|taken on the upstream|"
                 r"shows Cutefish branding|is Cutefish'?s own|no Cutefish name in it|"
                 r'named "Cutefish"|reads "Cutefish"|named .Cutefish.', line, re.I):
        return ("B", "provenance-prose")
    # Preprocessor include guards and platform macros are code, not prose.
    if re.search(r"^\s*#\s*(ifndef|ifdef|endif|define)\b", line) and re.search(r"[Cc]utefish", line):
        return ("A", "preprocessor-identifier")

    if re.search(r"github\.com/cutefishos", line):
        if re.search(r"Report-Msgid-Bugs-To", line):
            return ("C", "gettext-header")
        return ("B", "upstream-repo-link")
    # Added by the third pass. A code comment that names the upstream organisation is
    # the reason the file says what it says - "this used to call their recipe", "this
    # value was their bucket name" - so it records history rather than presenting the
    # product. Only a real comment marker counts, so a markdown heading or a sentence
    # in a README is not excused by this rule.
    if re.search(r"^\s*(//|#(?![!a-zA-Z])|/\*)", line) and re.search(
            r"cutefishos\b|used to call|was Cutefish'?s own|Cutefish'?s own bucket|"
            r"Derived in structure from", line):
        return ("B", "provenance-comment")
    if re.search(r"(cutefish(os)?\.(io|com|org)|www\.cutefish)", line, re.I):
        return ("C", "upstream-website")
    if rel.endswith(("README.md", ".desktop", ".appdata.xml", ".metainfo.xml")) or "/docs/" in "/" + rel:
        return ("C", "user-facing-text")
    if re.search(r"(^|/)debian/(control|rules|compat|dirs|docs|install)$", rel, re.I) \
            or rel.endswith((".install", ".dirs", ".docs")) or rel.endswith("/control"):
        if re.search(r"^\s*(Package|Architecture)\s*:", line) is None and re.search(r"cutefish", low, re.I):
            return ("C", "packaging-file-text")
    if re.search(r"^\s*Description", line, re.I) and re.search(r"cutefish", low, re.I):
        return ("C", "package-description-text")
    if re.search(r"(windowTitle|setWindowTitle|DisplayName|About|tr\()", line) and re.search(r"cutefish", low, re.I):
        return ("C", "ui-string")
    if re.search(r"^\s*(//|#|\*|/\*)", line) and re.search(r"cutefish", low, re.I):
        return ("C", "comment")

    # --- second pass: what the first rules left as needs-review --------------

    # Project record documents.
    if RECORD_DOCS.search("/" + rel):
        return ("B", "project-record-doc")

    # Upstream WebKit port build description files.
    if PORT_BUILD_FILE.search("/" + rel):
        return ("A", "upstream-port-build-file")

    # CMake helper variables and objdump plumbing in the icon/theme builds.
    if re.search(r"\b_cutefish_[a-z0-9_]+\b|\bCUTEFISH_\$\{", line):
        return ("A", "cmake-internal-variable")

    # Debian packaging: a cutefish-* name in packaging is a package name.
    if DEB_PATH.search("/" + rel) and DEB_NAME.search(line):
        return ("D", "deb-package-name")

    # User-facing strings that reach a terminal, a --help screen or a dialog.
    if re.search(r"setApplicationDescription\s*\(|setApplicationName\s*\(", line):
        return ("C", "application-description")
    if re.search(r"printf\s*\(|std::cout\s*<<|qWarning|Usage:", line) and re.search(r"Cutefish", line):
        return ("C", "help-or-banner-text")
    if re.search(r"<vendor>|<message>", line) and re.search(r"Cutefish", line):
        return ("C", "polkit-or-notification-text")
    if re.search(r'PW_KEY_APP_NAME|pw_stream_new|pw_properties_new|setApplicationName|DesktopFileName', line):
        return ("C", "media-or-session-app-name")
    if re.search(r"^\s*(Name|Comment|GenericName|X-GNOME-FullName)\s*=", line):
        return ("C", "desktop-or-theme-label")
    if re.search(r"^\s*(Description(-[A-Za-z0-9_]+)?)\s*:|^\s*#[iI]f|maxdepth|MSGID", line):
        return ("C", "packaged-description-text")
    if re.search(r"message\s*\(\s*(STATUS|WARNING|FATAL_ERROR)|echo\s|Q_|strncpy\([^,]+,\s*[\"']|\.name\s*=", line):
        return ("A", "diagnostic-or-internal-name")

    # --- A: technical internal ----------------------------------------------
    for name, rx in A_PATTERNS:
        if rx.search(line):
            return ("A", name)
    return ("R", "needs-review")


def main():
    repos = []
    bases = {}
    import subprocess
    if LISTFILE and os.path.exists(LISTFILE):
        # one "repository base-ref" pair per line, as the pass reports were built with
        with open(LISTFILE) as fh:
            for line in fh:
                parts = line.split()
                if len(parts) == 2:
                    repos.append(parts[0])
                    bases[parts[0]] = subprocess.run(
                        ["git", "-C", os.path.join(ROOT, parts[0]), "rev-parse", "--short", "HEAD"],
                        capture_output=True, text=True).stdout.strip() + "(" + parts[1] + ")"
    else:
        # the organisation's repository list, whatever of it is checked out beside us
        for name in LIST_DEFAULT:
            if not os.path.isdir(os.path.join(ROOT, name)):
                continue
            repos.append(name)
            r = subprocess.run(["git", "-C", os.path.join(ROOT, name), "rev-parse", "--short", "HEAD"],
                               capture_output=True, text=True)
            bases[name] = (r.stdout.strip() or "tree") + "(HEAD)"

    rows = []
    per_repo = defaultdict(Counter)
    per_rule = defaultdict(Counter)
    binary_files = defaultdict(list)
    skipped_large = []

    for repo in repos:
        top = os.path.join(ROOT, repo)
        # `/.git` as a substring also matches a repository literally named `.github`,
        # which silently dropped that whole repository from the first two passes.
        # Only a real git directory - one called exactly `.git` - is excluded.
        for dirpath, dirnames, filenames in os.walk(top):
            dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS and d != ".git"]
            if os.path.basename(dirpath.rstrip("/")) == ".git":
                dirnames[:] = []
                continue
            for fn in filenames:
                full = os.path.join(dirpath, fn)
                rel = os.path.relpath(full, top)
                if rel.startswith(".git/") or "/.git/" in rel:
                    continue
                # The hand-decision table is an audit record, not product text: scanning
                # it makes the tool report itself, and every row it quotes, as unresolved.
                if rel in AUDIT_TOOLING:
                    continue
                if BINARY_PATH(rel):
                    if BINARY.search(rel):
                        binary_files[repo].append(rel)
                    continue
                try:
                    if os.path.getsize(full) > TEXT_LIMIT:
                        skipped_large.append(f"{repo}:{rel}")
                        continue
                    with open(full, "r", encoding="utf-8", errors="replace") as fh:
                        lines = fh.readlines()
                except (OSError, IsADirectoryError):
                    continue
                for ln, text, cat, rule in classify(full, rel, lines, (repo,)):
                    rows.append((repo, bases[repo], rel, ln, cat, rule,
                                 re.sub(r"\s+", " ", text)[:300]))
                    per_repo[repo][cat] += 1
                    per_rule[rule][cat] += 1

    with open(OUT_TSV, "w", encoding="utf-8") as fh:
        fh.write("repo\tbase\tpath\tline\tcategory\trule\ttext\n")
        for r in rows:
            fh.write("\t".join(str(x) for x in r) + "\n")

    summary = {
        "repos": {r: {"base": bases[r], **dict(per_repo[r]),
                      "total": sum(per_repo[r].values()),
                      "binary_files_named_cutefish": binary_files.get(r, [])}
                  for r in repos},
        "rules": {k: dict(v) for k, v in per_rule.items()},
        "occurrences": len(rows),
        "skipped_large_files": skipped_large,
        "unmatched_manual": unmatched,
    }
    with open(OUT_JSON, "w", encoding="utf-8") as fh:
        json.dump(summary, fh, indent=1)

    print("occurrences:", len(rows))
    print("category totals:", dict(Counter(r[4] for r in rows)))
    print("\nper repo:")
    for r in repos:
        c = per_repo[r]
        print(f"  {r:<24} A={c['A']:<5} B={c['B']:<5} C={c['C']:<5} D={c['D']:<5} R={c['R']:<5} "
              f"total={sum(c.values()):<6} "
              f"files_named_cutefish={len(binary_files.get(r, []))}")
    print("\nper rule:")
    for k, v in sorted(per_rule.items(), key=lambda kv: -sum(kv[1].values())):
        print(f"  {k:<26} {dict(v)}")
    if unmatched:
        print("\nSTILL UNCLASSIFIED:", len(unmatched))
        for u in unmatched:
            print("  ", u)
    if skipped_large:
        print("\nskipped (over 2 MB):", *skipped_large, sep="\n  ")


if __name__ == "__main__":
    sys.exit(main())
