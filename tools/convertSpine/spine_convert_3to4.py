#!/usr/bin/env python3
"""
Convert Spine JSON from 3.7/3.8 format to 4.2 format.

Main changes:
  1. skins: object {"name": {slot: {attach: props}}} -> array [{"name": "name", "attachments": {slot: {attach: props}}}]
  2. skeleton.spine: update version string to 4.2
  3. bones: "transform" field -> "inherit" (4.2 rename)
  4. attachments: "type": "skinnedmesh" -> "type": "mesh" (3.8+ unified)
  5. attachments: "type": "weightedmesh" -> "type": "mesh" (legacy alias)

Usage:
  python spine_convert_3to4.py input.json                    # prints to stdout
  python spine_convert_3to4.py input.json -o output.json     # writes to file
  python spine_convert_3to4.py input.json --inplace          # overwrites input
  python spine_convert_3to4.py --batch dir/                  # convert all .json in dir recursively
"""

import json
import sys
import os
import argparse
import copy


TARGET_VERSION = "4.2.0"


def is_spine_json(data: dict) -> bool:
    return isinstance(data, dict) and "skeleton" in data and "spine" in data.get("skeleton", {})


def get_spine_version(data: dict) -> str:
    return data.get("skeleton", {}).get("spine", "")


def convert_skins(skins_obj: dict) -> list:
    """Convert skins from 3.7 object format to 4.x array format."""
    skins_array = []
    for skin_name, skin_data in skins_obj.items():
        skin_entry = {
            "name": skin_name,
            "attachments": skin_data
        }
        skins_array.append(skin_entry)
    return skins_array


def convert_attachment_types(skins) -> None:
    """Convert deprecated attachment types: skinnedmesh/weightedmesh -> mesh."""
    if isinstance(skins, list):
        for skin in skins:
            attachments = skin.get("attachments", {})
            _fix_attachment_types(attachments)
    elif isinstance(skins, dict):
        for skin_name, skin_data in skins.items():
            _fix_attachment_types(skin_data)


def _fix_attachment_types(attachments: dict) -> None:
    for slot_name, slot_attachments in attachments.items():
        for attach_name, attach_data in slot_attachments.items():
            if isinstance(attach_data, dict):
                atype = attach_data.get("type", "")
                if atype in ("skinnedmesh", "weightedmesh"):
                    attach_data["type"] = "mesh"


def convert_bones(bones: list) -> None:
    """Rename bone 'transform' field to 'inherit' (4.2 change)."""
    for bone in bones:
        if "transform" in bone:
            bone["inherit"] = bone.pop("transform")


# Two-value bone timeline types
TWO_VALUE_BONE_TIMELINES = {"translate", "scale", "shear"}


def _get_values(kf: dict, timeline_type: str, defaults: dict) -> list:
    """Extract component values from a keyframe based on timeline type."""
    if timeline_type == "rotate":
        return [kf.get("value", defaults.get("value", 0))]
    elif timeline_type in TWO_VALUE_BONE_TIMELINES:
        dx = defaults.get("x", 1 if timeline_type == "scale" else 0)
        dy = defaults.get("y", 1 if timeline_type == "scale" else 0)
        return [kf.get("x", dx), kf.get("y", dy)]
    elif timeline_type == "rgba":
        color_hex = kf.get("color", "ffffffff")
        r = int(color_hex[0:2], 16) / 255.0
        g = int(color_hex[2:4], 16) / 255.0
        b = int(color_hex[4:6], 16) / 255.0
        a = int(color_hex[6:8], 16) / 255.0
        return [r, g, b, a]
    elif timeline_type == "deform":
        # 4.x deform curve interpolates a 0..1 percentage
        return [None]
    elif timeline_type == "ik":
        return [kf.get("mix", 1), kf.get("softness", 0)]
    elif timeline_type == "pathmix":
        return [kf.get("mixRotate", 1), kf.get("mixX", 1), kf.get("mixY", kf.get("mixX", 1))]
    elif timeline_type == "transform":
        return [kf.get(k, 1) for k in ("mixRotate", "mixX", "mixY", "mixScaleX", "mixScaleY", "mixShearY")]
    return [kf.get("value", 0)]


