#!/usr/bin/env python3
"""Save the icons of draw.io libraries as image files Typst can use.

Each library becomes one folder of SVG/PNG files inside DEST, and DEST gets an
`index.typ` listing every icon in it (runs add to what is already there):

    #import "icons/index.typ" as ext
    #logical.host((0, 0), "vnet-hub", icon: ext.icon("networking/Virtual-Networks"))

Sources:
  diagrams-net:<set>   a set from https://icons.diagrams.net, e.g. diagrams-net:kubernetes
  diagrams-net:all     every set on icons.diagrams.net (large: tens of thousands of icons)
  github:<owner>/<repo>/<path>   every .xml library in a GitHub folder
  aws:<zip>            the AWS Architecture Icons package (a file or URL of its
                       zip, from https://aws.amazon.com/architecture/icons/)
  a local file or an http(s) URL of a library .xml

`--list [filter]` prints the sets on icons.diagrams.net instead of importing.

Requests are paced and retried, and icons.diagrams.net sets that are already
in DEST are skipped (unless --force), so an interrupted run can just be rerun.

Every icon keeps its original license. The license of each icons.diagrams.net
set is saved next to its icons and summed up in DEST/LICENSES.md: check it
before you publish anything that contains the icons.
"""

import argparse
import base64
import concurrent.futures
import html
import io
import json
import re
import sys
import threading
import time
import urllib.error
import urllib.parse
import urllib.request
import zipfile
import zlib
from pathlib import Path

USER_AGENT = "server-diagram-icon-import"
SITE = "https://icons.diagrams.net"
IMAGE_EXT = {"svg+xml": "svg", "png": "png", "jpeg": "jpg", "jpg": "jpg", "gif": "gif"}


_pace_lock = threading.Lock()
_next_request = 0.0
MIN_INTERVAL = 0.15  # seconds between requests, across all threads (~6-7 per second)


def _pace() -> None:
    global _next_request
    with _pace_lock:
        now = time.monotonic()
        wait = _next_request - now
        _next_request = max(now, _next_request) + MIN_INTERVAL
    if wait > 0:
        time.sleep(wait)


def fetch(url: str, tries: int = 7) -> bytes:
    """GET with pacing, and retries with backoff on rate limits and network errors."""
    parts = urllib.parse.urlsplit(url)
    url = parts._replace(path=urllib.parse.quote(urllib.parse.unquote(parts.path))).geturl()
    req = urllib.request.Request(url, headers={"User-Agent": USER_AGENT})
    for attempt in range(tries):
        _pace()
        try:
            with urllib.request.urlopen(req, timeout=60) as resp:
                return resp.read()
        except urllib.error.HTTPError as exc:
            if exc.code not in (429, 500, 502, 503, 504) or attempt == tries - 1:
                raise
            retry_after = exc.headers.get("Retry-After", "")
            delay = float(retry_after) if retry_after.isdigit() else 2 ** (attempt + 1)
        except (urllib.error.URLError, TimeoutError, ConnectionError, OSError):
            if attempt == tries - 1:
                raise
            delay = 2 ** (attempt + 1)
        time.sleep(min(delay, 120))
    raise RuntimeError("unreachable")


def clean(name: str) -> str:
    name = re.sub(r"^\d+\s+", "", name)  # "024 networking" -> "networking"
    name = re.sub(r"^\d+-icon-service-", "", name)  # "00056-icon-service-CDN" -> "CDN"
    name = name.replace(" + ", " and ")
    name = re.sub(r"[^\w.+-]+", "-", name.strip()).strip("-.")
    return name or "icon"


# ---------- icons.diagrams.net ----------


def site_sets() -> list[dict]:
    page = fetch(SITE + "/").decode("utf-8")
    sets = []
    for slug, title, count in re.findall(
        r'href="/sets/([^"]+)">([^<]+)</a>\s*<span class="n">(\d+)</span>', page
    ):
        sets.append({"slug": slug, "title": html.unescape(title), "count": int(count)})
    return sets


