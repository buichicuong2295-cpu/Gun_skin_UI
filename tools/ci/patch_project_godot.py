"""patch_project_godot.py <build config.json> — CI only (called by set_server_env.sh), before zunner build-godot:
- config/use_hidden_project_data_directory=false (zunner requires it; the repo keeps the default .godot/ locally)
- config/name = the build's app_name
"""
import json
import re
import sys

PROJECT = "project.godot"
HIDDEN = "config/use_hidden_project_data_directory"

name = json.load(open(sys.argv[1], encoding="utf-8")).get("app_name", "") if len(sys.argv) > 1 else ""
with open(PROJECT, encoding="utf-8") as f:
    text = f.read()

if re.search(r"^" + re.escape(HIDDEN) + r"=", text, flags=re.M):
    text = re.sub(r"^" + re.escape(HIDDEN) + r"=.*$", HIDDEN + "=false", text, flags=re.M)
else:
    text = re.sub(r"^\[application\]\n", "[application]\n\n" + HIDDEN + "=false\n", text, count=1, flags=re.M)
print("project.godot " + HIDDEN + " = false")

if name:
    text = re.sub(r'^config/name="[^"]*"', 'config/name="%s"' % name.replace('"', ""), text, count=1, flags=re.M)
    print("project.godot config/name = " + name)

with open(PROJECT, "w", encoding="utf-8", newline="") as f:
    f.write(text)