def convert_curves_normalized_to_absolute(keyframes: list, timeline_type: str) -> None:
    """Convert bezier curves from 3.x normalized [0,1] to 4.x absolute coordinates.

    Spine 3.x: curve = [cx1, cy1, cx2, cy2] where all values are normalized 0-1.
      cx1/cx2 = fraction of time range, cy1/cy2 = fraction of value range.
    Spine 4.x: curve = [cx1, cy1, cx2, cy2, ...] where values are absolute.
      cx = actual time coordinate, cy = actual value coordinate.

    For multi-value timelines (scale/translate/shear: 2 components, color: 4 components),
    Spine 3.x shared one curve for all components. Spine 4.x needs separate curve per component.
    """
    defaults = {}
    if timeline_type == "scale":
        defaults = {"x": 1, "y": 1}

    for i in range(len(keyframes) - 1):
        kf = keyframes[i]
        next_kf = keyframes[i + 1]

        curve = kf.get("curve")
        if not isinstance(curve, list) or len(curve) != 4:
            continue  # "stepped" or no curve — skip

        # Normalized bezier handles from 3.x
        ncx1, ncy1, ncx2, ncy2 = curve

        time1 = kf.get("time", 0)
        time2 = next_kf.get("time", 0)

        vals1 = _get_values(kf, timeline_type, defaults)
        vals2 = _get_values(next_kf, timeline_type, defaults)

        # Build absolute curve array: 4 values per component
        abs_curve = []
        for comp_idx in range(len(vals1)):
            v1 = vals1[comp_idx]
            v2 = vals2[comp_idx]
            if v1 is None:  # deform: percentage 0..1
                v1, v2 = 0.0, 1.0
            # Convert normalized → absolute
            abs_cx1 = time1 + (time2 - time1) * ncx1
            abs_cy1 = v1 + (v2 - v1) * ncy1
            abs_cx2 = time1 + (time2 - time1) * ncx2
            abs_cy2 = v1 + (v2 - v1) * ncy2
            abs_curve.extend([abs_cx1, abs_cy1, abs_cx2, abs_cy2])

        kf["curve"] = abs_curve

    # Last keyframe never has a meaningful curve (nothing to interpolate to)
    # but clean up just in case
    if keyframes and isinstance(keyframes[-1].get("curve"), list):
        del keyframes[-1]["curve"]


def convert_animations(animations: dict) -> None:
    """Convert animation timelines from 3.x to 4.x format."""
    for anim_name, anim_data in animations.items():
        # Convert bone timelines
        if "bones" in anim_data:
            for bone_name, timelines in anim_data["bones"].items():
                for timeline_type, keyframes in timelines.items():
                    if isinstance(keyframes, list):
                        # rotate: "angle" -> "value"
                        if timeline_type == "rotate":
                            for kf in keyframes:
                                if "angle" in kf:
                                    kf["value"] = kf.pop("angle")
                        # Convert curves from normalized to absolute
                        convert_curves_normalized_to_absolute(keyframes, timeline_type)

        # Convert slot timelines
        if "slots" in anim_data:
            for slot_name, timelines in anim_data["slots"].items():
                # Rename "color" -> "rgba" (4.0 change)
                if "color" in timelines:
                    timelines["rgba"] = timelines.pop("color")
                # Convert color curves
                if "rgba" in timelines and isinstance(timelines["rgba"], list):
                    convert_curves_normalized_to_absolute(timelines["rgba"], "rgba")

        # Deform: 3.x deform/{skin}/{slot}/{attachment}: [keys]
        #      -> 4.1+ attachments/{skin}/{slot}/{attachment}: {"deform": [keys]}
        if "deform" in anim_data:
            deform = anim_data.pop("deform")
            for skin in deform.values():
                for slot in skin.values():
                    for attach_name, keyframes in slot.items():
                        if isinstance(keyframes, list):
                            convert_curves_normalized_to_absolute(keyframes, "deform")
                            slot[attach_name] = {"deform": keyframes}
            anim_data["attachments"] = deform

        # IK: curve covers 2 values in 4.x (mix, softness)
        if "ik" in anim_data:
            for keyframes in anim_data["ik"].values():
                if isinstance(keyframes, list):
                    convert_curves_normalized_to_absolute(keyframes, "ik")

        # Transform constraint: rotateMix/translateMix/scaleMix/shearMix -> mixRotate/mixX,mixY/...
        if "transform" in anim_data:
            for keyframes in anim_data["transform"].values():
                if isinstance(keyframes, list):
                    for kf in keyframes:
                        _rename_transform_mix(kf)
                    convert_curves_normalized_to_absolute(keyframes, "transform")

        # Path constraint: "paths" -> "path"; position/spacing keys -> "value";
        # mix rotateMix/translateMix -> mixRotate/mixX/mixY
        if "paths" in anim_data:
            paths = anim_data.pop("paths")
            for timelines in paths.values():
                for key in ("position", "spacing"):
                    for kf in timelines.get(key, []):
                        if key in kf:
                            kf["value"] = kf.pop(key)
                    if key in timelines:
                        convert_curves_normalized_to_absolute(timelines[key], key)
                if "mix" in timelines:
                    for kf in timelines["mix"]:
                        _rename_path_mix(kf)
                    convert_curves_normalized_to_absolute(timelines["mix"], "pathmix")
            anim_data["path"] = paths


def _rename_path_mix(obj: dict) -> None:
    if "rotateMix" in obj:
        obj["mixRotate"] = obj.pop("rotateMix")
    if "translateMix" in obj:
        v = obj.pop("translateMix")
        obj["mixX"] = v
        obj["mixY"] = v