def site_set(slug: str) -> dict:
    page = fetch(f"{SITE}/sets/{urllib.parse.quote(slug)}").decode("utf-8")
    lib = re.search(r'href="(https://icons\.diagrams\.net/libs/[^"]+library\.xml)"', page)
    if not lib:
        raise ValueError(f"no library.xml on the page of set {slug!r}")
    license_ = re.search(r"License:\s*<b>([^<]*)</b>", page)
    author = re.search(r'By\s*(?:<a href="([^"]*)"[^>]*>)?([^<]*)', page)
    title = re.search(r"<title>(.*?)(?: icons)? - draw.io", page)
    return {
        "slug": slug,
        "title": html.unescape(title.group(1)).strip() if title else slug,
        "library": html.unescape(lib.group(1)),
        "license": html.unescape(license_.group(1)).strip() if license_ else "unknown",
        "author": html.unescape(author.group(2)).strip() if author else "unknown",
        "source": html.unescape(author.group(1) or "") if author else "",
        "page": f"{SITE}/sets/{slug}",
    }


# ---------- sources ----------


def expand_sources(sources: list[str], done=lambda folder: False):
    """Yield libraries as dicts with at least `folder` and `location`, one at a
    time, so a long import starts writing at once. `done(folder)` skips sets
    that are already imported without fetching their page."""
    for src in sources:
        if src.startswith("diagrams-net:"):
            slugs = src[len("diagrams-net:"):].split(",")
            if slugs == ["all"]:
                slugs = [s["slug"] for s in site_sets()]
                print(f"importing all {len(slugs)} sets from {SITE}", file=sys.stderr)
            for slug in slugs:
                if done(clean(slug)):
                    print(f"{slug}: already imported", file=sys.stderr)
                    continue
                try:
                    meta = site_set(slug)
                except Exception as exc:  # keep going with the other sets
                    print(f"{slug}: skipped ({exc})", file=sys.stderr)
                    continue
                yield ({"folder": clean(slug), "location": meta["library"], "meta": meta})
        elif src.startswith("github:"):
            owner, repo, *path = src[len("github:"):].split("/")
            api = f"https://api.github.com/repos/{owner}/{repo}/contents/{'/'.join(path)}"
            for entry in json.loads(fetch(api)):
                if entry["type"] == "file" and entry["name"].endswith(".xml"):
                    stem = Path(entry["name"]).stem
                    yield ({"folder": clean(stem), "location": entry["download_url"], "lib": stem})
        elif src.startswith("aws:"):
            yield ({"folder": "aws-services", "location": src[len("aws:"):], "aws": True})
        else:
            stem = Path(urllib.parse.unquote(urllib.parse.urlparse(src).path) or src).stem
            yield ({"folder": clean(stem), "location": src, "lib": stem})


def read(location: str) -> str:
    if re.match(r"https?://", location):
        return fetch(location).decode("utf-8")
    return Path(location).read_text(encoding="utf-8")


# ---------- entries ----------


def decode_model(xml: str) -> str:
    """Library entries hold plain or deflate+base64 compressed mxGraphModel XML."""
    xml = html.unescape(xml)
    if "<mxGraphModel" in xml:
        return xml
    raw = zlib.decompress(base64.b64decode(xml), -15)
    return urllib.parse.unquote(raw.decode("utf-8"))


def image_ref(entry: dict) -> str | None:
    """The image an entry draws: a data: URI or an http(s) URL, or None for
    native draw.io shapes (stencils), which have no image to extract."""
    if entry.get("data"):
        return entry["data"]
    if "xml" not in entry:
        return None
    match = re.search(r"image=((?:data:image/[^,;]+[;,]|https?://)[^;\"]*)", decode_model(entry["xml"]))
    return match.group(1) if match else None


def load_image(ref: str) -> tuple[bytes, str] | None:
    if ref.startswith("data:image/"):
        header, _, payload = ref.partition(",")
        kind = header[len("data:image/"):].split(";")[0]
        try:
            # draw.io often writes base64 without the ";base64" marker.
            data = base64.b64decode(payload, validate=True)
        except ValueError:
            data = urllib.parse.unquote(payload).encode("utf-8")
    else:
        path = urllib.parse.urlsplit(ref).path.lower()
        kind = next((k for k, e in IMAGE_EXT.items() if path.endswith("." + e)), "svg+xml")
        data = fetch(ref)
    ext = IMAGE_EXT.get(kind)
    if ext is None:
        return None
    if ext == "svg" and not safe_svg(data):
        return None
    return data, ext


