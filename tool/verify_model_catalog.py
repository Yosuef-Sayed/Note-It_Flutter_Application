import json, re, sys, urllib.request
cat = open(sys.argv[1]).read()
entries = re.findall(r"fileName: '([^']+)',\s*sizeBytes: (\d+),\s*sha256: '([0-9a-f]+)'", cat)
repos = {"ggml-": "ggerganov/whisper.cpp"}
def repo_for(fn):
    if fn.startswith("ggml-"): return "ggerganov/whisper.cpp"
    m = {"Qwen3-0.6B":"Qwen/Qwen3-0.6B-GGUF","Qwen3-1.7B":"Qwen/Qwen3-1.7B-GGUF","Qwen3-4B":"Qwen/Qwen3-4B-GGUF","qwen2.5-1.5b":"Qwen/Qwen2.5-1.5B-Instruct-GGUF"}
    for k,v in m.items():
        if fn.startswith(k): return v
cache = {}
fixes = {}
for fn, size, sha in entries:
    r = repo_for(fn)
    if r not in cache:
        cache[r] = {f["path"]: f for f in json.load(urllib.request.urlopen(f"https://huggingface.co/api/models/{r}/tree/main"))}
    f = cache[r][fn]
    real_size, real_sha = f["size"], f["lfs"]["oid"]
    ok = (int(size) == real_size, sha == real_sha)
    print(f"{fn:36s} size {'OK ' if ok[0] else 'BAD'} ({size} vs {real_size})  sha {'OK' if ok[1] else 'BAD'}")
    if not ok[0]: fixes[f"fileName: '{fn}',\n    sizeBytes: {size},"] = f"fileName: '{fn}',\n    sizeBytes: {real_size},"
    if not ok[1]: print("  SHA MISMATCH", fn)
if "--fix" in sys.argv:
    for a,b in fixes.items(): cat = cat.replace(a,b)
    open(sys.argv[1],"w").write(cat); print("fixed", len(fixes))
