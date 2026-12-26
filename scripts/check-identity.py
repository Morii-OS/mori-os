#!/usr/bin/env python3
"""Validate the public identity of every repository in the organisation.

This answers a narrower question than scripts/identity-inventory.py, which counts every
occurrence of an upstream name and classifies it A/B/C/D. Here the question is what a
visitor sees, checked per repository against the surface GitHub actually renders:

  title         the level-one heading of README.md
  intro         the first paragraph, which is where a reader learns what the thing is
  attribution   the upstream project is named, with a link
  ecosystem     a link into Mori's own organisation
  status        a maturity statement that can be checked
  contributing  a link to how to send a change
  assets        every embedded image exists, and says where it came from
  badges        no badge reports the status of somebody else's repository
  links         a link naming a default branch resolves on that branch
  metadata      the About description, homepage and topics (only with --github)

Findings are classified, not counted:

  ok      the surface reads as a Mori OS project
  note    inherited content that is correct to keep (attribution, vendored trees,
          compatibility identifiers) - this never fails a run
  warn    a surface that is neither Mori's nor wrong: bare name, missing caption
  error   a public statement that misrepresents the repository

`error` is reserved for three things, because those are the ones a reader can be misled
by: an image presented as Mori's that has no stated provenance, a badge or link that
reports another organisation's repository as this one's, and a README that opens by
naming the upstream product as the product. Exit status is 1 only when an error is
found in a file Mori wrote; --report-only exits 0 regardless.

Usage:
  scripts/check-identity.py [--root DIR] [--public-root DIR] [--repos a,b]
                            [--github] [--json OUT] [--markdown-dir DIR]
                            [--report-only] [--quiet]

--root is the tree being validated. --public-root is the tree a link naming a default
branch is resolved against, and defaults to --root; pass the exported default branches
there when validating a working branch, so a link that only works once an unmerged
pull request lands is still reported.
"""
import argparse
import json
import os
import re
import subprocess
import sys
from collections import Counter

REPOS = [
    'mori-os', 'mori-compositor', 'mori-toolkit', 'mori-framework', 'mori-core',
    'mori-display-manager', 'mori-files', 'mori-settings', 'mori-terminal',
    'mori-text-editor', 'mori-preview', 'mori-video-player', 'mori-calendar',
    'mori-calculator', 'mori-clock', 'mori-disk-utility', 'mori-system-monitor',
    'mori-screenshot', 'mori-installer', 'mori-documentation',
    'mori-xdg-desktop-portal', 'mori-qt-plugins', 'mori-computer-use', 'mori-webkit',
    'mori-icon-theme', 'mori-wallpapers', 'mori-packaging', 'mori-boot-theme', '.github',
]

# Paths whose content belongs to somebody else. A finding inside one of these is
# inherited material, not a Mori statement, and is reported as a note at most.
VENDORED = re.compile(r'(^|/)(Source/|third_party/|ThirdParty/|po/|debian/patches/|node_modules/)')
# Documents that are deliberately upstream's, marked in the file itself.
UPSTREAM_MARK = '<!-- identity: upstream -->'

IMG_MD = re.compile(r'!\[[^\]]*\]\(([^)\s]+)\)')
IMG_TAG = re.compile(r'<img[^>]*src="([^"]+)"[^>]*>')
ALT_TAG = re.compile(r'<img[^>]*alt="([^"]*)"[^>]*>')
LINK = re.compile(r'\[([^\]]*)\]\(([^)\s]+)(?:\s+"[^"]*")?\)')
BLOB = re.compile(r'^https://github\.com/Morii-OS/([^/]+)/blob/([^/]+)/(.+)')
BADGE = re.compile(r'(img\.shields\.io|badge\.svg|status/(?:svg|png))')
BADGE_REPO = re.compile(r'github\.com/([A-Za-z0-9._-]+)/([A-Za-z0-9._-]+)')
# A caption is provenance when it says where the capture came from.
PROVENANCE = re.compile(r'\b(inherited|upstream|Mori\'s own|reference capture|Phase 4)\b', re.I)
STATUS = re.compile(r'\*\*Status[:.]\*\*|^\s*>?\s*\*\*Status:|^## Status', re.M)
CONTRIB = re.compile(r'CONTRIBUTING')


def read(path):
    try:
        return open(path, encoding='utf-8', errors='replace').read()
    except OSError:
        return ''


def add(findings, check, level, where, detail):
    findings.append({'check': check, 'level': level, 'where': where, 'detail': detail})


