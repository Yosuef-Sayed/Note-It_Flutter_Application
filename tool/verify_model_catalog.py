"""Checks every file in the model catalog against the Hugging Face API: that it
exists at the pinned commit, with the size and SHA-256 written in the catalog,
and that it can be downloaded without an account.

    python3 tool/verify_model_catalog.py
"""
import json, re, sys, urllib.request
from concurrent.futures import ThreadPoolExecutor

CATALOG = "lib/features/model_management/model_catalog.dart"
HEADERS = {"User-Agent": "curl/8"}


def get(url, **headers):
    return urllib.request.urlopen(urllib.request.Request(url, headers={**HEADERS, **headers}), timeout=30)


def check(part):
    folder = part["remotePath"].rpartition("/")[0]
    tree = json.load(get(f"https://huggingface.co/api/models/{part['repo']}/tree/{part['revision']}/{folder}"))
    entry = next((f for f in tree if f["path"] == part["remotePath"]), None)
    if entry is None:
        return part, ["not in the repository at this commit"]
    wrong = []
    if entry["size"] != int(part["sizeBytes"]):
        wrong.append(f"size is {entry['size']}")
    if entry["lfs"]["oid"] != part["sha256"]:
        wrong.append(f"sha256 is {entry['lfs']['oid']}")
    url = f"https://huggingface.co/{part['repo']}/resolve/{part['revision']}/{part['remotePath']}"
    with get(url, Range="bytes=0-15") as r:
        if r.status != 206:
            wrong.append(f"no resuming: HTTP {r.status}")
    return part, wrong


text = open(CATALOG).read()
consts = dict(re.findall(r"const (_\w+) = '([^']+)';", text))
parts = []
for block in re.findall(r"ModelPart\(\s*id:.*?\n\s*\)[;,]", text, re.S):
    part = {k: v or consts.get(c, c) for k, v, c in re.findall(r"(\w+): (?:'([^']*)'|([\w.]+)),", block)}
    parts.append(part)

bad = 0
with ThreadPoolExecutor(6) as pool:
    for part, wrong in pool.map(check, parts):
        bad += bool(wrong)
        print("BAD" if wrong else "OK ", part["fileName"], "; ".join(wrong))
print(f"{len(parts)} files, {bad} wrong")
sys.exit(bool(bad) or not parts)
