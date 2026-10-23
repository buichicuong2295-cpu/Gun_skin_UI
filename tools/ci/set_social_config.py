"""set_social_config.py <build_folder> <android|ios> — CI only (called by set_server_env.sh), before zunner build-godot:
writes the export configs of the social login plugins from the build folder (.build/<folder>/<os>/), so every market
APK / IPA gets its own ids (the JS client did the same from client_master/build/<name>/config.json "social"):

- addons/GodotFacebook/export.cfg [facebook] app_id / client_token / display_name
    <- config.json "social.facebook.id" / "social.facebook.token" / "app_name"
- addons/zps_firebase/export.cfg [firebase]
    google_services_json      <- res://.build/<folder>/android/google-services.json (when the file exists)
    google_service_info_plist <- res://.build/<folder>/ios/GoogleService-Info.plist (when the file exists)
    ios_client_id / ios_url_scheme <- config.json "social.google.ios_client_id" / "ios_url_scheme" (iOS ones; else the
    plugin reads CLIENT_ID / REVERSED_CLIENT_ID of the GoogleService-Info.plist)

A missing Facebook id leaves the key empty (the export warns, Facebook login fails gracefully at runtime).
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
FACEBOOK_CFG = os.path.join(ROOT, "addons", "GodotFacebook", "export.cfg")
FIREBASE_CFG = os.path.join(ROOT, "addons", "zps_firebase", "export.cfg")


def esc(value):
    return str(value).replace("\\", "\\\\").replace('"', '\\"')


def load(path):
    if not os.path.isfile(path):
        return {}
    with open(path, encoding="utf-8") as f:
        return json.load(f)


def write(path, text):
    with open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)


def main(argv):
    if len(argv) < 2:
        print(__doc__)
        return 1
    folder = argv[0].replace("\\", "/").strip("/")
    if folder.startswith(".build/"):
        folder = folder[len(".build/"):]
    os_name = argv[1]
    build_dir = os.path.join(ROOT, ".build", folder)
    cfg = load(os.path.join(build_dir, os_name, "config.json"))
    social = cfg.get("social", {}) or {}
    facebook = social.get("facebook", {}) or {}
    google = social.get("google", {}) or {}

    app_id = str(facebook.get("id", "") or "")
    token = str(facebook.get("token", "") or "")
    if not app_id or not token:
        print("WARN: .build/%s/%s/config.json has no social.facebook id / token: Facebook login is off" % (folder, os_name))
    write(FACEBOOK_CFG, (
        "; written by tools/ci/set_social_config.py from .build/%s/%s/config.json \"social.facebook\"\n"
        "[facebook]\napp_id = \"%s\"\nclient_token = \"%s\"\ndisplay_name = \"%s\"\n"
    ) % (folder, os_name, esc(app_id), esc(token), esc(cfg.get("app_name", ""))))
    print("addons/GodotFacebook/export.cfg: app_id %s" % (app_id or "(none)"))

    lines = ["; written by tools/ci/set_social_config.py from .build/%s/" % folder, "[firebase]"]
    gs_json = os.path.join(build_dir, "android", "google-services.json")
    if os.path.isfile(gs_json):
        lines.append('google_services_json = "res://.build/%s/android/google-services.json"' % folder)
    elif os_name == "android":
        print("WARN: no .build/%s/android/google-services.json: Google login is off" % folder)
    gs_plist = os.path.join(build_dir, "ios", "GoogleService-Info.plist")
    if os.path.isfile(gs_plist):
        lines.append('google_service_info_plist = "res://.build/%s/ios/GoogleService-Info.plist"' % folder)
    elif os_name == "ios":
        print("WARN: no .build/%s/ios/GoogleService-Info.plist: Firebase / Google login is off" % folder)
    if google.get("ios_client_id"):
        lines.append('ios_client_id = "%s"' % esc(google["ios_client_id"]))
    if google.get("ios_url_scheme"):
        lines.append('ios_url_scheme = "%s"' % esc(google["ios_url_scheme"]))
    write(FIREBASE_CFG, "\n".join(lines) + "\n")
    print("addons/zps_firebase/export.cfg:\n  " + "\n  ".join(lines[2:]))
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