def safe_svg(data: bytes) -> bool:
    return b"<svg" in data[:4000] and not re.search(rb"<script|\son[a-z]+\s*=|javascript:", data, re.I)


def import_library(lib: dict, dest: Path, taken: set[str]) -> int:
    text = read(lib["location"])
    match = re.search(r"<mxlibrary[^>]*>(.*)</mxlibrary>", text, re.S)
    if not match:
        print(f"{lib['folder']}: not a draw.io library ({lib['location']})", file=sys.stderr)
        return 0
    entries = json.loads(match.group(1))
    jobs = []
    for i, entry in enumerate(entries):
        ref = image_ref(entry)
        if ref is None:
            continue
        base = clean(entry.get("title") or f"icon-{i}")
        name, n = base, 2
        while f"{lib['folder']}/{name}" in taken:
            name, n = f"{base}-{n}", n + 1
        taken.add(f"{lib['folder']}/{name}")
        jobs.append((name, ref))

    folder = dest / lib["folder"]
    folder.mkdir(parents=True, exist_ok=True)

    def work(job):
        name, ref = job
        try:
            image = load_image(ref)
        except Exception:
            image = None
        if image is None:
            return 0
        data, ext = image
        (folder / f"{name}.{ext}").write_bytes(data)
        return 1

    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
        count = sum(pool.map(work, jobs))

    meta = lib.get("meta")
    if meta:
        (folder / "LICENSE.txt").write_text(
            f"{meta['title']}\nLicense: {meta['license']}\nAuthor: {meta['author']}\n"
            f"Source: {meta['source'] or '-'}\nDownloaded from: {meta['page']}\n",
            encoding="utf-8",
        )
    skipped = len(entries) - count
    note = f" ({skipped} skipped: native draw.io shapes or unreadable images)" if skipped else ""
    print(f"{lib['folder']}: {count} icons{note}")
    return count



# ---------- AWS Architecture Icons package ----------

AWS_PAGE = "https://aws.amazon.com/architecture/icons/"
AWS_TERMS = "AWS allows these icons in architecture diagrams and materials such as presentations; do not redistribute them"

# (folder, title, pattern on the path inside the zip). The pattern's group is
# the icon name; sizes and the "Arch_"/"Res_" prefixes are left out.
AWS_PARTS = [
    ("aws-services", "AWS Architecture Service Icons", r"^Architecture-Service-Icons_[^/]+/[^/]+/48/Arch_([^/]+)_48\.svg$"),
    ("aws-resources", "AWS Resource Icons", r"^Resource-Icons_[^/]+/(?:[^/]+/)+Res_([^/]+)_48(_Dark|_Light)?\.svg$"),
    ("aws-groups", "AWS Architecture Group Icons", r"^Architecture-Group-Icons_[^/]+/([^/]+)_32(_Dark)?\.svg$"),
    ("aws-categories", "AWS Category Icons", r"^Category-Icons_[^/]+/Arch-Category_48/Arch-Category_([^/]+)_48\.svg$"),
]


def import_aws(location: str, dest: Path, done) -> int:
    """Save the 48 px SVGs of the AWS icon package (32 px for groups) into
    aws-services/, aws-resources/, aws-groups/ and aws-categories/."""
    if all(done(folder) for folder, _, _ in AWS_PARTS):
        print("aws: already imported", file=sys.stderr)
        return 0
    data = fetch(location) if re.match(r"https?://", location) else Path(location).read_bytes()
    archive = zipfile.ZipFile(io.BytesIO(data))
    release = re.search(r"_(\d{8})", " ".join(archive.namelist()[:50]))
    total = 0
    for folder, title, pattern in AWS_PARTS:
        out = dest / folder
        out.mkdir(parents=True, exist_ok=True)
        count = 0
        for path in sorted(archive.namelist()):
            match = re.match(pattern, path)
            if not match or "__MACOSX" in path:
                continue
            name = clean(match.group(1)) + (match.group(2) or "").replace("_", "-") if match.lastindex > 1 else clean(match.group(1))
            svg = archive.read(path)
            if not safe_svg(svg):
                continue
            target, n = out / f"{name}.svg", 2
            while target.exists() and target.read_bytes() != svg:
                target, n = out / f"{name}-{n}.svg", n + 1
            target.write_bytes(svg)
            count += 1
        (out / "LICENSE.txt").write_text(
            f"{title}{' (release ' + release.group(1) + ')' if release else ''}\n"
            f"License: {AWS_TERMS}\nAuthor: Amazon Web Services\nSource: {AWS_PAGE}\n"
            f"Downloaded from: {location if re.match(r'https?://', location) else AWS_PAGE}\n",
            encoding="utf-8",
        )
        print(f"{folder}: {count} icons")
        total += count
    return total


