#!/usr/bin/env python3
"""Reads a Mori OS image's package database and writes the artifacts a validation
report is supposed to be backed by: what is installed, where each Mori-built
package came from, and whether the shipped system's dependencies are satisfied.

Why read the image rather than the build log: the log says what the build asked
for, the image says what it got. A live image whose squashfs carries an
unresolvable Depends line boots and then fails in a way that looks like a broken
application, so the dependency check is done against the extracted database -
which is also the only way to check it on this host, since loop devices do not
work and the squashfs cannot be mounted.

    image-manifest.py --status STATUS --mori-packages PACKAGES \
                      --dsc-dir DIR --outdir DIR [--repo-url URL]

--status is /var/lib/dpkg/status taken out of the image (unsquashfs -x).
--mori-packages is the Packages index of the suite the image installed from; a
package whose name and version appear there is Mori-built, which is the honest
test - the alternative is trusting the package name, and wave 1 renamed only
five of them.
"""

import argparse
import os
import re
import subprocess
import sys
import tempfile

# dpkg fields worth carrying into a manifest. Anything else is maintainer prose.
STANZA_FIELDS = ("Package", "Status", "Version", "Architecture", "Depends", "Pre-Depends",
                 "Provides", "Source", "Section", "Maintainer")
DSC_FIELDS = ("Source", "Version", "Homepage", "Binary")


def parse_stanzas(text, wanted):
    """Parses debian-style control paragraphs into dicts of single-line fields.

    Continuation lines are collected under _continuations rather than dropped: a dsc
    keeps its checksums as one, and silently losing a field is how a provenance
    manifest ends up with blanks in it.
    """
    stanzas, cur = [], {}
    for line in text.splitlines():
        if not line.strip():
            if cur:
                stanzas.append(cur)
                cur = {}
            continue
        if line[0] in " \t":
            cur.setdefault("_continuations", []).append(line.strip())
            continue
        if ":" not in line:
            continue
        key, _, value = line.partition(":")
        if key in wanted:
            cur[key] = value.strip()
    if cur:
        stanzas.append(cur)
    return stanzas


def is_installed(stanza):
    """`Status: install ok installed` - and only that.

    A dpkg status file can also hold paragraphs for packages that were removed but
    left their configuration (`deinstall ok config-files`) or that apt only knows
    about. Treating those as present inflates the manifest and invents dependency
    relations the shipped system does not have.
    """
    return stanza.get("Status", "").split()[-1:] == ["installed"]


def split_deps(field):
    """[[('name', ('>=', 'version')|None), ...], ...] - one entry per comma relation.

    The inner list is a relation's alternatives. This matters more than it looks:
    `a | b` is satisfied by either one, and a reader that flattened the two into
    independent requirements reports every unused alternative as a missing package.
    On a Debian base that is hundreds of false failures - fontconfig-config alone
    names six fonts packages of which one is installed.
    """
    relations = []
    for relation in [r for r in field.split(",") if r.strip()]:
        alternatives = []
        for alternative in relation.split("|"):
            alternative = alternative.strip()
            if not alternative:
                continue
            match = re.match(r"^([A-Za-z0-9._+-]+)(?::[A-Za-z0-9._+-]+)?\s*(?:\(([^)]*)\))?$",
                             alternative)
            if not match:
                # An unparseable relation is reported, not skipped: a dependency this
                # script cannot read is a dependency this script cannot verify.
                alternatives.append((alternative, None))
                continue
            name, constraint = match.group(1), match.group(2)
            pair = None
            if constraint:
                parts = constraint.split()
                if len(parts) == 2 and parts[0] in (">>", "<<", ">=", "<=", "=", "!=", ">"):
                    pair = (parts[0], parts[1])
            alternatives.append((name, pair))
        if alternatives:
            relations.append(alternatives)
    return relations


def render(name, constraint):
    """Writes one dependency alternative the way a control file does."""
    if constraint:
        return "%s (%s %s)" % (name, constraint[0], constraint[1])
    return name


