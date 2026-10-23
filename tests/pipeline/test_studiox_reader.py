"""StudioX input of tools/csd2tscn (parser.py), mirroring client_master tools/ccs-parser/test/studiox-*.test.js.

Run: python tests/pipeline/test_studiox_reader.py [-v]
The parity test needs node and the client checkout (../client_master, or CLIENT_MASTER=<dir>); it is skipped otherwise.
"""
import json
import os
import shutil
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "tools/csd2tscn"))

from parser import is_studiox, parse_csd, parse_layout  # noqa: E402

CLIENT = Path(os.environ.get("CLIENT_MASTER", ROOT.parent / "client_master"))


def _base(**extra):
    d = {"Position": {"X": 0, "Y": 0}, "Scale": {"ScaleX": 1, "ScaleY": 1}, "AnchorPoint": {"ScaleX": 0.5, "ScaleY": 0.5},
         "PrePosition": {"X": 0, "Y": 0}, "PreSize": {"X": 0, "Y": 0}, "Size": {"X": 0, "Y": 0},
         "RotationSkewX": 0, "RotationSkewY": 0, "CColor": {"R": 255, "G": 255, "B": 255}, "Alpha": 255,
         "VisibleForFrame": True}
    d.update(extra)
    return d


def _doc(children, type_="Node", root_name="Node", version="4.0.0.0", **inner):
    content = {"Animation": {}, "AnimationList": [], "UsedResources": [],
               "ObjectData": _base(Name=root_name, ctype="SingleNodeObjectData", Children=children)}
    content.update(inner)
    return {"ID": "1", "Version": version, "Name": "X", "Type": type_, "Content": {"Content": content}}


class StudioxReaderTest(unittest.TestCase):
    def setUp(self):
        self.tmp = Path(tempfile.mkdtemp(prefix="sxr-"))

    def tearDown(self):
        shutil.rmtree(self.tmp, ignore_errors=True)

    def parse(self, data, name="X"):
        f = self.tmp / (name + ".json")
        f.write_text(json.dumps(data), encoding="utf-8")
        return parse_layout(str(f))

    def test_version_detection(self):
        self.assertTrue(is_studiox(_doc([])))
        self.assertFalse(is_studiox(_doc([], version="3.10.0.0")))
        self.assertFalse(is_studiox({"foo": 1}))

    def test_empty_animation_is_safe(self):
        csd = self.parse(_doc([]))
        self.assertIsNone(csd.animation)
        self.assertEqual(csd.animation_list, [])

    def test_animation_is_kept(self):
        anim = {"Duration": 10, "Speed": 1, "Timelines": [{"ActionTag": 5, "Property": "Position", "Frames": [
            {"FrameIndex": 0, "X": 1, "Y": 2, "ctype": "PointFrameData"}]}]}
        csd = self.parse(_doc([_base(Name="_n", ctype="SingleNodeObjectData", ActionTag=5)], Animation=anim))
        self.assertEqual(csd.animation.duration, 10)
        self.assertEqual(csd.animation.timelines[0].keyframes[0].values, {"X": 1.0, "Y": 2.0})

    def test_prunes_fake_nodes(self):
        csd = self.parse(_doc([
            _base(Name="_fake", ctype="ImageViewObjectData", FrameEvent="Fake"),
            _base(Name="fakeBg", ctype="SpriteObjectData"),
            _base(Name="_img", ctype="ImageViewObjectData", FileData={"Type": "Normal", "Path": "game/x/_fake/a.jpg"}),
            _base(Name="_keep", ctype="PanelObjectData", Children=[
                _base(Name="FileNode_1", ctype="ProjectNodeObjectData", FrameEvent="Fake", FileData={"Path": "a.json"}),
                _base(Name="_txt", ctype="TextObjectData")]),
        ]))
        self.assertEqual([c.name for c in csd.root.children], ["_keep"])
        self.assertEqual([c.name for c in csd.root.children[0].children], ["_txt"])

    def test_editor_visible_is_dropped_not_hidden(self):
        csd = self.parse(_doc([_base(Name="_imgLight", ctype="ImageViewObjectData", EditorVisible=False),
                               _base(Name="_visible", ctype="SingleNodeObjectData")]))
        self.assertEqual([c.name for c in csd.root.children], ["_imgLight", "_visible"])
        self.assertTrue(csd.root.children[0].visible)
        self.assertNotIn("EditorVisible", csd.root.children[0].properties)

    def test_full_colors_and_anchor(self):
        n = self.parse(_doc([_base(Name="_n", ctype="SpriteObjectData", AnchorPoint={"ScaleX": 0, "ScaleY": 1},
                                   CColor={"R": 255, "G": 10, "B": 255})])).root.children[0]
        self.assertEqual(n.color, (255, 10, 255, 255))
        self.assertEqual(n.anchor, (0.0, 1.0))

    def test_project_node_gets_game_prefix(self):
        n = self.parse(_doc([_base(Name="_itemCell", ctype="ProjectNodeObjectData",
                                   FileData={"Type": "Normal", "Path": "item/ItemCell.json", "Plist": ""})])).root.children[0]
        self.assertEqual(n.properties["FileData"]["Path"], "game/item/ItemCell.json")
        n = self.parse(_doc([_base(Name="_c", ctype="ProjectNodeObjectData",
                                   FileData={"Type": "Normal", "Path": "game/a/B.json"})])).root.children[0]
        self.assertEqual(n.properties["FileData"]["Path"], "game/a/B.json")

    def test_zorder_orders_siblings(self):
        # Parser.js: ZOrder -> setLocalZOrder, 0 / absent nothing, UserData "zOrder: N" wins
        csd = self.parse(_doc([
            _base(Name="_top", ctype="SpriteObjectData", ZOrder=5),
            _base(Name="_below", ctype="SpriteObjectData", ZOrder=-1),
            _base(Name="_plain", ctype="SpriteObjectData"),
            _base(Name="_hint", ctype="SpriteObjectData", ZOrder=2, UserData="zOrder: 9"),
            _base(Name="_plain2", ctype="SpriteObjectData"),
        ]))
        self.assertEqual([c.name for c in csd.root.children], ["_below", "_plain", "_plain2", "_top", "_hint"])

    def test_spine_node_is_kept(self):
        csd = self.parse(_doc([_base(Name="_spine", ctype="SpineObjectData", ActionTag=2,
                                     UserData='{"atlas":"res.spine.e1.chest","animation":"idle"}',
                                     Position={"X": 10, "Y": 20})]))
        n = csd.root.children[0]
        self.assertEqual((n.name, n.position), ("_spine", (10.0, 20.0)))

    def test_cheat_layouts(self):
        """The client's StudioX cheat layouts parse, keep their designed names (e.g. CheatMenu _layoutClearBC)."""
        folder = CLIENT / "tools/studiox/cheat/ui"
        if not folder.is_dir():
            self.skipTest("no client checkout")
        names = {}
        for f in sorted(folder.glob("*.json")):
            csd = parse_layout(str(f))
            self.assertIsNotNone(csd.root, f.name)
            seen = []

            def walk(n):
                seen.append(n.name)
                for c in n.children:
                    walk(c)
            walk(csd.root)
            names[f.stem] = set(seen)
        self.assertIn("_layoutClearBC", names["CheatMenu"])
        self.assertIn("_txtClearBC", names["CheatMenu"])
        self.assertIn("_itemCell", names["CheatItemCell"])


