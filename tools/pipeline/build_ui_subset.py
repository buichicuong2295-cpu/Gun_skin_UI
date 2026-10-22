"""Re-convert only the ccs layouts under one folder (e.g. game/minigames/nocindex).
build_ui.py takes the published JSON first; for some screens the JSON export lags behind the .csd that the
generated src/game/_ccs/*.js classes (what the client runs) come from. --match-ccs picks, per layout, the source
(JSON or .csd) whose node names cover the names of the _ccs class best; on a tie, the one whose anchor points /
positions match the _ccs class's setAnchorPoint / setPosition calls best (then the JSON).
  python tools/pipeline/build_ui_subset.py game/minigames/nocindex [--match-ccs]
"""
import json
import re
import sys
import xml.etree.ElementTree as ET
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/csd2tscn"))
sys.path.insert(0, str(ROOT / "tools/pipeline"))
from csd2tscn import convert_file  # noqa: E402
import build_ui  # noqa: E402


def ccs_names(client: Path) -> dict:
    """_ccs.<Class> -> node names set by the generated JS"""
    out = {}
    for f in (client / "src/game/_ccs").rglob("*.js"):
        parts = re.split(r"\n_ccs\.(\w+) = ", f.read_text(encoding="utf-8"))
        for i in range(1, len(parts), 2):
            out[parts[i]] = set(re.findall(r'setName\("([^"]+)"\)', parts[i + 1]))
    return out


def ccs_props(client: Path) -> dict:
    """_ccs.<Class> -> {node name: (anchor, position)} the generated JS sets (rounded, None when not set)"""
    out = {}
    num = r"(-?[\d.]+)"
    for f in (client / "src/game/_ccs").rglob("*.js"):
        parts = re.split(r"\n_ccs\.(\w+) = ", f.read_text(encoding="utf-8"))
        for i in range(1, len(parts), 2):
            props = {}
            for blk in re.split(r"///// # ", parts[i + 1])[1:]:
                nm = blk.split("\n", 1)[0].strip()
                a = re.search(r"setAnchorPoint\(cc\.p\(" + num + r", " + num + r"\)\)", blk)
                q = re.search(r"\.setPosition\(" + num + r", " + num + r"\)", blk)
                props[nm] = (_r(a.groups()) if a else None, _r(q.groups()) if q else None)
            out[parts[i]] = props
    return out


def _r(v) -> tuple:
    return tuple(round(float(x), 2) for x in v)


def source_props(p: Path) -> dict:
    """node name -> (anchor, position) of a JSON export / .csd (anchor None when 0, 0: the JS does not set it)"""
    out = {}

    def add(nm, ax, ay, px, py):
        a = _r((ax, ay))
        out[nm] = (None if a == (0.0, 0.0) else a, _r((px, py)))

    if p.suffix == ".json":
        def walk(o):
            for c in o.get("Children", []) or []:
                if isinstance(c, dict):
                    ap, pos = c.get("AnchorPoint", {}), c.get("Position", {})
                    add(c.get("Name", ""), ap.get("ScaleX", 0), ap.get("ScaleY", 0), pos.get("X", 0), pos.get("Y", 0))
                    walk(c)
        walk(json.loads(p.read_text(encoding="utf-8"))["Content"]["Content"]["ObjectData"])
    else:
        for e in ET.parse(p).getroot().iter("AbstractNodeData"):
            ap, pos = e.find("AnchorPoint"), e.find("Position")
            ap = ap.attrib if ap is not None else {}
            pos = pos.attrib if pos is not None else {}
            add(e.get("Name", ""), ap.get("ScaleX", 0), ap.get("ScaleY", 0), pos.get("X", 0), pos.get("Y", 0))
    return out


def props_score(want: dict, src: dict) -> int:
    n = 0
    for nm, (a, q) in want.items():
        if nm in src:
            n += (a == src[nm][0]) + (q is not None and q == src[nm][1])
    return n


def source_names(p: Path) -> set:
    text = p.read_text(encoding="utf-8")
    if p.suffix == ".json":
        return set(re.findall(r'"Name": "([^"]+)"', text))
    return set(re.findall(r'Name="([^"]+)"', text))


def main() -> int:
    sub = sys.argv[1]
    match_ccs = "--match-ccs" in sys.argv
    client = ROOT.parent / "client_master"
    ccs = client / "tools/ccs/ccs"
    lookup = build_ui.SpriteSheetLookup()
    for d in [client / "res_vn/texture", client / "res/texture"]:
        if d.exists():
            for plist in sorted(d.rglob("*.plist")):
                if plist.stem.endswith("-en") and plist.with_name(plist.stem[:-3] + "-vn.plist").exists():
                    continue
                lookup.load_plist(str(plist))
    index = build_ui.build_file_index([ROOT / "assets/markets/vn", ROOT / "assets/common"])
    registry = build_ui.ResourceRegistry({}, output_root=ROOT, sprite_lookup=lookup, file_index=index)
    cocos = ccs / "cocosstudio"
    export = ccs / "export"
    names = ccs_names(client) if match_ccs else {}
    props = ccs_props(client) if match_ccs else {}
    n = 0
    for csd in sorted((cocos / sub).rglob("*.csd")):
        rel = csd.relative_to(cocos)
        js = export / rel.with_suffix(".json")
        src = js if js.exists() else csd
        want = names.get(csd.stem)
        if want and js.exists():
            nc, nj = len(want & source_names(csd)), len(want & source_names(js))
            if nc > nj or (nc == nj and csd.stem in props
                           and props_score(props[csd.stem], source_props(csd)) > props_score(props[csd.stem], source_props(js))):
                src = csd
        out = ROOT / "scenes/ccs" / rel.with_suffix(".tscn")
        convert_file(src, out, registry)
        print(f"{rel} <- {src.suffix}")
        n += 1
    print(f"converted {n}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