def _rename_transform_mix(obj: dict) -> None:
    _rename_path_mix(obj)
    if "scaleMix" in obj:
        v = obj.pop("scaleMix")
        obj["mixScaleX"] = v
        obj["mixScaleY"] = v
    if "shearMix" in obj:
        obj["mixShearY"] = obj.pop("shearMix")


def convert_constraints(data: dict) -> None:
    """Rename 3.x constraint mix fields in setup data to 4.x names."""
    for c in data.get("transform", []):
        _rename_transform_mix(c)
    for c in data.get("path", []):
        _rename_path_mix(c)


def convert_linked_meshes(skins) -> None:
    """linkedmesh "deform" flag was renamed to "timelines" in 3.8+."""
    for skin in skins:
        for slot in skin.get("attachments", {}).values():
            for attach in slot.values():
                if isinstance(attach, dict) and attach.get("type") == "linkedmesh" and "deform" in attach:
                    attach["timelines"] = attach.pop("deform")


def convert(data: dict) -> dict:
    """Convert a Spine 3.x JSON dict to 4.2 format."""
    result = copy.deepcopy(data)

    # 1. Update version
    if "skeleton" in result:
        old_ver = result["skeleton"].get("spine", "unknown")
        result["skeleton"]["spine"] = TARGET_VERSION
        # Remove hash since it won't match after conversion
        result["skeleton"].pop("hash", None)

    # 2. Convert skins (object -> array)
    if "skins" in result and isinstance(result["skins"], dict):
        result["skins"] = convert_skins(result["skins"])

    # 3. Fix attachment types in skins
    if "skins" in result:
        convert_attachment_types(result["skins"])

    # 4. Convert bone 'transform' -> 'inherit'
    if "bones" in result:
        convert_bones(result["bones"])

    # 4b. Constraint mix renames + linkedmesh flag
    convert_constraints(result)
    if "skins" in result:
        convert_linked_meshes(result["skins"])

    # 5. Convert animation timelines (rotate angle->value, deform->attachments)
    if "animations" in result:
        convert_animations(result["animations"])

    return result


def process_file(input_path: str, output_path: str = None, inplace: bool = False) -> bool:
    """Process a single file. Returns True if converted."""
    with open(input_path, "r", encoding="utf-8") as f:
        try:
            data = json.load(f)
        except json.JSONDecodeError as e:
            print(f"  SKIP {input_path}: invalid JSON ({e})", file=sys.stderr)
            return False

    if not is_spine_json(data):
        print(f"  SKIP {input_path}: not a Spine JSON", file=sys.stderr)
        return False

    old_ver = get_spine_version(data)
    if old_ver.startswith("4."):
        print(f"  SKIP {input_path}: already v{old_ver}")
        return False

    result = convert(data)

    out = output_path if output_path else (input_path if inplace else None)
    json_str = json.dumps(result, ensure_ascii=False)

    if out:
        with open(out, "w", encoding="utf-8", newline="\n") as f:
            f.write(json_str)
        # Rename .json -> .spine-json for Godot spine plugin compatibility
        if out.endswith(".json"):
            spine_json_path = out[:-5] + ".spine-json"
            os.replace(out, spine_json_path)
            print(f"  OK {input_path} (v{old_ver} -> v{TARGET_VERSION}) -> {spine_json_path}")
        else:
            print(f"  OK {input_path} (v{old_ver} -> v{TARGET_VERSION}) -> {out}")
    else:
        print(json_str)

    return True


def batch_convert(directory: str, output_dir: str = None, inplace: bool = False) -> None:
    """Recursively convert all Spine JSON files in a directory."""
    count = 0
    for root, dirs, files in os.walk(directory):
        for fname in files:
            if not fname.endswith(".json"):
                continue
            input_path = os.path.join(root, fname)

            if output_dir:
                rel = os.path.relpath(input_path, directory)
                out_path = os.path.join(output_dir, rel)
                os.makedirs(os.path.dirname(out_path), exist_ok=True)
            else:
                out_path = input_path if inplace else None

            if process_file(input_path, out_path, inplace=False):
                count += 1

    print(f"\nConverted {count} file(s).")


def main():
    parser = argparse.ArgumentParser(description="Convert Spine 3.x JSON to 4.2 format")
    parser.add_argument("input", help="Input .json file or directory (with --batch)")
    parser.add_argument("-o", "--output", help="Output file path")
    parser.add_argument("--inplace", action="store_true", help="Overwrite input file")
    parser.add_argument("--batch", action="store_true", help="Recursively convert all .json in directory")
    parser.add_argument("--output-dir", help="Output directory for batch mode")

    args = parser.parse_args()

    if args.batch:
        if not os.path.isdir(args.input):
            print(f"Error: {args.input} is not a directory", file=sys.stderr)
            sys.exit(1)
        batch_convert(args.input, args.output_dir, args.inplace)
    else:
        if not os.path.isfile(args.input):
            print(f"Error: {args.input} not found", file=sys.stderr)
            sys.exit(1)
        process_file(args.input, args.output, args.inplace)


if __name__ == "__main__":
    main()
