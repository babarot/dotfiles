#!/usr/bin/env python3
"""Keep a local copy of Rex's changelog and docs, and tell what changed in it.

usage: rex-news.py report [--since DATE|VERSION|ID] [--no-fetch]
       rex-news.py render CONTENT.json OUT.html
       rex-news.py seen COMMIT

The docs carry no dates, so what is new in them can only be told against an
earlier copy. The copy is a Git repository of its own, one commit per fetch that
changed something:

  docs/<path>.md      every page of the docs
  changelog/<id>.md   one file per release, such as mac-1.0.2
  updates.md          the titles and links of the Superlogical devlog

report fetches, then lists what changed since the ref `seen`, which the seen
command moves once the user has been told. --since lists the releases from a date
(2026-12-16) or after a version instead, and compares the docs with the last copy
from before it. The Mac app, the server and iOS are versioned separately, so a
version (1.0.1) counts for each platform from its own release of that version, and
an ID (server-1.0.1) names one release, whose time then counts for all.

render turns the content, written as JSON, into the page. The design is all here
and in template.html, so that a page looks the same whoever wrote its content;
what the JSON holds is in SKILL.md, and anything else in it is an error.

The copy is in ${REX_NEWS_DIR:-${XDG_STATE_HOME:-~/.local/state}/rex-news}.
"""
import argparse
import datetime
import html
import json
import os
import plistlib
import re
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET
from html.parser import HTMLParser
from pathlib import Path

SITE = "https://www.superlogical.com"
DOCS = SITE + "/rex/docs/"
SOURCES = {
    "changelog": SITE + "/rex/changelog",
    "docs": DOCS + "llms-full.txt",
    "updates": SITE + "/updates/rss.xml",
}
FIRST_DAYS = 14  # how far back the first report goes
SEEN = "refs/rex-news/seen"
STATE = Path(os.environ.get("XDG_STATE_HOME") or Path.home() / ".local/state")
ROOT = Path(os.environ.get("REX_NEWS_DIR") or STATE / "rex-news")


def die(message):
    sys.exit(f"rex-news: {message}")


def git(*args, check=True):
    # Signing and hooks are for real repositories, not for this copy
    p = subprocess.run(
        ["git", "-C", str(ROOT), "-c", "commit.gpgsign=false", "-c", "core.hooksPath=/dev/null",
         "-c", "core.quotePath=false", *args],
        capture_output=True, text=True)
    if check and p.returncode:
        die(f"git {args[0]}: {p.stderr.strip()}")
    return p.stdout.strip() if p.returncode == 0 else ""


class Changelog(HTMLParser):
    """The releases of the changelog page, which has no Markdown version."""

    def __init__(self):
        super().__init__()
        self.releases = {}
        self.cur = None
        self.depth = 0  # of <li> inside a release
        self.href = None

    def handle_starttag(self, tag, attrs):
        a = dict(attrs)
        if tag == "li" and "release" in (a.get("class") or "").split():
            self.cur = self.releases[a["id"]] = {"date": "", "text": ""}
            self.depth = 0
            return
        if self.cur is None:
            return
        if tag == "time":
            self.cur["date"] = a.get("datetime") or ""
        elif tag == "li":
            self.add("\n" + "  " * self.depth + "- ")
            self.depth += 1
        elif tag in ("h2", "h3", "h4"):
            self.add("\n\n" + "#" * (int(tag[1]) - 1) + " ")
        elif tag in ("p", "ul", "blockquote", "pre"):
            self.add("\n")
        elif tag == "a":
            self.href = a.get("href") or ""
        elif tag == "span":
            self.add(" ")
        self.mark(tag)

    def handle_endtag(self, tag):
        if self.cur is None:
            return
        self.mark(tag)
        if tag == "li":
            if self.depth == 0:
                self.cur = None
                return
            self.depth -= 1
        elif tag == "a":
            if self.href and not self.href.startswith("#"):
                url = SITE + self.href if self.href.startswith("/") else self.href
                self.add(f" <{url}>")
            self.href = None
        elif tag in ("h2", "h3", "h4", "p", "ul", "pre"):
            self.add("\n")

    def mark(self, tag):
        self.add({"strong": "**", "code": "`"}.get(tag, ""))

    def handle_data(self, data):
        if self.cur is not None:
            self.add(data)

    def add(self, text):
        self.cur["text"] += text


