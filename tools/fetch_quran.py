#!/usr/bin/env python3
"""يولّد assets/quran.json (نص المصحف بالرسم العثماني) من alquran.cloud.
شغّله مرة واحدة على جهاز له إنترنت:  python3 tools/fetch_quran.py
بعدها يتعبّى نص الآية تلقائيًا في شاشة "أثر استوقفني" عند اختيار السورة والآية.
راجع النص الناتج مع نسخة موثوقة قبل النشر."""
import json, urllib.request, os

URL = "https://api.alquran.cloud/v1/quran/quran-uthmani"
out = os.path.join(os.path.dirname(__file__), "..", "assets", "quran.json")

data = json.load(urllib.request.urlopen(URL, timeout=60))["data"]["surahs"]
res = {}
for s in data:
    n = s["number"]
    ayahs = [a["text"].strip() for a in s["ayahs"]]
    # الـ API يضيف البسملة في أول آية من كل سورة ما عدا الفاتحة والتوبة؛ نشيلها
    if n not in (1, 9) and ayahs:
        w = ayahs[0].split(" ")
        if len(w) > 4:
            ayahs[0] = " ".join(w[4:])
    res[str(n)] = ayahs

assert len(res) == 114, len(res)
total = sum(len(v) for v in res.values())
assert total == 6236, total
json.dump(res, open(out, "w", encoding="utf-8"), ensure_ascii=False)
print("تم:", total, "آية ->", os.path.abspath(out))