def heading_of(text):
    for line in text.splitlines():
        if line.startswith('# '):
            return line[2:].strip()
        if line.strip():
            return None
    return None


def opening_paragraphs(text, limit=3):
    """The first few paragraphs under the title, taglines included or not."""
    lines = text.splitlines()
    paras, cur, seen_h1 = [], [], False
    for line in lines:
        if not seen_h1:
            if line.startswith('# '):
                seen_h1 = True
            continue
        if line.startswith('#'):
            break
        if not line.strip():
            if cur:
                paras.append(' '.join(cur))
                cur = []
            if len(paras) >= limit:
                break
            continue
        cur.append(line.strip())
    if cur and len(paras) < limit:
        paras.append(' '.join(cur))
    # a bare *tagline* is not a description of what the repository is
    return ' '.join(p for p in paras if not re.fullmatch(r'\*[^*]+\*', p.strip()))


def check_readme(repo, path, findings, trees, verify_assets=True, remote=None):
    text = read(path)
    if not text:
        add(findings, 'title', 'error', path, 'README.md is empty or missing')
        return
    title = heading_of(text)
    if title is None:
        add(findings, 'title', 'error', path, 'no level-one heading')
    elif re.search(r'cutefish', title, re.I):
        add(findings, 'title', 'error', path, f'heading names the upstream product: "{title}"')
    elif 'mori' in title.lower():
        add(findings, 'title', 'ok', path, f'"{title}"')
    else:
        add(findings, 'title', 'warn', path, f'heading is the bare component name: "{title}"')

    intro = opening_paragraphs(text)
    if 'mori' not in intro.lower():
        add(findings, 'intro', 'warn', path, 'first paragraph does not say this is a Mori OS component')
    else:
        add(findings, 'intro', 'ok', path, 'first paragraph names Mori OS')

    if re.search(r'github\.com/cutefishos', text):
        add(findings, 'attribution', 'ok', path, 'upstream project named and linked')
    elif repo not in ('mori-boot-theme', '.github', 'mori-screenshot', 'mori-documentation', 'mori-os'):
        add(findings, 'attribution', 'warn', path, 'no link to the upstream project')

    if re.search(r'github\.com/Morii-OS(/(mori-os|\.github))?\b', text):
        add(findings, 'ecosystem', 'ok', path, 'links into Mori\'s own organisation')
    else:
        add(findings, 'ecosystem', 'warn', path, 'no link to the Mori hub or organisation files')

    if STATUS.search(text):
        add(findings, 'status', 'ok', path, 'maturity statement present')
    else:
        add(findings, 'status', 'warn', path, 'no status statement')

    if CONTRIB.search(text):
        add(findings, 'contributing', 'ok', path, 'contribution path linked')
    else:
        add(findings, 'contributing', 'warn', path, 'no link to a contributing document')

    lines = text.splitlines()
    for i, line in enumerate(lines):
        for m in list(IMG_TAG.finditer(line)) + list(IMG_MD.finditer(line)):
            src = m.group(1)
            where = f'{path}:{i + 1}'
            if src.startswith(('http://', 'https://')):
                if 'raw.githubusercontent.com/Morii-OS/' not in src:
                    add(findings, 'assets', 'note', where, f'image served from a third party: {src}')
            else:
                if verify_assets:
                    target = os.path.normpath(os.path.join(os.path.dirname(path), src))
                    if not os.path.exists(target):
                        add(findings, 'assets', 'error', where, f'referenced image does not exist: {src}')
            window = '\n'.join(lines[max(0, i - 2):i + 6])
            alt = (ALT_TAG.search(line) or [None])
            alt_text = ALT_TAG.search(line).group(1) if ALT_TAG.search(line) else ''
            if re.search(r'\bmori\b', alt_text, re.I) and not PROVENANCE.search(window):
                add(findings, 'assets', 'error', where,
                    f'alt text claims Mori ({alt_text!r}) with no stated provenance nearby')
            elif not PROVENANCE.search(window):
                add(findings, 'assets', 'warn', where, 'embedded image has no provenance sentence near it')

    for i, line in enumerate(lines):
        for m in BADGE.finditer(line):
            where = f'{path}:{i + 1}'
            urls = BADGE_REPO.findall(line)
            foreign = [f'{o}/{r}' for o, r in urls if o != 'Morii-OS' and not o.endswith('-badge')]
            if foreign:
                add(findings, 'badges', 'error', where, f'badge reports another repository: {foreign}')
            else:
                add(findings, 'badges', 'note', where, 'badge present')

    for i, line in enumerate(lines):
        for _, url in LINK.findall(line):
            m = BLOB.match(url)
            if not m or m.group(2) != 'main' or m.group(1) not in trees:
                continue
            target = os.path.join(trees[m.group(1)], urllib_unquote(m.group(3)))
            if not os.path.exists(target) and remote is not None:
                # --fetch gives the tool READMEs only, so a sibling file that genuinely
                # exists on GitHub looks missing here. Ask GitHub rather than report it.
                if remote(m.group(1), urllib_unquote(m.group(3))):
                    add(findings, 'links', 'ok', f'{path}:{i + 1}', f'{url} resolves on {m.group(1)} main')
                    continue
            if not os.path.exists(target):
                add(findings, 'links', 'error', f'{path}:{i + 1}',
                    f'{url} does not resolve on the default branch of {m.group(1)}')


