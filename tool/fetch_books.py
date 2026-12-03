"""Fetches the library books from turath and writes each as one small gz file with its index.

Each candidate id is checked against the expected title, so a wrong id is never kept."""
import gzip, json, re, sys, time, urllib.request

BOOKS = [
    # slug, section, words that must be in the title, candidate ids, words that must not be there
    ("bukhari", "hadith", ["صحيح البخاري"], [1681], ["شرح"]),
    ("muslim", "hadith", ["صحيح مسلم"], [1727, 13285], ["شرح"]),
    ("riyad", "hadith", ["رياض الصالحين"], [12014, 36944], ["شرح", "العثيمين", "ابن عثيمين"]),
    ("arbaun", "hadith", ["النووية", "الأربعين النووية"], [30248], ["شرح"]),
    ("muqaddima", "usul", ["مقدمة في أصول التفسير"], [147666], ["شرح"]),
    ("fadail_abuubayd", "fadail", ["فضائل القرآن"], [12524], []),
    ("akhlaq", "fadail", ["أخلاق أهل القرآن"], [10531], []),
    ("tibyan", "fadail", ["التبيان في آداب"], [1969], []),
    ("tuhfa", "tajweed", ["تحفة الأطفال"], [9632], []),
    ("jazariyya", "tajweed", ["الجزرية"], [12093], []),
]

UA = {"User-Agent": "Mozilla/5.0"}


def get(i):
    r = urllib.request.Request(f"https://files.turath.io/books-v3/{i}.json", headers=UA)
    return json.loads(urllib.request.urlopen(r, timeout=300).read().decode("utf-8"))


def meta(d):
    m = next(v for k, v in d.items() if k != "pages" and isinstance(v, dict) and any(isinstance(x, str) and "الكتاب:" in x for x in v.values()))
    title = next((x for x in m.values() if isinstance(x, str) and x and "الكتاب:" not in x and len(x) < 200), "")
    info = next(x for x in m.values() if isinstance(x, str) and "الكتاب:" in x)
    return title, info


def heads(d):
    for k, v in d.items():
        if k == "pages" or not isinstance(v, dict):
            continue
        for x in v.values():
            if isinstance(x, list) and x and isinstance(x[0], dict) and "title" in x[0] and "level" in x[0]:
                return x
    return []


out, index = sys.argv[1], []
for slug, sec, words, ids, bad in BOOKS:
    kept = False
    for i in ids:
        try:
            d = get(i)
            title, info = meta(d)
        except Exception as e:
            print(f"{slug} {i}: fetch failed {e}")
            continue
        ok = any(w in title for w in words) and not any(b in title for b in bad)
        print(f"{slug} {i}: «{title}» {'OK' if ok else 'not this one'}")
        if not ok:
            continue
        author = ""
        for line in info.split("\n"):
            if line.startswith("المؤلف:"):
                author = line[len("المؤلف:"):].strip()
        pages = [re.sub(r"\n{3,}", "\n\n", p.get("text", "")).strip() for p in d["pages"]]
        vols = [f'{p.get("vol", "")}/{p.get("page", "")}' for p in d["pages"]]
        h = [[x["title"], x.get("level", 1), max(0, int(x.get("page", 1)) - 1)] for x in heads(d)]
        book = {"t": title, "a": author, "info": info, "h": h, "p": pages, "v": vols}
        raw = json.dumps(book, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
        gz = gzip.compress(raw, 9)
        open(f"{out}/{slug}.json.gz", "wb").write(gz)
        index.append({"id": slug, "sec": sec, "t": title, "a": author, "pages": len(pages), "heads": len(h), "kb": len(gz) // 1024, "turath": i})
        print(f"  kept: {len(pages)} pages, {len(h)} headings, {len(gz)//1024} KB")
        kept = True
        break
    if not kept:
        print(f"{slug}: NOT FOUND")
    time.sleep(1)

json.dump(index, open(f"{out}/index.json", "w", encoding="utf-8"), ensure_ascii=False, indent=1)
print("books kept:", len(index), "of", len(BOOKS))