def safe(name):
    """A name from the site becomes a file name: keep it inside the copy."""
    if not re.fullmatch(r"[A-Za-z0-9][\w.+-]*(/[A-Za-z0-9][\w.+-]*)*", name):
        die(f"unexpected name: {name!r}")
    return name


def parse_changelog(page):
    parser = Changelog()
    parser.feed(page)
    files = {}
    for rid, r in parser.releases.items():
        _, _, text = r["text"].partition("\n\n# ")
        if not (r["date"] and text):
            die(f"cannot read release {rid}; has the changelog page changed?")
        text = re.sub(r"\n{3,}", "\n\n", re.sub(r"[ \t]+\n", "\n", text)).strip()
        files[f"changelog/{safe(rid)}.md"] = f"date: {r['date']}\n\n# {text}\n"
    return files


def parse_docs(text):
    heads = list(re.finditer(
        r"^---\ntitle: .*\n(?:[\w-]+: .*\n)*?canonical_url: (\S+)\n(?:[\w-]+: .*\n)*---\n", text, re.M))
    files = {}
    for head, following in zip(heads, [*heads[1:], None]):
        url = head[1]
        if not url.startswith(DOCS):
            die(f"unexpected docs address: {url}")
        body = text[head.start():following.start() if following else None]
        files[f"docs/{safe(url[len(DOCS):])}.md"] = body.rstrip() + "\n"
    return files


def parse_updates(xml):
    items = [f"- {i.findtext('pubDate')}: {i.findtext('title')} <{i.findtext('link')}>"
             for i in ET.fromstring(xml).iter("item")]
    return {"updates.md": "\n".join(items) + "\n"} if items else {}


def fetch():
    with tempfile.TemporaryDirectory() as tmp:
        # No --retry: with it, macOS's curl 8.14.1 exits with 0 on a 404
        curls = {n: subprocess.Popen(
            ["curl", "-fsSL", "--compressed", "--max-time", "60", "-o", f"{tmp}/{n}", url],
            stderr=subprocess.PIPE, text=True) for n, url in SOURCES.items()}
        errors = {n: p.communicate()[1].strip() or p.returncode for n, p in curls.items()}
        failed = [f"{SOURCES[n]}: {errors[n]}" for n, p in curls.items() if p.returncode]
        if failed:
            die("fetching failed: " + "; ".join(failed))
        raw = {n: Path(tmp, n).read_text(encoding="utf-8") for n in SOURCES}

    new = {"changelog": parse_changelog(raw["changelog"]), "docs": parse_docs(raw["docs"]),
           "updates.md": parse_updates(raw["updates"])}
    if not (ROOT / ".git").exists():
        ROOT.mkdir(parents=True, exist_ok=True)
        git("init", "-q", "-b", "main")
    # A page that parses to little or nothing means the site changed its shape,
    # not that Rex dropped its docs: stop before it is recorded as news.
    for top, files in new.items():
        had = len(git("ls-files", top).splitlines())
        if not files or len(files) < had / 2:
            die(f"{top}: got {len(files)}, had {had}; the site may have changed its shape")
    for old in git("ls-files", "docs").splitlines():
        if old not in new["docs"]:
            (ROOT / old).unlink(missing_ok=True)
    for files in new.values():
        for name, text in files.items():
            path = ROOT / name
            path.parent.mkdir(parents=True, exist_ok=True)
            path.write_text(text, encoding="utf-8")
    git("add", "-A")
    if git("status", "--porcelain"):
        git("commit", "-q", "-m", "Fetch")


def release(path):
    lines = (ROOT / path).read_text(encoding="utf-8").splitlines()
    return lines[0].removeprefix("date: "), lines[2].removeprefix("# ")


def changes(base, top):
    out = git("diff", "--name-status", "--no-renames", base, "HEAD", "--", top)
    return [line.split("\t", 1) for line in out.splitlines()]


