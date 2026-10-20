"""Re-convert only the ccs layouts under one folder (e.g. game/minigames/nocindex).
build_ui.py takes the published JSON first; for some screens the JSON export lags behind the .csd that the
generated src/game/_ccs/*.js classes (what the client runs) come from. --match-ccs picks, per layout, the source
(JSON or .csd) whose node names cover the names of the _ccs class best (ties keep the JSON).
  python tools/pipeline/build_ui_subset.py game/minigames/nocindex [--match-ccs]
"""
import re
import sys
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
    n = 0
    for csd in sorted((cocos / sub).rglob("*.csd")):
        rel = csd.relative_to(cocos)
        js = export / rel.with_suffix(".json")
        src = js if js.exists() else csd
        want = names.get(csd.stem)
        if want and js.exists() and len(want & source_names(csd)) > len(want & source_names(js)):
            src = csd
        out = ROOT / "scenes/ccs" / rel.with_suffix(".tscn")
        convert_file(src, out, registry)
        print(f"{rel} <- {src.suffix}")
        n += 1
    print(f"converted {n}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