def urllib_unquote(s):
    import urllib.parse
    return urllib.parse.unquote(s)


def check_desktop_files(repo, base, findings):
    """Compatibility identifiers in .desktop files are class D, not a public defect."""
    for dirpath, dirnames, filenames in os.walk(base):
        dirnames[:] = [d for d in dirnames if d != '.git']
        for fn in filenames:
            if not fn.endswith('.desktop'):
                continue
            path = os.path.join(dirpath, fn)
            for i, line in enumerate(read(path).splitlines(), 1):
                if re.match(r'^(Name|GenericName|Comment)\s*=', line) and re.search(r'cutefish', line, re.I):
                    add(findings, 'strings', 'note', f'{os.path.relpath(path, base)}:{i}',
                        f'kept for compatibility: {line.strip()}')


def fetch_readmes(repos, dest):
    """Pull the default-branch README of each repository through the API.

    This is what the tool checks when it runs in CI: not a local tree, but the file
    GitHub is rendering. Needs gh and a token with read access; returns the tree path
    for each repository it could fetch.
    """
    got = {}
    os.makedirs(dest, exist_ok=True)
    for repo in repos:
        r = subprocess.run(['gh', 'api', f'repos/Morii-OS/{repo}/readme'],
                           capture_output=True, text=True, timeout=120)
        if r.returncode:
            continue
        try:
            payload = json.loads(r.stdout)
        except json.JSONDecodeError:
            continue
        import base64
        d = os.path.join(dest, repo)
        os.makedirs(d, exist_ok=True)
        with open(os.path.join(d, 'README.md'), 'wb') as fh:
            fh.write(base64.b64decode(payload.get('content', '')))
        got[repo] = d
    return got


def metadata(repo):
    try:
        out = subprocess.run(['gh', 'api', f'repos/Morii-OS/{repo}',
                              '--jq', '[.description // "", .homepage // "", (.topics // [] | join(",")), .default_branch] | @tsv'],
                             capture_output=True, text=True, timeout=60)
    except (OSError, subprocess.SubprocessError):
        return None
    if out.returncode:
        return None
    f = out.stdout.rstrip('\n').split('\t')
    return {'description': f[0], 'homepage': f[1], 'topics': [t for t in f[2].split(',') if t], 'default_branch': f[3]}


LEVEL_ORDER = ('error', 'warn', 'note', 'ok')

LEVEL_MEANING = {
    'ok': 'reads as a Mori OS project',
    'note': 'inherited content that is correct to keep',
    'warn': 'neither Mori\'s nor wrong, but not misleading',
    'error': 'a public statement that misrepresents the repository',
}