def _file_key(n, fd):
    """ProjectNode target (game/x/Y.csd == game/x/Y.json, one scenes/ccs/game/x/Y.tscn) or image file name"""
    p = str(fd.get("Path", "")).replace("\\", "/")
    if n.ctype == "ProjectNodeObjectData":
        return p.rsplit(".", 1)[0]
    return os.path.basename(p)


def _tree(n):
    fd = n.properties.get("FileData") or {}
    return {"name": n.name, "ctype": n.ctype, "size": n.size, "pos": n.position, "anchor": n.anchor, "scale": n.scale,
            "rot": (n.rotation, n.rotation_skew_y), "color": n.color, "opacity": n.opacity,
            # runtime visibility only: a .csd Visible="False" is the editor's eye flag (the _ccs JS ignores it,
            # csd2studiox keeps it as EditorVisible, which StudioxReader drops)
            "visible": str(n.properties.get("VisibleForFrame", "True")) != "False",
            "flip": (n.flip_x, n.flip_y), "pct": (n.percent_x, n.percent_y, n.percent_w, n.percent_h),
            "pre": (n.pre_position, n.pre_size), "file": _file_key(n, fd),
            "children": [_tree(c) for c in n.children]}


class StudioxParityTest(unittest.TestCase):
    """studiox-parity.test.js: event28 .csd -> csd2studiox.js -> StudioX json gives the same node tree as the .csd."""

    def test_csd_and_studiox_parse_the_same(self):
        src = CLIENT / "tools/ccs/ccs/cocosstudio/game/event/event28"
        tool = CLIENT / "tools/studiox/csd2studiox.js"
        if not src.is_dir() or not tool.exists() or shutil.which("node") is None:
            self.skipTest("needs node + client checkout")
        out = Path(tempfile.mkdtemp(prefix="parity-"))
        try:
            js = ("const {convert} = require(process.argv[1]); convert({src: process.argv[2], out: process.argv[3], "
                  "keepFake: true, stripPrefix: '', copyMissingAssets: false});")
            subprocess.run(["node", "-e", js, str(tool), str(src), str(out)], check=True, capture_output=True,
                           cwd=str(CLIENT / "tools/studiox"))
            csds = sorted(src.glob("*.csd"))
            self.assertGreaterEqual(len(csds), 13)
            for csd in csds:
                sx = out / (csd.stem + ".json")
                self.assertTrue(sx.exists(), sx)
                data = json.loads(sx.read_text(encoding="utf-8"))
                self.assertTrue(is_studiox(data))
                a, b = parse_csd(str(csd)), parse_layout(str(sx))
                self.assertEqual(_tree(b.root), _tree(a.root), csd.name)
                self.assertEqual(bool(a.animation), bool(b.animation), csd.name)
                if a.animation:
                    self.assertEqual(len(b.animation.timelines), len(a.animation.timelines), csd.name)
                self.assertEqual(b.animation_list, a.animation_list, csd.name)
        finally:
            shutil.rmtree(out, ignore_errors=True)


if __name__ == "__main__":
    unittest.main()
