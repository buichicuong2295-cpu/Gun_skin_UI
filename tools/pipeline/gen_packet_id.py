"""Generate scripts/network/packet_id.gd from client_master src/network/NetWorkConstant.js (PACKET_ID block).

Usage: python tools/pipeline/gen_packet_id.py [client_master_dir]
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SRC = Path(sys.argv[1] if len(sys.argv) > 1 else ROOT.parent / "client_master")
JS = SRC / "src/network/NetWorkConstant.js"
OUT = ROOT / "scripts/network/packet_id.gd"

text = JS.read_text(encoding="utf-8")
start = text.index("PACKET_ID: {")
end = text.index("\n    }", start)
block = text[start:end]

entries, seen = [], set()
for line in block.splitlines():
    m = re.match(r"\s*([A-Z0-9_]+)\s*:\s*(-?\d+)\s*,?\s*(//.*)?$", line)
    if not m:
        continue
    name, val = m.group(1), int(m.group(2))
    if name in seen:
        print("dup name skipped:", name)
        continue
    seen.add(name)
    entries.append((name, val))

lines = [
    "## PacketId — GENERATED from client_master src/network/NetWorkConstant.js (PACKET_ID). Do not edit.",
    "## Regenerate: python tools/pipeline/gen_packet_id.py",
    "class_name PacketId",
    "extends RefCounted",
    "",
]
lines += [f"const {n} := {v}" for n, v in entries]
lines += [
    "",
    "static var _names: Dictionary = {}",
    "",
    "",
    "static func getMessageName(id: int) -> String:",
    "\tif _names.is_empty():",
    "\t\t# ProtoCommand ids share the same id space; PACKET_ID names win",
    "\t\tfor script in [PacketId, ProtoCmd]:",
    "\t\t\tvar consts := (script as Script).get_script_constant_map()",
    "\t\t\tfor k in consts:",
    "\t\t\t\tif not _names.has(consts[k]):",
    "\t\t\t\t\t_names[consts[k]] = k",
    "\treturn _names.get(id, str(id))",
    "",
]
OUT.write_text("\n".join(lines), encoding="utf-8", newline="\n")
print(f"wrote {len(entries)} ids -> {OUT.relative_to(ROOT)}")