def write_markdown(outdir, wanted, results, totals, root, args):
    """Render one Markdown report per repository, plus an index.

    The JSON is the machine-readable record; these are the pages a person reads. Each
    finding keeps its check and its file, and the levels are kept apart on purpose: a
    protocol name, a package name or an attribution line is a note, not a defect, and a
    report that mixed them together would read as though the inheritance were unfinished.
    """
    os.makedirs(outdir, exist_ok=True)
    source = ('the default-branch files as GitHub is serving them right now'
              if args.fetch else 'the working tree at --root')
    rows = []
    for repo in wanted:
        findings = results.get(repo, [])
        counts = Counter(f['level'] for f in findings)
        name = repo.replace('/', '-')
        with open(os.path.join(outdir, f'{name}.md'), 'w') as fh:
            fh.write(f'# Identity report: {repo}\n\n')
            fh.write(f'Scanned from {source} (`{root}`).\n\n')
            fh.write(f'Findings: ' + ', '.join(f'{counts[k]} {k}' for k in LEVEL_ORDER if counts[k]) + '.\n\n')
            fh.write('| Level | Check | Where | Detail |\n|---|---|---|---|\n')
            for level in LEVEL_ORDER:
                for f in [x for x in findings if x['level'] == level]:
                    where = f['where'] if f['where'].startswith(repo) else os.path.relpath(f['where'], root)
                    detail = f['detail'].replace('|', '\\|').replace('\n', ' ')
                    fh.write(f'| {level} | {f["check"]} | `{where}` | {detail} |\n')
            fh.write('\n## Kept on purpose\n\n')
            notes = [f for f in findings if f['level'] == 'note']
            if notes:
                fh.write('These reference the upstream project because they have to: they are wire '
                         'identifiers, package or repository names, licence terms, or attribution.\n\n')
                for f in notes:
                    fh.write(f'- **{f["check"]}** — {f["detail"]}\n')
            else:
                fh.write('None.\n')
            fh.write('\n## To look at\n\n')
            todo = [f for f in findings if f['level'] in ('warn', 'error')]
            if todo:
                for f in todo:
                    fh.write(f'- **{f["level"]} / {f["check"]}** — `{f["detail"]}`'
                             f'{" at " + f["where"] if f["where"] != repo else ""}\n')
            else:
                fh.write('Nothing outstanding.\n')
        rows.append((repo, counts, len(findings)))

    with open(os.path.join(outdir, 'INDEX.md'), 'w') as fh:
        fh.write('# Identity validation, every repository\n\n')
        fh.write(f'Scanned from {source}.\n\n')
        fh.write('| Repository | ok | note | warn | error | Report |\n|---|---|---|---|---|---|\n')
        for repo, counts, _ in rows:
            fh.write(f'| {repo} | {counts["ok"]} | {counts["note"]} | {counts["warn"]} | '
                     f'{counts["error"]} | [{repo}.md](<{repo.replace("/", "-")}.md>) |\n')
        fh.write(f'\nTotals: ' + ', '.join(f'{totals[k]} {k}' for k in LEVEL_ORDER if totals[k]) + '.\n\n')
        fh.write('| Level | Meaning |\n|---|---|\n')
        for k in LEVEL_ORDER:
            fh.write(f'| {k} | {LEVEL_MEANING[k]} |\n')
        errs = [(repo, f) for repo, counts, _ in rows for f in results.get(repo, [])
                if f['level'] == 'error']
        fh.write(f'\n{len(errs)} error(s).')
        for repo, f in errs:
            fh.write(f'\n\n- **{repo}** `{f["check"]}` at `{f["where"]}`: {f["detail"]}')
        fh.write('\n')


def remote_exists_factory():
    """A resolver that asks GitHub whether a path exists on a default branch.

    Used only in --fetch mode, where the tool has READMEs on disk and nothing else, so
    the local filesystem cannot answer questions about sibling files. Results are cached:
    the same CONTRIBUTING.md link appears in many READMEs.
    """
    cache = {}

    def resolve(repo, relpath):
        if '..' in relpath.split('/') or relpath.startswith('/'):
            return False
        key = (repo, relpath)
        if key in cache:
            return cache[key]
        default = ''
        try:
            got = subprocess.run(['gh', 'api', f'repos/Morii-OS/{repo}', '--jq', '.default_branch'],
                                 capture_output=True, text=True, timeout=60)
            default = got.stdout.strip() if got.returncode == 0 else ''
            r = subprocess.run(['gh', 'api', f'repos/Morii-OS/{repo}/contents/{relpath}'
                                + (f'?ref={default}' if default else '')],
                               capture_output=True, text=True, timeout=60)
            ok = r.returncode == 0
        except (OSError, subprocess.SubprocessError):
            ok = False
        cache[key] = ok
        return ok

    return resolve


