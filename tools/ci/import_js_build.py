"""import_js_build.py — make the Godot build folders (.build/<name>/android, .build/<name>/ios) from the JS client's
build folders, so every market / environment APK and IPA of the JS client has its Godot twin.

  python tools/ci/import_js_build.py release dev1 br_release ...     (names of client_master/build/<name>)
  python tools/ci/import_js_build.py --all                            (every JS build folder with icons)

Android: client_master/build/<name>/ (config.json, version.json, icons/, google-services.json) +
client_master/build/build.keystore / keystore_info.json (one keystore for all the apps, as JS).
iOS: client/build/ (branch master_ios) <name>_ios_portal | <name>_ios_cdn | <name>_ios, or for the VN folders
release -> release_ios_portal, dev* -> dev_ios_portal; only when its config.json has ios.team_id (like JS).
The market (config_env.json "Market", read by GC.setMarket) comes from config.json "country".
"""
import json
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
JS = os.path.normpath(os.path.join(ROOT, "..", "client_master", "build"))
JS_IOS = os.path.normpath(os.path.join(ROOT, "..", "client", "build"))
OUT = os.path.join(ROOT, ".build")
# JS config.json "country" -> LangsConfig countryCode (when they differ)
COUNTRY_TO_MARKET = {"inter": "gl"}
# the Godot CDN (zunner pack-godot): one folder per build, next to the JS CDN folder
CDN_SUFFIX = "_godot"