def starts(since):
    """What --since means: the time to start after, by platform, and for the rest."""
    try:
        # A bare date sorts before every time on that day, which keeps the day
        return {}, str(datetime.date.fromisoformat(since))
    except ValueError:
        pass
    if (ROOT / "changelog" / f"{safe(since)}.md").exists():
        return {}, release(f"changelog/{since}.md")[0]
    found = {p.name.split("-")[0]: release(f"changelog/{p.name}")[0]
             for p in (ROOT / "changelog").glob(f"*-{since}.md") if p.stem.split("-", 1)[1] == since}
    if not found:
        die(f"--since {since}: neither a date (YYYY-MM-DD) nor a release in the changelog")
    return found, min(found.values())


def report(since):
    head = git("rev-parse", "HEAD")
    seen = git("rev-parse", "-q", "--verify", SEEN, check=False)
    print(f"copy: {ROOT}\nhead: {head}")
    for platform, here, stable, preview in versions():
        print(f"{platform}: here {here or 'unknown'}, stable {stable}, preview ahead of it {preview or 'none'}")

    base = seen
    if since:
        by_platform, rest = starts(since)
        first = min([rest, *by_platform.values()])
        base = git("rev-list", "-1", f"--before={first if 'T' in first else first + ' 00:00'}", "HEAD")
    elif not seen:
        by_platform, rest = {}, str(datetime.date.today() - datetime.timedelta(days=FIRST_DAYS))
        print("first report: nothing was marked as seen yet")
    if base:
        print(f"base: {base} (copied {git('log', '-1', '--format=%ci', base)})")

    if since or not seen:
        print(f"\n## Releases since {since or rest}")
        for platform, when in sorted(by_platform.items()):
            print(f"{platform}: after {when[:16]}")
        if by_platform:
            print(f"other platforms: after {rest[:16]}")
        paths = [("A", f"changelog/{p.name}") for p in (ROOT / "changelog").glob("*.md")]
        paths = [(s, p) for s, p in paths if release(p)[0] > by_platform.get(Path(p).name.split("-")[0], rest)]
    else:
        print("\n## Releases added (A) or edited (M) since base")
        paths = changes(base, "changelog")
    for status, path in sorted(paths, key=lambda x: release(x[1]), reverse=True):
        when, title = release(path)
        print(f"{status} {when[:16]} {title}  {path}")
    if not paths:
        print("none")

    print("\n## Docs added (A), edited (M) or removed (D) since base")
    if not base:
        print("unknown: there is no earlier copy to compare with; from now on there is")
    else:
        stat = {}
        for line in git("diff", "--numstat", "--no-renames", base, "HEAD", "--", "docs").splitlines():
            plus, minus, path = line.split("\t", 2)
            stat[path] = f"+{plus} -{minus}"
        for status, path in changes(base, "docs"):
            print(f"{status} {stat[path]}  {path}")
        if not stat:
            print("none")

    print("\n## Devlog")
    if base:
        diff = git("diff", "-U0", base, "HEAD", "--", "updates.md").splitlines()
        print("\n".join(l[1:] for l in diff if l.startswith("+- ")) or "none")
    else:
        print((ROOT / "updates.md").read_text(encoding="utf-8").strip())


PLATFORMS = {"mac": "Mac", "server": "Server", "ios": "iOS", "windows": "Windows"}


def versions():
    """By platform: what runs here, the latest stable, and a preview ahead of it."""
    here = {}
    try:
        with open("/Applications/Rex.app/Contents/Info.plist", "rb") as f:
            here["mac"] = plistlib.load(f)["CFBundleShortVersionString"]
    except (OSError, KeyError, plistlib.InvalidFileException):
        pass
    # The running server first: it can be older than the CLI until it restarts
    for args, pattern in ((["--autostart=false", "server", "status"], r"^version: (\S+)"), (["version"], r"^rex (\S+)")):
        try:
            out = subprocess.run(["rex", *args], capture_output=True, text=True, timeout=15).stdout
        except (OSError, subprocess.TimeoutExpired):
            continue
        found = re.search(pattern, out, re.M)
        if found:
            here["server"] = found[1]
            break
    rows = []
    for platform in ("mac", "server", "ios"):
        ids = sorted((release(f"changelog/{p.name}")[0], p.stem) for p in (ROOT / "changelog").glob(f"{platform}-*.md"))
        stable = [i for i in ids if "preview" not in i[1]]
        ahead = [i for i in ids if "preview" in i[1] and i > (stable or [("", "")])[-1]]
        rows.append((platform, here.get(platform), stable[-1][1] if stable else None, ahead[-1][1] if ahead else None))
    return rows


