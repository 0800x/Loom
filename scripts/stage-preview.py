"""Stage a public beta from matching, successful main builds. Never sign here."""
import hashlib
import json
from pathlib import Path
import re
import shutil
import subprocess
import tempfile

import release

REPO = "0800x/Loom"


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def api(path):
    return json.loads(subprocess.check_output(["gh", "api", f"repos/{REPO}/{path}"]))


def without_mac(config):
    return (config.get("excludedPlatforms") == ["macos"] and
            config["version"] == "0.8.4" and config["packages"] == 52781260684 and
            config["revision"] == "e5d03c26259581a9c80d1182707de8ef149faedf")


def verify_non_mac_jobs(run_id, revision):
    required = {
        "browser-mls",
        "desktop (ubuntu-24.04, linux, x64)",
        "desktop (windows-2022, windows, x64)",
        "node (linux, amd64)",
        "node (linux, arm64)",
        "node (windows, amd64)",
        "node-upgrade (ubuntu-24.04, amd64)",
        "node-upgrade (ubuntu-24.04-arm, arm64)",
        "preflight",
    }
    jobs = api(f"actions/runs/{run_id}/jobs?per_page=100")["jobs"]
    passed = {job["name"] for job in jobs if job["head_sha"] == revision and
              job["status"] == "completed" and job["conclusion"] == "success"}
    require(required <= passed, f"Missing successful jobs: {sorted(required - passed)}")


def check_run(workflow, run_id, revision, omit_mac=False):
    require(type(run_id) is int and run_id > 0, "Invalid run identifier")
    run = api(f"actions/runs/{run_id}")
    require(run["head_sha"] == revision and run["head_branch"] == "main" and
            run["event"] == "push" and (omit_mac or run["conclusion"] == "success") and
            run["head_repository"]["full_name"] == REPO and
            run["path"] == f".github/workflows/{workflow}.yml", f"Unexpected {workflow} source")


    if omit_mac:
        require(workflow == "packages", "Only the macOS package may be omitted")
        verify_non_mac_jobs(run_id, revision)


def file_hash(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def stage(config, dest):
    version, revision = config["version"], config["revision"]
    require(version == release.version()["version"] and re.fullmatch(r'\d+\.\d+\.\d+', version), "Wrong release version")
    require(re.fullmatch(r'[a-f0-9]{40}', revision), "Invalid revision")
    subprocess.run(["git", "merge-base", "--is-ancestor", revision, "HEAD"], check=True)
    require(not release.git("diff", "--name-only", revision, "HEAD", "--", "apps", "packages", "services", "tools", "native", "release/version.json"), "Code changed since build")
    for key in ("checks", "android", "packages"):
        check_run(key, config[key], revision, key == "packages" and without_mac(config))
    tree = release.git("rev-parse", revision + "^{tree}")
    prefix = f"Loom-{version}-"
    dest.mkdir()
    with tempfile.TemporaryDirectory() as work:
        root = Path(work)
        slugs = ("linux-x64", "windows-x64", "macos-x64", "macos-arm64",
                 "node-linux-amd64", "node-linux-arm64", "node-windows-amd64")
        if without_mac(config):
            slugs = tuple(slug for slug in slugs if not slug.startswith("macos-"))
        for slug in ("signed-android", *slugs):
            key = "android" if slug == "signed-android" else "packages"
            name = prefix + slug
            subprocess.run(["gh", "run", "download", str(config[key]), "--repo", REPO,
                            "--dir", str(root / name), "--name", name], check=True)
        android = root / (prefix + "signed-android")
        require(revision in (android / "BUILD.txt").read_text(), "Wrong Android revision")
        hashes = dict(line.split("  ", 1)[::-1] for line in (android / "SHA256SUMS").read_text().splitlines())
        for abi in ("arm64-v8a", "armeabi-v7a", "x86_64"):
            apk = android / (prefix + abi + ".apk")
            require(file_hash(apk) == hashes[apk.name], "APK digest mismatch")
            release.inspect_apk(apk, [abi])
            shutil.copyfile(apk, dest / apk.name)
        builds = []
        for slug in slugs:
            folder = root / (prefix + slug)
            build = json.loads((folder / "build-manifest.json").read_text())
            require(build["revision"] == revision and build["version"] == version and
                    build["tree"] == tree and build["product"] == "Loom" and
                    build["platform"] + "-" + build["architecture"] == slug and build["files"], "Wrong package source")
            audit = json.loads((folder / "identity-audit.json").read_text())
            require(audit["blocked"] == [] and len(build["files"]) > 1, "Missing or rejected payload")
            for item in build["files"]:
                name = item["name"]
                require(Path(name).name == name and name not in ("", ".", ".."), "Unexpected path")
                asset = folder / name
                require(not asset.is_symlink() and file_hash(asset) == item["sha256"] and
                        asset.stat().st_size == item["size"], "Package digest mismatch")
                if name == "identity-audit.json":
                    name = f"Loom-{slug}-identity-audit.json"
                require(name.startswith("Loom-") and not (dest / name).exists(), "Unexpected or duplicate asset")
                shutil.copyfile(asset, dest / name)
                item["name"] = name
            (dest / f"Loom-{slug}-build-manifest.json").write_text(json.dumps(build, indent=2) + "\n")
            builds.append(build)
        if config.get("upgradeArchives"):
            sums = Path(f"release/{version}-SHA256SUMS.txt")
            expected = dict(line.split("  ", 1)[::-1] for line in sums.read_text().splitlines())
            artifacts = api(f"actions/runs/{config['packages']}/artifacts")["artifacts"]
            for name in config["upgradeArchives"]:
                match = re.fullmatch(r"Loom-Node-[0-9.]+-Manager-[0-9.]+-linux-(amd64|arm64)\.zip", name)
                require(match and name in expected, "Unexpected upgrade archive")
                slug = prefix + "upgrade-linux-" + match.group(1)
                item, = [a for a in artifacts if a["name"] == slug and not a["expired"]]
                require(item["digest"] == "sha256:" + expected[name], "Unexpected upgrade build")
                with (dest / name).open("xb") as archive:
                    subprocess.run(["gh", "api", f"repos/{REPO}/actions/artifacts/{item['id']}/zip"],
                                   stdout=archive, check=True)
            for name, digest in expected.items():
                require(Path(name).name == name and file_hash(dest / name) == digest, "Candidate digest mismatch")
        (dest / "BUILD-MANIFEST.json").write_text(json.dumps({**config, "androidHashes": hashes, "builds": builds}, indent=2) + "\n")
        release.checksums(dest)


if __name__ == "__main__":
    stage(json.loads(Path("release/preview.json").read_text()), Path("preview-assets"))
