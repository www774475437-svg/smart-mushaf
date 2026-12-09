"""Adds to each library book the links of its printed copy (PDF) on turath's own file server.
The files are not copied anywhere: the app opens them from turath, as the turath app does."""
import json, sys, time, urllib.parse, urllib.request

UA = {"User-Agent": "Mozilla/5.0"}
idx_path = sys.argv[1]
extra = json.loads(sys.argv[2]) if len(sys.argv) > 2 else {}  # id -> turath id, for books not from turath's text


def meta(i):
    r = urllib.request.Request(f"https://files.turath.io/books-v3/{i}.json", headers=UA)
    return json.loads(urllib.request.urlopen(r, timeout=300).read().decode("utf-8"))


def find(o):
    if isinstance(o, dict):
        if isinstance(o.get("files"), list) and isinstance(o.get("root"), str):
            return o
        for k, v in o.items():
            if k == "pages":
                continue
            r = find(v)
            if r:
                return r
    elif isinstance(o, list):
        for v in o[:50]:
            r = find(v)
            if r:
                return r
    return None


def alive(u):
    try:
        r = urllib.request.Request(u, headers=dict(UA, Range="bytes=0-7"))
        with urllib.request.urlopen(r, timeout=60) as x:
            return x.read(8).startswith(b"%PDF")
    except Exception as e:
        print("   not reachable:", e)
        return False


index = json.load(open(idx_path, encoding="utf-8"))
for b in index:
    tid = b.get("turath") or extra.get(b["id"])
    if not tid:
        print(b["id"], ": no turath id")
        continue
    try:
        p = find(meta(tid))
    except Exception as e:
        print(b["id"], ": meta failed", e)
        continue
    if not p:
        print(b["id"], ": no printed copy listed")
        b.pop("pdf", None)
        continue
    urls = ["https://files.turath.io/pdf/" + urllib.parse.quote(p["root"].strip("/") + "/" + f) for f in p["files"]]
    ok = all(alive(u) for u in urls[:2])
    print(b["id"], ":", len(urls), "files", "OK" if ok else "NOT REACHABLE", "|", p["root"])
    if ok:
        b["pdf"] = urls
    else:
        b.pop("pdf", None)
    time.sleep(1)
json.dump(index, open(idx_path, "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print("with a printed copy:", sum(1 for b in index if b.get("pdf")), "of", len(index))