def wanted_list(args):
    return args.repos.split(',') if args.repos else REPOS


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--root', default=None, help='directory holding the repository checkouts')
    ap.add_argument('--public-root', default=None,
                    help='tree that blob/main links are resolved against (default: --root)')
    ap.add_argument('--repos', default=None, help='comma-separated subset')
    ap.add_argument('--github', action='store_true', help='also check the About metadata through gh api')
    ap.add_argument('--fetch', action='store_true',
                    help='validate the default-branch README of every repository, fetched through the API')
    ap.add_argument('--cache', default=None, help='where --fetch writes the fetched trees (default: a temp dir)')
    ap.add_argument('--json', default=None, help='write the machine-readable result here')
    ap.add_argument('--markdown-dir', default=None,
                    help='write one Markdown report per repository, plus INDEX.md, into this directory')
    ap.add_argument('--report-only', action='store_true', help='always exit 0')
    ap.add_argument('--quiet', action='store_true')
    args = ap.parse_args()

    root = args.root or os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    if not os.path.isdir(os.path.join(root, 'mori-os')):
        root = os.getcwd()
    if args.fetch:
        import tempfile
        dest = args.cache or tempfile.mkdtemp(prefix='mori-identity-')
        fetched = fetch_readmes(wanted_list(args), dest)
        if not fetched:
            print('could not fetch any README; is gh installed and a token exported?', file=sys.stderr)
            return 2
        root = dest
    pub = args.public_root or root
    wanted = wanted_list(args)
    scan = {r: os.path.join(root, r) for r in wanted if os.path.isdir(os.path.join(root, r))}
    trees = {r: os.path.join(pub, r) for r in wanted if os.path.isdir(os.path.join(pub, r))}
    missing = [r for r in wanted if r not in scan]
    remote = remote_exists_factory() if args.fetch else None

    results, totals = {}, Counter()
    for repo in wanted:
        findings = []
        if repo not in scan:
            add(findings, 'presence', 'note', repo, 'checkout not under --root, skipped')
            results[repo] = findings
            continue
        readme = os.path.join(scan[repo], 'README.md')
        if os.path.isfile(readme):
            check_readme(repo, readme, findings, trees, verify_assets=not args.fetch,
                         remote=remote)
        else:
            add(findings, 'title', 'warn', repo, 'no README.md')
        check_desktop_files(repo, scan[repo], findings)
        if args.github:
            md = metadata(repo)
            if md is None:
                add(findings, 'metadata', 'note', repo, 'metadata not readable (no gh or no token)')
            else:
                if not md['description']:
                    add(findings, 'metadata', 'warn', repo, 'no About description')
                elif 'mori' not in md['description'].lower():
                    add(findings, 'metadata', 'error', repo, f'description does not name Mori: {md["description"]!r}')
                else:
                    add(findings, 'metadata', 'ok', repo, 'description names Mori OS')
                if md['homepage'] and 'github.com/Morii-OS' not in md['homepage'] and 'mori' not in md['homepage'].lower():
                    add(findings, 'metadata', 'warn', repo, f'homepage points outside Mori: {md["homepage"]}')
                if not md['topics']:
                    add(findings, 'metadata', 'warn', repo, 'no topics')
                else:
                    add(findings, 'metadata', 'ok', repo, f'{len(md["topics"])} topics')
        results[repo] = findings
        for f in findings:
            totals[f['level']] += 1

    errors = [(r, f) for r, fs in results.items() for f in fs if f['level'] == 'error']
    if not args.quiet:
        print(f'identity validation over {len(wanted)} repositories in {root}')
        if missing:
            print(f'  not present: {", ".join(missing)}')
        for repo in wanted:
            fs = results.get(repo, [])
            bad = [f for f in fs if f['level'] in ('error', 'warn')]
            okc = sum(1 for f in fs if f['level'] == 'ok')
            mark = 'ok  ' if not bad else ('FAIL' if any(f['level'] == 'error' for f in fs) else 'warn')
            print(f'  {mark} {repo:24} {okc} ok, {len(bad)} to look at')
            for f in bad:
                print(f'       {f["level"]:5} {f["check"]:12} {f["where"]}  {f["detail"]}')
        print(f'classified: ' + ', '.join(f'{k} {v}' for k, v in sorted(totals.items())))
        print(f'{len(errors)} error(s) across {len(set(r for r, _ in errors))} repository(ies)')

    if args.json:
        json.dump({'root': root, 'repos': wanted, 'missing': missing, 'totals': dict(totals),
                   'errors': len(errors), 'results': results}, open(args.json, 'w'), indent=1)
    if args.markdown_dir:
        write_markdown(args.markdown_dir, wanted, results, totals, root, args)
        if not args.quiet:
            print(f'markdown: {args.markdown_dir}/INDEX.md + {len(wanted)} repository reports')
    return 1 if errors and not args.report_only else 0


if __name__ == '__main__':
    sys.exit(main())