def number(rid):
    return rid.split("-", 1)[1]


class Content:
    """Checks the content and turns it into HTML."""

    def __init__(self, data):
        self.data = data

    def fields(self, where, value, required, optional=()):
        if not isinstance(value, dict):
            die(f"{where}: must be an object")
        missing = [k for k in required if not value.get(k)]
        unknown = [k for k in value if k not in (*required, *optional)]
        if missing or unknown:
            die(f"{where}: missing {missing or 'nothing'}, unknown {unknown or 'nothing'}")

    def text(self, where, value):
        if not isinstance(value, str) or not value.strip():
            die(f"{where}: must be a text")
        # `code` is the only markup; the page would show the rest as typed
        if re.search(r"\*\*|\]\(|</?[a-z]+>|\n", re.sub(r"`[^`]*`", "", value)):
            die(f"{where}: only `code` can be marked up, on one line: {value!r}")
        return re.sub(r"`([^`]+)`", r"<code>\1</code>", html.escape(value))

    def texts(self, where, value):
        if not isinstance(value, list):
            die(f"{where}: must be a list")
        items = "".join(f"<li>{self.text(where, v)}</li>" for v in value)
        return f"<ul>{items}</ul>" if items else ""

    def docs_link(self, where, page):
        path = ROOT / "docs" / f"{safe(str(page))}.md"
        if not path.exists():
            die(f"{where}: no docs page {page}")
        title = re.search(r'^title: "?(.*?)"?$', path.read_text(encoding="utf-8"), re.M)[1]
        return f'<a href="{DOCS}{page}">{html.escape(title)}</a>'

    def item(self, i, item):
        where = f"items[{i}]"
        self.fields(where, item, ["title", "status", "sources", "what"], ["points", "code", "note", "docs"])
        for k in ("sources", "docs"):
            if not isinstance(item.get(k, []), list):
                die(f"{where}.{k}: must be a list")
        for rid in item["sources"]:
            if not (ROOT / "changelog" / f"{safe(str(rid))}.md").exists():
                die(f"{where}.sources: no release {rid}")
        stable = any("preview" not in rid for rid in item["sources"])
        if item["status"] not in ("stable", "preview"):
            die(f"{where}.status: must be stable or preview")
        if item["status"] == "stable" and not stable:
            die(f"{where}: status is stable, but every source is a preview")

        links, last = [], None
        for rid in item["sources"]:
            platform = rid.split("-")[0]
            base, _, preview = number(rid).partition("-preview.")
            # The name once, then only what differs: Server 1.1.0-preview.1, preview.2
            name = number(rid) if last and last[0] == platform else f"{PLATFORMS[platform]} {number(rid)}"
            if preview and last == (platform, base):
                name = f"preview.{preview}"
            last = (platform, base)
            links.append(f'<a href="{SITE}/rex/changelog#{rid}">{name}</a>')
        links += [self.docs_link(f"{where}.docs", p) for p in item.get("docs", [])]
        body = f"<p>{self.text(where + '.what', item['what'])}</p>" + self.texts(where + ".points", item.get("points", []))
        if item.get("code"):
            body += f"<pre><code>{html.escape(str(item['code']))}</code></pre>"
        if item.get("note"):
            body += f"<p>{self.text(where + '.note', item['note'])}</p>"
        platforms = " ".join(dict.fromkeys(rid.split("-")[0] for rid in item["sources"]))
        badge = {"stable": "正式版", "preview": "preview"}[item["status"]]
        return (f'<section data-platforms="{platforms}"><h2>{self.text(where + ".title", item["title"])}</h2>'
                f'<p class="meta"><span class="badge {item["status"]}">{badge}</span>{"".join(links)}</p>'
                f'<div class="body">{body}</div></section>'), platforms.split()

    def render(self):
        d = self.data
        self.fields("content", d, ["title", "lead", "items"], ["setup", "docs", "docs_note", "rest"])
        if not isinstance(d["items"], list):
            die("items: must be a list")
        rows = "".join(
            f"<tr><th>{PLATFORMS[p]}</th><td>{html.escape(here or '未確認')}</td>"
            + "".join(f'<td><a href="{SITE}/rex/changelog#{i}">{number(i)}</a></td>' if i else "<td>–</td>" for i in (stable, preview))
            + "</tr>" for p, here, stable, preview in versions())
        items = [self.item(i, item) for i, item in enumerate(d["items"])]
        used = [p for p in PLATFORMS if any(p in ps for _, ps in items)]
        pills = "".join(f'<button type="button" data-filter="{p}" aria-pressed="{str(not p).lower()}">{n}</button>'
                        for p, n in [("", "すべて"), *((p, PLATFORMS[p]) for p in used)]) if len(used) > 1 else ""

        docs = f"<p>{self.text('docs_note', d['docs_note'])}</p>" if d.get("docs_note") else ""
        pages = ""
        for i, page in enumerate(d.get("docs", [])):
            self.fields(f"docs[{i}]", page, ["page", "what"])
            pages += f"<li>{self.docs_link(f'docs[{i}]', page['page'])}: {self.text(f'docs[{i}].what', page['what'])}</li>"
        docs += f"<ul>{pages}</ul>" if pages else ""
        tail = [("あなたの設定への影響", self.texts("setup", d.get("setup", []))), ("docs の更新", docs),
                ("そのほか", self.texts("rest", d.get("rest", [])))]
        parts = {
            "title": self.text("title", d["title"]), "lead": self.text("lead", d["lead"]), "versions": rows,
            "filter": f'<div class="filter">{pills}</div>' if pills else "",
            "items": "\n".join(h for h, _ in items),
            "tail": "\n".join(f'<section><h2>{h}</h2><div class="body">{b}</div></section>' for h, b in tail if b),
        }
        template = Path(__file__).with_name("template.html").read_text(encoding="utf-8")
        # In one pass, so that a {{name}} inside the content stays as typed
        return re.sub(r"\{\{(\w+)\}\}", lambda m: parts[m[1]], template)


