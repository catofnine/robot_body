# -*- coding: utf-8 -*-
import json, sys, yt_dlp

url = sys.argv[1]
out = sys.argv[2]
opts = {"quiet": True, "no_warnings": True, "skip_download": True,
        "noplaylist": True, "extract_flat": False}
with yt_dlp.YoutubeDL(opts) as ydl:
    info = ydl.extract_info(url, download=False)
keys = ["id", "title", "uploader", "uploader_id", "duration", "duration_string",
        "upload_date", "view_count", "like_count", "description", "webpage_url",
        "tags", "categories"]
data = {k: info.get(k) for k in keys}
data["_n_entries"] = len(info.get("entries") or [])
with open(out, "w", encoding="utf-8") as f:
    json.dump(data, f, ensure_ascii=False, indent=2)
print("ok", out)
