#!/usr/bin/python3
"""Capture configuration and unversioned software lists; publish monthly dated snapshots."""
import argparse
import configparser
import concurrent.futures
from datetime import datetime
import fcntl
import hashlib
import json
import os
from pathlib import Path, PurePosixPath
import re
import shutil
import stat
import subprocess
import sys
import tarfile
import tempfile
import urllib.error
import urllib.request
from zoneinfo import ZoneInfo

REPO = Path(__file__).resolve().parents[1]
HOME = Path.home()
STATE = HOME / ".local/state/sys-proxy"
HELPER = Path("/usr/local/libexec/sys-proxy-export-system")
PRIVATE = re.compile(rb"(?m)^[ \t]*-----BEGIN (?:[A-Z0-9 ]*PRIVATE KEY|PGP PRIVATE KEY BLOCK)-----[ \t]*\r?$")
POLICY = json.loads((REPO / "config/policy.json").read_text())
HEAVY_CONFIG = {"Codex", "Electron", "Code - OSS", "dconf", "falkon"}
SKIP_DIRS = {".git", "__pycache__", "node_modules", "Cache", "Code Cache", "GPUCache", "ShaderCache", "DawnCache", "logs", "History", "workspaceStorage", "globalStorage", "crashpad", "Crash Reports", "backups"}
SKIP_FILES = {"auth.json", "cookies.sqlite", "logins.json", "key4.db", "cert9.db", "places.sqlite", "favicons.sqlite", "webappsstore.sqlite", "permissions.sqlite", "Cookies", "Login Data", "Web Data", "SingletonCookie", "SingletonLock", "SingletonSocket", "sessionstore.jsonlz4", "cached_layouts"}


def run(args, *, check=True, timeout=90, **kwargs):
    return subprocess.run(args, check=check, timeout=timeout, text=True, **kwargs)


def git(*args, **kwargs):
    return run(["git", "-C", str(REPO), *args], **kwargs)