def render(source, out):
    if not (ROOT / ".git").exists():
        die("there is no copy yet; run report first")
    try:
        data = json.loads(Path(source).read_text(encoding="utf-8"))
    except (OSError, ValueError) as e:
        die(f"{source}: {e}")
    page = Content(data).render()
    Path(out).parent.mkdir(parents=True, exist_ok=True)
    Path(out).write_text(page, encoding="utf-8")
    print(f"page: {Path(out).resolve()}")


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="command", required=True)
    p = sub.add_parser("report")
    p.add_argument("--since", metavar="DATE|VERSION|ID")
    p.add_argument("--no-fetch", action="store_true", help="report on the copy as it is")
    p = sub.add_parser("render")
    p.add_argument("content")
    p.add_argument("out")
    p = sub.add_parser("seen")
    p.add_argument("commit")
    args = ap.parse_args()

    if args.command == "render":
        render(args.content, args.out)
        return
    if args.command == "seen":
        # The commit that was reported, not HEAD: another session may have
        # fetched since, and what it brought has not been told yet.
        commit = git("rev-parse", "-q", "--verify", f"{args.commit}^{{commit}}", check=False)
        if not commit:
            die("seen needs the commit the report printed as head")
        git("update-ref", SEEN, commit)
        print(f"seen: {commit}")
        return
    if not args.no_fetch:
        fetch()
    elif not (ROOT / ".git").exists():
        die("there is no copy yet; run without --no-fetch")
    report(args.since)


if __name__ == "__main__":
    main()
