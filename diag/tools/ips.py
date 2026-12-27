import json, sys
raw = open(sys.argv[1]).read()
hdr, body = raw.split("\n", 1)
d = json.loads(body)
imgs = d.get("usedImages", [])
print("exception:", d.get("exception"), "termination:", d.get("termination", {}).get("indicator"))
for t_i, t in enumerate(d["threads"]):
    if not t.get("triggered") and t_i != 0:
        continue
    print("== thread", t_i, "triggered" if t.get("triggered") else "", t.get("queue", ""), t.get("name", ""))
    for f in t["frames"][:40]:
        img = imgs[f["imageIndex"]].get("name", "?") if f.get("imageIndex") is not None else "?"
        print("  %-28s %s %s" % (img[:28], f.get("symbol", hex(f.get("imageOffset", 0))), (f.get("sourceFile", "") + ":" + str(f.get("sourceLine", ""))) if f.get("sourceFile") else ""))
asi = d.get("asi")
if asi: print("asi:", asi)