def json_write(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary=path.with_name(path.name+'.tmp')
    temporary.write_text(json.dumps(value, ensure_ascii=False, indent=2) + "\n")
    temporary.replace(path)


def current_date():
    return datetime.now(ZoneInfo(POLICY["timezone"]))


def due(last_month, now):
    return last_month != now.strftime("%Y-%m")


def require_private():
    remote = git("remote", "get-url", "origin", capture_output=True).stdout.strip()
    if remote != POLICY["remote"]:
        raise RuntimeError("Origin changed; refusing to upload sensitive configuration to a different destination")
    git("ls-remote", "origin", stdout=subprocess.DEVNULL, timeout=35)
    # A successful authenticated SSH read plus unauthenticated API 404 verifies a private repo.
    request = urllib.request.Request("https://api.github.com/repos/" + POLICY["repository"],
                                     headers={"Accept": "application/vnd.github+json", "User-Agent": "sys-proxy-snapshot"})
    try:
        with urllib.request.urlopen(request, timeout=20) as response:
            info = json.load(response)
        if not info.get("private", False):
            raise RuntimeError("Repository is PUBLIC. Refusing to upload plaintext configuration")
    except urllib.error.HTTPError as error:
        if error.code != 404:
            raise RuntimeError("Cannot verify repository privacy (HTTP " + str(error.code) + ")") from None
        error.close()


def capture_home(stage):
    records, excluded = [], []
    def copy(source, relative):
        try:
            st = source.lstat()
            if source.is_symlink():
                target = os.readlink(source)
                destination = stage / "home" / relative
                destination.parent.mkdir(parents=True, exist_ok=True)
                destination.symlink_to(target)
                records.append({"path": str(relative), "type": "symlink", "target": target, "mode": 0o777})
                return
            if not source.is_file(): return
            if st.st_size > POLICY["max_file_bytes"]:
                excluded.append({"path": str(relative), "reason": "exceeds 45 MiB", "bytes": st.st_size}); return
            data = source.read_bytes()
            if PRIVATE.search(data):
                excluded.append({"path": str(relative), "reason": "private identity key"}); return
            destination = stage / "home" / relative
            destination.parent.mkdir(parents=True, exist_ok=True)
            destination.write_bytes(data); destination.chmod(stat.S_IMODE(st.st_mode))
            records.append({"path": str(relative), "type": "file", "mode": stat.S_IMODE(st.st_mode),
                            "bytes": len(data), "sha256": hashlib.sha256(data).hexdigest()})
        except OSError as error:
            excluded.append({"path": str(relative), "reason": type(error).__name__})
    def tree(relative):
        root = HOME / relative
        if root.is_symlink() or root.is_file(): copy(root, Path(relative)); return
        if not root.is_dir(): return
        for directory, dirs, files in os.walk(root, followlinks=False):
            dirs[:] = sorted(d for d in dirs if d not in SKIP_DIRS and not d.startswith("sessionstore"))
            if Path(directory)==HOME/'.local/share/fcitx5/rime' and 'build' in dirs:
                dirs.remove('build')
                excluded.append({'path':'.local/share/fcitx5/rime/build','reason':'compiled Rime indexes; regenerated from captured dictionaries and schemas'})
            for d in list(dirs):
                p = Path(directory) / d
                if p.is_symlink(): copy(p, p.relative_to(HOME)); dirs.remove(d)
            for name in sorted(files):
                p = Path(directory) / name
                if (name in SKIP_FILES or name.endswith((".bak", ".old", ".log", ".pyc", "-wal", "-shm"))
                        or name.startswith((".history", "sessionstore"))):
                    excluded.append({"path": str(p.relative_to(HOME)), "reason": "login/history/cache/backup"}); continue
                copy(p, p.relative_to(HOME))
    dots = [".zshrc", ".zshenv", ".zprofile", ".zlogin", ".p10k.zsh", ".bashrc", ".bash_profile", ".bash_logout", ".profile", ".xinitrc", ".Xclients", ".dmrc", ".gitconfig", ".curlrc", ".wgetrc", ".npmrc", ".dir_colors", ".pam_environment", ".gtkrc-2.0", ".xprofile", ".Xresources"]
    for name in dots:
        if (HOME / name).is_file(): copy(HOME / name, Path(name))
    for p in sorted((HOME / ".config").iterdir()):
        if p.name not in HEAVY_CONFIG: tree(str(p.relative_to(HOME)))
    for name in [".local/bin", ".local/share/applications", ".local/share/fonts", ".local/share/themes", ".local/share/icons", ".local/share/icc", ".local/share/konsole", ".local/share/fcitx5", ".themes", ".icons", ".fonts", "Pictures/DeskTop", ".ssh/config", ".ssh/known_hosts", ".cargo/config.toml", ".codex/config.toml", ".codex/AGENTS.md", ".codex/rules", ".codex/skills", ".config/Code - OSS/User/settings.json", ".config/Code - OSS/User/keybindings.json", ".config/Code - OSS/User/snippets", ".config/Code - OSS/User/profiles", ".config/calibre/gui.json", ".config/calibre/gui.py.json", ".config/calibre/global.py.json", ".config/calibre/tweaks.json"]:
        tree(name)
    # Profile data is intentionally limited to preferences and extensions, never login stores/history.
    browser = HOME / ".mozilla/firefox"
    for name in ("profiles.ini", "installs.ini"): tree(str(Path(".mozilla/firefox") / name))
    if browser.exists():
        for profile in browser.iterdir():
            if profile.is_dir():
                for name in ("prefs.js", "user.js", "chrome", "extensions", "containers.json", "handlers.json", "search.json.mozlz4"):
                    tree(str((profile / name).relative_to(HOME)))
    dsh = HOME / ".dsh"
    if dsh.exists():
        for p in dsh.iterdir():
            if p.is_file() and not any(s in p.name.lower() for s in ("history", "session", "auth", "log")): tree(str(p.relative_to(HOME)))
        profiles = []
        for p in (dsh / "profiles").glob("*/package.json"):
            try:
                data = json.loads(p.read_text())
                profiles.append({"name": p.parent.name, "packages": sorted(data.get("dependencies", {}))})
            except (OSError, ValueError): pass
        json_write(stage / "inventory/dsh-profiles.json", profiles)
    for name in (".zsh", ".oh-my-zsh", ".zsh-syntax-highlighting", ".zsh-autosuggestions"): tree(name)
    for name in (".config/Codex/Preferences", ".config/Electron/Preferences"):
        tree(name)
    for p in (HOME / '.config/falkon').rglob('*.ini'):
        tree(str(p.relative_to(HOME)))
    for name in ('config.toml','linux-features/features.json'):
        tree(str(Path('codex-desktop-linux')/name))
    for p in (HOME/'.var/app').glob('*/config'):
        tree(str(p.relative_to(HOME)))
    json_write(stage / "metadata/home-files.json", records)
    excluded += [{"path": x, "reason": "excluded identity/login/user-data store"} for x in (".ssh/*private-keys*", ".gnupg", ".codex/auth.json", ".local/share/keyrings", "browser cookies/passwords/history", "project source code and virtual environments", "downloads, documents, caches and package binaries")]
    json_write(stage / "metadata/home-excluded.json", excluded)


def collect_inventory(stage):
    dest = stage / "inventory"; dest.mkdir(exist_ok=True)
    commands = {
        "packages-all-names": ["pacman", "-Qq"],
        "packages-explicit-native": ["pacman", "-Qqen"], "packages-explicit-foreign": ["pacman", "-Qqem"],
        "packages-native": ["pacman", "-Qqn"], "packages-foreign": ["pacman", "-Qqm"],
        "packages-dependencies": ["pacman", "-Qqd"], "packages-orphans": ["pacman", "-Qdtq"],
        "user-unit-files": ["systemctl", "--user", "list-unit-files", "--no-pager", "--no-legend"],
        "user-enabled-services": ["systemctl", "--user", "list-unit-files", "--state=enabled", "--no-pager", "--no-legend"],
        "rust-components": [str(HOME / ".cargo/bin/rustup"), "component", "list", "--installed"],
        "rust-targets": [str(HOME / ".cargo/bin/rustup"), "target", "list", "--installed"],
        "vscode-extensions": ["code", "--list-extensions"],
        "flatpak-apps": ["flatpak", "list", "--app", "--columns=application,branch,arch,origin,installation"],
        "flatpak-remotes": ["flatpak", "remotes", "--columns=name,url,options"],
        "pipx": ["pipx", "list", "--short"], "python-package-names": ["python3", "-m", "pip", "list", "--format=freeze"],
    }
    def collect(item):
        name, args = item
        try:
            p = run(args, check=False, capture_output=True, timeout=60)
            stdout = p.stdout
            if name == "python-package-names": stdout = "\n".join(x.split("==")[0].split(" @ ")[0] for x in stdout.splitlines()) + "\n"
            if name == "pipx": stdout = "\n".join(x.split()[0] for x in stdout.splitlines() if x.split()) + "\n"
            return name, {"command": args, "returncode": p.returncode, "stdout": stdout, "stderr": p.stderr}
        except (OSError, subprocess.TimeoutExpired) as error:
            return name, {"command": args, "unavailable": type(error).__name__}
    with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
        for name, result in pool.map(collect, commands.items()):
            json_write(dest / (name + ".json"), result)
            if "stdout" in result: (dest / (name + ".txt")).write_text(result["stdout"])
    try:
        p = run(["dconf", "dump", "/"], capture_output=True)
        (dest / "dconf.ini").write_text(p.stdout)
    except (OSError, subprocess.SubprocessError): pass
    npm = []
    for base in (HOME / ".npm-global/lib/node_modules", Path("/usr/local/lib/node_modules")):
        for p in sorted([*base.glob("*/package.json"), *base.glob("@*/*/package.json")]):
            try:
                d = json.loads(p.read_text()); npm.append({"name": d["name"], "prefix": str(base.parents[1])})
            except (OSError, ValueError, KeyError): pass
    json_write(dest / "npm-global.json", npm)
    apps = []
    for root in (Path("/usr/share/applications"), HOME / ".local/share/applications"):
        for p in sorted(root.glob("*.desktop")):
            cp = configparser.ConfigParser(interpolation=None, strict=False)
            try:
                cp.read(p); section = cp["Desktop Entry"]
                apps.append({"file": str(p), **{k: section.get(k, "") for k in ("Name", "Exec", "Type", "Hidden", "NoDisplay", "Categories")}})
            except (configparser.Error, KeyError): pass
    json_write(dest / "applications.json", apps)
    (dest / "applications.tsv").write_text("Name\tCommand\tDesktop file\n" + "".join("\t".join(str(a.get(k, "")).replace("\t", " ") for k in ("Name", "Exec", "file")) + "\n" for a in apps))
    machine = {"user": HOME.name, "home": str(HOME), "uid": os.getuid(), "gid": os.getgid(), "hostname": os.uname().nodename, "architecture": os.uname().machine, "timezone": POLICY["timezone"], "manjaro_branch": "unknown"}
    text = Path("/etc/pacman-mirrors.conf").read_text()
    match = re.search(r"^\s*Branch\s*=\s*(\S+)", text, re.M)
    if match: machine["manjaro_branch"] = match.group(1)
    json_write(dest / "machine.json", machine)
    manual = {"package_policy": "names and sources only; install latest available", "official_languages": ["koka", "zig"], "codex_desktop_source": "https://github.com/ilysenko/codex-desktop-linux", "foreign_not_in_aur": ["codex-desktop", "linux-headers"], "driver_profiles": []}
    p = run(["mhwd", "-li"], capture_output=True, check=False)
    manual["driver_profiles"] = [line.split()[0] for line in p.stdout.splitlines() if line.strip().startswith("video-")]
    try:
        p = run([str(HOME / ".cargo/bin/cargo"), "install", "--list"], capture_output=True, check=False)
        manual["cargo_packages"] = [line.split()[0] for line in p.stdout.splitlines() if line and not line[0].isspace()]
    except OSError: manual["cargo_packages"] = []
    json_write(dest / "manual-software.json", manual)
    channels=[];default='stable'
    try:
        result=run([str(HOME/'.cargo/bin/rustup'),'toolchain','list'],check=False,capture_output=True)
        for line in result.stdout.splitlines():
            name=line.split()[0].split('-')[0]
            if name in ('stable','beta','nightly'):
                channels.append(name)
                if '(default)' in line:default=name
    except OSError:pass
    json_write(dest/'rust-channels.json',{'channels':sorted(set(channels)),'default':default})
    manual['managed_python_aliases']=[p.name.removeprefix('python') for p in (HOME/'.local/bin').glob('python*') if p.is_symlink() and '/uv/python/' in str(p.readlink())]
    json_write(dest/'manual-software.json',manual)


def unpack_system(path, stage):
    with tarfile.open(path, "r:") as archive:
        for member in archive:
            rel = PurePosixPath(member.name)
            if rel.is_absolute() or ".." in rel.parts or rel.parts[0] not in ("system", "inventory", "metadata"):
                raise RuntimeError("Invalid system archive entry")
            dest = stage.joinpath(*rel.parts)
            if any(p.is_symlink() for p in dest.parents if p != stage.parent):
                raise RuntimeError("Archive would traverse a symlink")
            dest.parent.mkdir(parents=True, exist_ok=True)
            if member.issym(): dest.symlink_to(member.linkname)
            elif member.isfile():
                with archive.extractfile(member) as source, dest.open("wb") as output: shutil.copyfileobj(source, output)
                dest.chmod(member.mode)
            else: raise RuntimeError("Unexpected archive member type")


def capture(now, privilege_tool="sudo"):
    if not HELPER.is_file() or HELPER.stat().st_uid != 0 or HELPER.stat().st_mode & 0o022:
        raise RuntimeError("Install the root-owned exporter using scripts/install.sh first")
    STATE.mkdir(parents=True, exist_ok=True, mode=0o700)
    with tempfile.TemporaryDirectory(prefix="capture-", dir=STATE) as directory:
        stage = Path(directory)
        archive = stage / "system.tar"
        with archive.open("wb") as output:
            subprocess.run([privilege_tool, str(HELPER)], check=True, stdout=output, timeout=180)
        unpack_system(archive, stage); archive.unlink()
        capture_home(stage); collect_inventory(stage)
        for name in ("home", "system", "inventory", "metadata"):
            target = REPO / name
            if target.exists(): shutil.rmtree(target)
            shutil.move(stage / name, target)
    version = now.strftime("%Y-%m-%d")
    (REPO / "VERSION").write_text(version + "\n")
    json_write(REPO / "snapshot.json", {"version": version, "captured_at": now.isoformat(), "month": now.strftime("%Y-%m"), "format": POLICY["format"], "scope": "system and application configuration; package/software inventories", "credentials": POLICY["sensitive_configuration"]})
    audit()


def audit():
    for root in (REPO / "home", REPO / "system"):
        for p in root.rglob("*"):
            if p.is_symlink() or not p.is_file(): continue
            if p.stat().st_size > POLICY["max_file_bytes"]: raise RuntimeError("Oversized Git file: " + str(p))
            if PRIVATE.search(p.read_bytes()): raise RuntimeError("Private identity key found; refusing publication")
    prohibited = {"auth.json", "cookies.sqlite", "logins.json", "key4.db", "Login Data", "Cookies"}
    for p in (REPO / "home").rglob("*"):
        if p.name in prohibited: raise RuntimeError("Excluded login data found: " + str(p))


def publish(pending):
    require_private(); audit()
    git("push", "--atomic", "origin", pending['commit']+":refs/heads/main", "refs/tags/" + pending["version"], timeout=POLICY.get('push_timeout_seconds',900))
    json_write(STATE / "state.json", {"month": pending["month"], "version": pending["version"], "commit": pending["commit"], "pushed_at": current_date().isoformat()})
    (STATE / 'pending' / (pending['version']+'.json')).unlink(missing_ok=True)
    (STATE / "pending.json").unlink(missing_ok=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("action", choices=("monthly", "sync", "capture", "prepare", "audit", "status"), nargs="?", default="monthly")
    parser.add_argument("--privilege-tool", choices=("sudo", "pkexec"), default="sudo")
    args = parser.parse_args()
    if args.action == "audit": audit(); print("Configuration publication audit passed"); return
    STATE.mkdir(parents=True, exist_ok=True, mode=0o700)
    state_path = STATE / "state.json"
    if args.action == "status":
        print(state_path.read_text() if state_path.exists() else "No successful monthly sync yet"); return
    with (STATE / "sync.lock").open("w") as lock:
        try: fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        except BlockingIOError: print(":: sys_proxy snapshot is already running"); return
        now = current_date()
        state = json.loads(state_path.read_text()) if state_path.exists() else {}
        queue=STATE/'pending'
        if (STATE/'pending.json').exists():
            legacy=json.loads((STATE/'pending.json').read_text())
            json_write(queue/(legacy['version']+'.json'),legacy)
            (STATE/'pending.json').unlink()
        pending_items=[json.loads(p.read_text()) for p in sorted(queue.glob('*.json'))]
        if args.action == "monthly" and not due(state.get("month"), now) and not pending_items:
            print(":: sys_proxy already synchronized this month (" + state["version"] + ")"); return
        if args.action=='monthly' and any(p['month']==now.strftime('%Y-%m') for p in pending_items):
            for pending in pending_items:publish(pending)
            print(':: Published queued sys_proxy snapshot(s)');return
        capture(now, args.privilege_tool)
        if args.action == "capture": print("Captured locally; nothing uploaded"); return
        # Export policy, not nested application .gitignore files, determines the snapshot contents.
        git("add", "-f", "--", "home", "system", "inventory", "metadata")
        git("add", "--", "VERSION", "snapshot.json", "README.md", "config", "scripts", ".gitignore", ".gitattributes")
        tracked=set(git('ls-files','-z',capture_output=True).stdout.split('\0'))
        for section in ('home','system'):
            for record in json.loads((REPO/'metadata'/(section+'-files.json')).read_text()):
                if section+'/'+record['path'] not in tracked:
                    raise RuntimeError('Exported configuration was not staged: '+section+'/'+record['path'])
        git("diff", "--cached", "--check", "--", "scripts", "README.md", "config", ".gitignore")
        version = now.strftime("%Y-%m-%d")
        changed = git("diff", "--cached", "--quiet", check=False).returncode != 0
        if changed: git("commit", "-q", "-m", "System configuration snapshot " + version)
        commit = git("rev-parse", "HEAD", capture_output=True).stdout.strip()
        existing = git("rev-parse", "-q", "--verify", "refs/tags/" + version, check=False, capture_output=True)
        if existing.returncode == 0:
            if existing.stdout.strip() != commit:
                raise RuntimeError("This date already has a different immutable snapshot tag; no tag was overwritten")
        else: git("tag", version, commit)
        pending = {"month": now.strftime("%Y-%m"), "version": version, "commit": commit}
        json_write(queue / (version+'.json'), pending)
        if args.action=='prepare':
            print(':: Prepared local dated snapshot '+version+'; run monthly to publish it');return
        for entry in sorted(queue.glob('*.json')):publish(json.loads(entry.read_text()))
        print(":: sys_proxy snapshot " + version + " synchronized")


if __name__ == "__main__":
    try: main()
    except (OSError, RuntimeError, ValueError, subprocess.SubprocessError) as error:
        print("sys_proxy: " + str(error), file=sys.stderr); sys.exit(1)
