"""Rebuild everything generated from client_master, in dependency order.

    python tools/pipeline/run_all.py [--client ../client_master] [--market vn] [--skip assets,ui]

Steps:
  packet_id   scripts/network/packet_id.gd            (src/network/NetWorkConstant.js)
  langs       scripts/core/langs_config.gd            (src/config/ServerConfig.js LanguageType + langs_config)
  proto       protocol/proto_schema.json, ProtoCmd, ProtoEnum   (tools/protocol @ pinned commit + JS bundle)
  fbs         protocol/fbs_schema.json, FbsEnum                  (tools/protocol @ pinned commit)
  assets      assets/common, assets/markets/<mk>                 (res/, res_<mk>/)
  fish_meta   assets/common/config/fish_meta.json                (room POC collision/sprite metadata)
  ui          scenes/content, scenes/ccs, frame_index.json       (published Cocos Studio JSON)
  res         scripts/core/res.gd                                (src/resource.js `res` keys -> paths)
  events      scripts/core/custom_event.gd                       (src/CustomEvent.js)
  sounds      scripts/core/sound_effects.gd                      (ResourceSound.js soundEffects/soundMusic)
  item_constants scripts/item/item_constants.gd                 (src/game/item/ItemConstants.js)
After it: open the project once (or `godot --headless --path . --import`) so Godot imports the new files.
"""

import argparse
import subprocess
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
P = "tools/pipeline/"


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--client", default=str(ROOT.parent / "client_master"))
    ap.add_argument("--market", default="vn")
    ap.add_argument("--skip", default="", help="comma separated step names")
    args = ap.parse_args()
    skip = set(filter(None, args.skip.split(",")))
    steps = [
        ("packet_id", [sys.executable, P + "gen_packet_id.py", args.client]),
        ("langs", ["node", P + "gen_langs_config.js", args.client]),
        ("proto", ["node", P + "gen_proto_schema.js", args.client]),
        ("fbs", ["node", P + "gen_fbs_schema.js", args.client]),
        ("assets", [sys.executable, P + "build_assets.py", "--client", args.client, "--market", args.market]),
        ("fish_meta", ["node", P + "gen_fish_meta.js", args.client, args.market]),
        ("ui", [sys.executable, P + "build_ui.py", "--client", args.client, "--market", args.market]),
        ("res", ["node", P + "gen_res.js", args.client, args.market]),
        ("events", ["node", P + "gen_custom_event.js", args.client]),
        ("sounds", ["node", P + "gen_sound_effects.js", args.client]),
        ("room_constants", ["node", P + "gen_room_constants.js", args.client]),
        ("item_constants", ["node", P + "gen_item_constants.js", args.client]),
        ("fish_lib_constants", ["node", P + "gen_fish_lib_constants.js", args.client]),
        ("fish_visual", ["node", P + "gen_fish_visual.js", args.client]),
        ("wings", ["node", P + "gen_wings.js", args.client, args.market]),
        ("trails", ["node", P + "gen_trails.js", args.client, args.market]),
        ("gun_skins", ["node", P + "gen_gun_skins.js", args.client, args.market]),
        ("board_layout", ["node", P + "gen_board_layout.js", args.client]),
    ]
    for name, cmd in steps:
        if name in skip:
            print(f"== {name}: skipped")
            continue
        t = time.time()
        print(f"== {name}: {' '.join(cmd)}", flush=True)
        r = subprocess.run(cmd, cwd=ROOT)
        if r.returncode != 0:
            print(f"== {name}: FAILED (exit {r.returncode})")
            return r.returncode
        print(f"== {name}: ok ({time.time() - t:.0f}s)", flush=True)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