class Comparator:
    """Asks dpkg itself to compare versions, in one batched call.

    Reimplementing Debian version ordering here would be a second answer to the
    same question, and the two would drift. Every comparison is queued, then
    resolved by one shell loop, so the cost is one process per comparison rather
    than one per script run, and the answer is the algorithm that is actually
    installed on the machine that will run the code.
    """

    def __init__(self):
        self.queue = []

    def ask(self, installed, constraint):
        if constraint is None:
            return True, None
        index = len(self.queue)
        self.queue.append((installed, constraint[0], constraint[1]))
        return None, index

    def resolve(self):
        if not self.queue:
            return []
        with tempfile.NamedTemporaryFile("w", suffix=".txt", delete=False) as handle:
            for installed, operator, wanted in self.queue:
                handle.write("%s %s %s\n" % (installed, operator, wanted))
            path = handle.name
        script = (
            'while read -r a op b; do '
            'if dpkg --compare-versions "$a" "$op" "$b"; then echo ok; else echo no; fi; '
            'done < "%s"' % path
        )
        result = subprocess.run(["/bin/sh", "-c", script], capture_output=True, text=True)
        os.unlink(path)
        lines = result.stdout.split()
        if len(lines) != len(self.queue):
            raise SystemExit("dpkg --compare-versions returned %d answers for %d comparisons"
                             % (len(lines), len(self.queue)))
        return [line == "ok" for line in lines]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--status", required=True)
    ap.add_argument("--mori-packages", required=True)
    ap.add_argument("--dsc-dir", required=True)
    ap.add_argument("--outdir", required=True)
    ap.add_argument("--repo-url", default="https://github.com/Morii-OS")
    args = ap.parse_args()

    os.makedirs(args.outdir, exist_ok=True)
    with open(args.status, encoding="utf-8", errors="replace") as handle:
        all_stanzas = parse_stanzas(handle.read(), STANZA_FIELDS)
    installed_stanzas = [s for s in all_stanzas if s.get("Package") and is_installed(s)]
    installed = {}
    provides = {}
    for stanza in installed_stanzas:
        name = stanza["Package"]
        arch = stanza.get("Architecture", "all")
        installed[name] = stanza.get("Version", "")
        installed["%s:%s" % (name, arch)] = stanza.get("Version", "")
        for alternatives in split_deps(stanza.get("Provides", "")):
            for provided, _ in alternatives:
                provides.setdefault(provided, []).append(name)

    # The archive index the image installed from: name+version is what makes a
    # package Mori-built rather than Debian's.
    mori = set()
    with open(args.mori_packages, encoding="utf-8", errors="replace") as handle:
        for stanza in parse_stanzas(handle.read(), ("Package", "Version", "Architecture",
                                                   "Source", "Maintainer")):
            name, version = stanza.get("Package"), stanza.get("Version")
            if name and version:
                mori.add((name.split(":")[0], version))

    manifest_path = os.path.join(args.outdir, "package-manifest.tsv")
    with open(manifest_path, "w", encoding="utf-8") as out:
        out.write("package\tversion\tarchitecture\tsource\tsection\tbuilt_by_mori\n")
        built = 0
        for stanza in sorted(installed_stanzas, key=lambda s: s["Package"]):
            name = stanza["Package"]
            version = stanza.get("Version", "")
            source = stanza.get("Source", name)
            if " " in source:
                source = source.split()[0]
            is_mori = (name, version) in mori
            built += 1 if is_mori else 0
            out.write("%s\t%s\t%s\t%s\t%s\t%s\n" % (
                name, version, stanza.get("Architecture", ""), source,
                stanza.get("Section", ""), "yes" if is_mori else "no"))
        manifest_built = built

    # ---- dependency closure -------------------------------------------------------
    #
    # split_deps drops an architecture qualifier, so a dependency on libssl3:amd64 is checked
    # against libssl3 - which is the same package on the single-arch image this ships on. Three
    # outcomes are failures or honest gaps, and they are kept apart:
    #
    #   MISSING          nothing of that name is installed and nothing provides it
    #   UNSATISFIED      it is installed, but not in a version the constraint allows
    #   VIRTUAL          a virtual package provides it and the dependency is versioned: the
    #                    status file records "Provides: name" without the version apt would
    #                    compare, so this cannot be settled from the image at all
    comparator = Comparator()
    rows = []
    for stanza in installed_stanzas:
        name = stanza["Package"]
        for relation in ("Pre-Depends", "Depends"):
            for alternatives in split_deps(stanza.get(relation, "")):
                text = " | ".join(render(*pair) for pair in alternatives)
                states = []
                for dep, constraint in alternatives:
                    have = installed.get(dep)
                    if have is not None and constraint:
                        _ok, index = comparator.ask(have, constraint)
                        states.append(("PENDING", dep, have, index))
                    elif have is not None:
                        states.append(("OK", dep, have, None))
                    elif dep in provides:
                        states.append(("VIRTUAL" if constraint else "OK", dep, "", None))
                    else:
                        states.append(("MISSING", dep, "", None))
                if any(s[0] == "OK" for s in states):
                    state, dep, have = "OK", states[0][1], states[0][2]
                    index = None
                else:
                    # The most informative alternative is the one to report: a package that is
                    # installed at the wrong version is a different problem from one that is
                    # absent, and saying "absent" because another alternative was absent too
                    # would describe the image wrongly.
                    for wanted in ("UNSATISFIED", "PENDING", "VIRTUAL", "MISSING"):
                        pick = next((s for s in states if s[0] == wanted), None)
                        if pick:
                            break
                    state, dep, have, index = pick[0], pick[1], pick[2], pick[3]
                rows.append((name, relation, text, dep, have, state, index))

    answers = comparator.resolve()
    final = []
    for name, relation, text, dep, have, state, index in rows:
        if state == "PENDING":
            state = "OK" if answers[index] else "UNSATISFIED"
        final.append((name, relation, text, dep, have, state))

    def cell(text):
        # A dependency relation contains pipes, and an unescaped one starts a new table
        # column: the report would describe the image wrongly in a way only visible if the
        # markdown is read as text.
        return str(text).replace("|", "\\|")

    failures = [r for r in final if r[5] in ("MISSING", "UNSATISFIED")]
    virtual = [r for r in final if r[5] == "VIRTUAL"]
    dep_path = os.path.join(args.outdir, "dependency-report.md")
    with open(dep_path, "w", encoding="utf-8") as out:
        out.write("# Dependency report\n\n")
        out.write("Source: the package database inside the image (%s), not the build log.\n\n"
                  % os.path.basename(args.status))
        out.write("- packages installed in the image: %d\n" % len(installed_stanzas))
        out.write("- Depends/Pre-Depends relations checked: %d\n" % len(final))
        out.write("- relations the shipped system does not satisfy: %d\n" % len(failures))
        out.write("- versioned dependencies met only by a virtual package, which the status\n"
                  "  file cannot settle: %d\n\n" % len(virtual))
        if failures:
            out.write("| package | relation | requires | installed | result |\n")
            out.write("| --- | --- | --- | --- | --- |\n")
            for name, relation, text, _dep, have, state in sorted(failures):
                out.write("| %s | %s | %s | %s | %s |\n"
                          % (name, relation, cell(text), have, state))
        else:
            # An empty database satisfies every dependency there is, and that is not a result.
            # A probe image with nothing installed would otherwise be reported as a clean
            # system, which is the failure mode this whole phase is about: a check that passes
            # because it had nothing to look at.
            vacuous = not installed_stanzas or not final
            if vacuous:
                out.write("NOT MEANINGFUL: the image records %d installed packages and %d relations,\n"
                          "so there was nothing to verify. A zero here is not a pass.\n"
                          % (len(installed_stanzas), len(final)))
            else:
                out.write("Every Depends and Pre-Depends relation of every installed package is\n")
                out.write("satisfied by a package present in the image, or by a virtual package one\n")
                out.write("of them provides.\n")
        if virtual:
            out.write("\n## Not verifiable from the image\n\n"
                      "`Provides:` in the dpkg status carries no version, so apt's own comparison\n"
                      "cannot be reproduced here. Each of these was resolved by apt at build time.\n\n")
            out.write("| package | relation | requires | provided by |\n"
                      "| --- | --- | --- | --- |\n")
            for name, relation, text, dep, _have, _state in sorted(virtual):
                out.write("| %s | %s | %s | %s |\n"
                          % (name, relation, cell(text), ", ".join(provides[dep])))
        out.write("\nVersion comparisons were resolved by `dpkg --compare-versions`, so the ordering\n")
        out.write("is Debian's own and not a reimplementation of it.\n")

    # ---- provenance ---------------------------------------------------------------
    prov_path = os.path.join(args.outdir, "source-provenance.tsv")
    sources = []
    for entry in sorted(os.listdir(args.dsc_dir)):
        if not entry.endswith(".dsc"):
            continue
        with open(os.path.join(args.dsc_dir, entry), encoding="utf-8", errors="replace") as handle:
            text = handle.read()
        # The header is the paragraph before the first blank line; everything after it is a
        # checksum list, and reading the whole file as one stanza would put those values in.
        header = text.split("\n\n", 1)[0]
        stanza = (parse_stanzas(header, DSC_FIELDS) or [{}])[0]
        # The dsc lists its checksums as continuation lines of one field, so they are read
        # from the raw text rather than from the parsed stanza. The orig tarball is the
        # upstream source this build actually used.
        match = re.search(r"^\s*[0-9a-f]{64} \d+ \S+\.orig\.tar", text, re.MULTILINE)
        sha256 = match.group(0).split()[0] if match else ""
        source = stanza.get("Source", "")
        version = stanza.get("Version", "")
        homepage = stanza.get("Homepage", "")
        commit = ""
        match = re.search(r"git\d+\.([0-9a-f]{7,40})", version)
        if match:
            commit = match.group(1)
        repo = homepage.rstrip("/").split("/")[-1] if homepage else ""
        binaries = sorted({b.strip() for b in stanza.get("Binary", "").split(",") if b.strip()})
        sources.append((source, version, repo, commit, sha256, ",".join(binaries)))

    with open(prov_path, "w", encoding="utf-8") as out:
        out.write("source\tversion\trepository\tcommit\torig_sha256\tbinary_packages\n")
        for row in sources:
            out.write("\t".join(row) + "\n")

    print("packages installed: %d" % len(installed_stanzas))
    print("packages built by Mori: %d" % manifest_built)
    print("dependency relations checked: %d" % len(final))
    print("unsatisfied relations: %d" % len(failures))
    print("virtual versioned relations (not verifiable here): %d" % len(virtual))
    print("source packages with provenance: %d" % len(sources))
    for path in (manifest_path, dep_path, prov_path):
        print("wrote %s" % path)
    return 1 if (failures or not installed_stanzas) else 0


if __name__ == "__main__":
    sys.exit(main())
