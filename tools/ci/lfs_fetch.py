"""lfs_fetch.py — replace the Git LFS pointer files of the checkout by their content, without git-lfs.
For CI runners that have no git-lfs (the macOS runner): uses the GitLab LFS batch API with the job token
(CI_JOB_TOKEN; CI_SERVER_URL + CI_PROJECT_PATH give the LFS endpoint). Python 3 stdlib only.

  python3 tools/ci/lfs_fetch.py            (from the repo root, inside a GitLab CI job)
"""
import base64
import concurrent.futures
import json
import os
import subprocess
import sys
import urllib.request

POINTER_HEAD = b"version https://git-lfs"
BATCH = 100
WORKERS = 8


def pointers():
    files = subprocess.run(["git", "ls-files", "-z"], capture_output=True, check=True).stdout.split(b"\0")
    out = {}
    for f in files:
        if not f:
            continue
        path = f.decode("utf-8")
        try:
            if os.path.getsize(path) > 300:
                continue
            with open(path, "rb") as fh:
                data = fh.read()
        except OSError:
            continue
        if not data.startswith(POINTER_HEAD):
            continue
        oid = size = None
        for line in data.decode("utf-8", "replace").splitlines():
            if line.startswith("oid sha256:"):
                oid = line.split(":", 1)[1].strip()
            elif line.startswith("size "):
                size = int(line.split(" ", 1)[1])
        if oid and size is not None:
            out.setdefault(oid, {"size": size, "paths": []})["paths"].append(path)
    return out


def auth_header():
    token = os.environ.get("CI_JOB_TOKEN", "")
    if not token:
        sys.exit("lfs_fetch: CI_JOB_TOKEN is not set (run inside a GitLab CI job)")
    return "Basic " + base64.b64encode(("gitlab-ci-token:" + token).encode()).decode()


def lfs_url():
    server = os.environ.get("CI_SERVER_URL", "").rstrip("/")
    project = os.environ.get("CI_PROJECT_PATH", "")
    if not server or not project:
        sys.exit("lfs_fetch: CI_SERVER_URL / CI_PROJECT_PATH are not set")
    return "%s/%s.git/info/lfs/objects/batch" % (server, project)


def batch(url, auth, objs):
    body = json.dumps({"operation": "download", "transfers": ["basic"],
                       "objects": [{"oid": o, "size": s} for o, s in objs]}).encode()
    req = urllib.request.Request(url, data=body, method="POST", headers={
        "Accept": "application/vnd.git-lfs+json", "Content-Type": "application/vnd.git-lfs+json",
        "Authorization": auth})
    with urllib.request.urlopen(req, timeout=120) as r:
        return json.load(r).get("objects", [])


def download(obj, auth, entry):
    action = (obj.get("actions") or {}).get("download")
    if not action:
        return "missing %s: %s" % (obj.get("oid"), obj.get("error"))
    headers = dict(action.get("header") or {})
    headers.setdefault("Authorization", auth)
    req = urllib.request.Request(action["href"], headers=headers)
    with urllib.request.urlopen(req, timeout=300) as r:
        data = r.read()
    if len(data) != entry["size"]:
        return "size mismatch %s (%d != %d)" % (obj.get("oid"), len(data), entry["size"])
    for path in entry["paths"]:
        with open(path, "wb") as fh:
            fh.write(data)
    return None


def main():
    todo = pointers()
    if not todo:
        print("lfs_fetch: no LFS pointer in the checkout")
        return 0
    total = sum(len(e["paths"]) for e in todo.values())
    print("lfs_fetch: %d objects (%d files) to download" % (len(todo), total))
    url, auth = lfs_url(), auth_header()
    errors = []
    oids = list(todo.items())
    with concurrent.futures.ThreadPoolExecutor(WORKERS) as pool:
        for i in range(0, len(oids), BATCH):
            chunk = oids[i:i + BATCH]
            objs = batch(url, auth, [(o, e["size"]) for o, e in chunk])
            futures = [pool.submit(download, obj, auth, todo[obj["oid"]]) for obj in objs if obj.get("oid") in todo]
            for f in futures:
                err = f.result()
                if err:
                    errors.append(err)
            print("lfs_fetch: %d / %d" % (min(i + BATCH, len(oids)), len(oids)))
    if errors:
        print("lfs_fetch: %d errors, first: %s" % (len(errors), errors[:3]))
        return 1
    print("lfs_fetch: done")
    return 0


if __name__ == "__main__":
    sys.exit(main())