def load(path):
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def dump(obj, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        json.dump(obj, f, ensure_ascii=False, indent=2)
        f.write("\n")


def copytree(src, dst):
    if os.path.isdir(src):
        if os.path.isdir(dst):
            shutil.rmtree(dst)
        shutil.copytree(src, dst)


def market_of(cfg, name):
    country = str(cfg.get("country", "") or "").lower()
    if country in COUNTRY_TO_MARKET:
        return COUNTRY_TO_MARKET[country]
    if country:
        return country
    return name.split("_")[0] if "_" in name else "vn"


def ios_source(name):
    candidates = [name + "_ios_portal", name + "_ios_cdn", name + "_ios"]
    if name == "release":
        candidates.insert(0, "release_ios_portal")
    elif name.startswith("dev"):
        candidates.insert(0, "dev_ios_portal")
    for c in candidates:
        path = os.path.join(JS_IOS, c)
        if os.path.isfile(os.path.join(path, "config.json")):
            return path
    return None


def cdn_json(js_cdn, preset):
    remote = str(js_cdn.get("remote", "")).rstrip("/")
    return {"remote": remote + CDN_SUFFIX if remote else "", "project_cdn": "ica",
            "godot": {"project_path": ".", "preset": preset}}


def import_android(name):
    src = os.path.join(JS, name)
    cfg = load(os.path.join(src, "config.json"))
    ver = load(os.path.join(src, "version.json")) if os.path.isfile(os.path.join(src, "version.json")) else {}
    android = cfg.get("android", {})
    if not android.get("package_name"):
        print("  skip android: no android.package_name")
        return False
    dst = os.path.join(OUT, name, "android")
    os.makedirs(dst, exist_ok=True)
    v = ver.get("android", {})
    market = market_of(cfg, name)
    out = {
        "preset": "Android",
        "package_name": android["package_name"],
        "app_name": cfg.get("name", "ICA"),
        "version_name": str(v.get("version_name", "1.0")),
        "version_code": int(v.get("version_code", 1)),
        "country_code": market,
        "apk_name_tag": "",
        "changelog": "Godot build " + name,
        "market": market,
        "android": {
            "package_name": android["package_name"],
            # Firebase / FCM / Crashlytics plugins are not in the Godot client yet
            "use_fcm": False,
            "use_crashlytics": False,
            "use_firebase_analytics": False,
            # armeabi-v7a for 32-bit Android builds (Galaxy A10 ...): bin/android has our arm32 Spine build
            "app_abi": ["armeabi-v7a", "arm64-v8a"],
        },
        "tracker": cfg.get("tracker", {}),
        "social": cfg.get("social", {}),
        "is_landscape": bool(cfg.get("is_landscape", False)),
        "country": market,
    }
    dump(out, os.path.join(dst, "config.json"))
    dump({"android": v, "message": "Godot build " + name}, os.path.join(dst, "version.json"))
    js_cdn = load(os.path.join(src, "cdn.json")) if os.path.isfile(os.path.join(src, "cdn.json")) else {}
    dump(cdn_json(js_cdn, "Android"), os.path.join(dst, "cdn.json"))
    copytree(os.path.join(src, "icons"), os.path.join(dst, "icons"))
    if os.path.isfile(os.path.join(src, "google-services.json")):
        shutil.copy(os.path.join(src, "google-services.json"), os.path.join(dst, "google-services.json"))
    os.makedirs(os.path.join(dst, "keystore"), exist_ok=True)
    shutil.copy(os.path.join(JS, "build.keystore"), os.path.join(dst, "keystore", "build.keystore"))
    shutil.copy(os.path.join(JS, "keystore_info.json"), os.path.join(dst, "keystore", "keystore_info.json"))
    print("  android: %s (%s, market %s, v%s / %s)" % (android["package_name"], out["app_name"], market,
        out["version_name"], out["version_code"]))
    return True


def import_ios(name):
    src = ios_source(name)
    if src is None:
        print("  skip ios: no iOS build folder in client/build")
        return False
    cfg = load(os.path.join(src, "config.json"))
    ios = cfg.get("ios", {})
    if not ios.get("team_id"):
        print("  skip ios: no ios.team_id (%s)" % os.path.basename(src))
        return False
    ver = load(os.path.join(src, "version.json")).get("ios", {}) if os.path.isfile(os.path.join(src, "version.json")) else {}
    dst = os.path.join(OUT, name, "ios")
    os.makedirs(dst, exist_ok=True)
    market = market_of(cfg, name)
    out = {
        "preset": "iOS",
        "bundle_id": ios.get("bundle_name", ""),
        "team_index": int(ios.get("team_id", 1)),
        "app_name": cfg.get("name", "ICA"),
        "app_version": str(ver.get("version_name", "1.0")),
        "build_version": str(ver.get("version_code", 1)),
        "testflight": True,
        "changelog": "Godot build " + name,
        "market": market,
        "country": market,
        # Facebook app id / token + Google iOS client (tools/ci/set_social_config.py -> the plugins' export.cfg)
        "social": cfg.get("social", {}),
    }
    dump(out, os.path.join(dst, "config.json"))
    dump({"ios": ver, "message": "Godot build " + name}, os.path.join(dst, "version.json"))
    js_cdn = load(os.path.join(src, "cdn.json")) if os.path.isfile(os.path.join(src, "cdn.json")) else {}
    dump(cdn_json(js_cdn, "iOS"), os.path.join(dst, "cdn.json"))
    copytree(os.path.join(src, "icons"), os.path.join(dst, "icons"))
    if os.path.isfile(os.path.join(src, "GoogleService-Info.plist")):
        shutil.copy(os.path.join(src, "GoogleService-Info.plist"), os.path.join(dst, "GoogleService-Info.plist"))
    print("  ios: %s team %s (from %s, v%s / %s)" % (out["bundle_id"], out["team_index"], os.path.basename(src),
        out["app_version"], out["build_version"]))
    return True


def main(argv):
    if not argv:
        print(__doc__)
        return 1
    names = argv
    if argv == ["--all"]:
        names = sorted(d for d in os.listdir(JS) if os.path.isdir(os.path.join(JS, d, "icons")))
    for name in names:
        if not os.path.isfile(os.path.join(JS, name, "config.json")):
            print("%s: no client_master/build/%s/config.json" % (name, name))
            continue
        print(name)
        import_android(name)
        import_ios(name)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