# ---------- index ----------


def write_index(dest: Path) -> int:
    files = sorted(
        p.relative_to(dest).as_posix()
        for p in dest.glob("*/*")
        if p.suffix.lower() in (".svg", ".png", ".jpg", ".gif")
    )
    entries = ",\n".join(f"  {json.dumps(f.rsplit('.', 1)[0])}: {json.dumps(f)}" for f in files)
    (dest / "index.typ").write_text(
        "// Generated by server-diagram's import-drawio-library.py. Do not edit.\n"
        "// The icons keep their original licenses: see LICENSES.md.\n\n"
        f"#let files = (\n{entries},\n)\n\n"
        "/// Every icon name, e.g. \"kubernetes/pod\".\n"
        "#let names = files.keys()\n\n"
        "/// An imported icon. Extra arguments go to `image`, e.g. `height: 2em`.\n"
        "#let icon(name, ..args) = {\n"
        "  assert(name in files, message: \"no icon \" + repr(name) + \" here; see `names`\")\n"
        "  image(files.at(name), ..args)\n"
        "}\n",
        encoding="utf-8",
    )
    rows = []
    for lic in sorted(dest.glob("*/LICENSE.txt")):
        lines = lic.read_text(encoding="utf-8").splitlines()
        info = dict(line.split(": ", 1) for line in lines[1:] if ": " in line)
        rows.append(
            f"| `{lic.parent.name}/` | [{lines[0]}]({info.get('Downloaded from', '')}) | "
            f"{info.get('Author', '')} | {info.get('License', '')} |"
        )
    if rows:
        (dest / "LICENSES.md").write_text(
            "# Icon licenses\n\nEach folder keeps the license of its set.\n\n"
            "| Folder | Set | Author | License |\n|---|---|---|---|\n" + "\n".join(rows) + "\n",
            encoding="utf-8",
        )
    return len(files)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("dest", nargs="?", type=Path, help="folder to write the icons and index.typ to")
    ap.add_argument("sources", nargs="*", help="see above")
    ap.add_argument("--skip", action="append", default=[], help="library name to skip (repeatable)")
    ap.add_argument("--force", action="store_true", help="import sets again even if already imported")
    ap.add_argument("--list", nargs="?", const="", metavar="FILTER", help="list icons.diagrams.net sets")
    args = ap.parse_args()

    if args.list is not None:
        word = args.list.lower()
        for s in site_sets():
            if word in s["slug"].lower() or word in s["title"].lower():
                print(f"{s['slug']:<45} {s['count']:>5}  {s['title']}")
        return 0
    if args.dest is None or not args.sources:
        ap.error("give DEST and at least one source, or --list")

    args.dest.mkdir(parents=True, exist_ok=True)
    taken: set[str] = set()
    def done(folder: str) -> bool:
        return not args.force and (args.dest / folder / "LICENSE.txt").exists()

    for lib in expand_sources(args.sources, done):
        if lib.get("lib") in args.skip or lib["folder"] in args.skip:
            continue
        try:
            if lib.get("aws"):
                import_aws(lib["location"], args.dest, done)
            else:
                import_library(lib, args.dest, taken)
        except Exception as exc:  # one broken library should not stop the rest
            print(f"{lib['folder']}: failed ({exc})", file=sys.stderr)
    total = write_index(args.dest)
    print(f"{args.dest}: {total} icons in index.typ")
    return 0


if __name__ == "__main__":
    sys.exit(main())
