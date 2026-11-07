#!/usr/bin/python3 -I
"""Root-owned, read-only system configuration exporter. Writes a tar stream."""
import hashlib
import io
import json
import os
from pathlib import Path
import re
import stat
import subprocess
import sys
import tarfile

MAX_FILE = 45 * 1024 * 1024
SKIP_TREES = (
    "etc/pacman.d/gnupg", "etc/ssl/certs", "etc/ssl/private", "etc/ca-certificates/extracted",
    "etc/mihomo/ui", "etc/credstore", "etc/credstore.encrypted",
)
SKIP_NAMES = {
    "passwd", "passwd-", "group", "group-", "shadow", "shadow-", "gshadow", "gshadow-",
    "machine-id", "mtab", "adjtime", "ld.so.cache", ".pwd.lock", "random-seed",
}
PRIVATE = re.compile(rb"(?m)^[ \t]*-----BEGIN (?:[A-Z0-9 ]*PRIVATE KEY|PGP PRIVATE KEY BLOCK)-----[ \t]*\r?$")


def command(args):
    p = subprocess.run(args, capture_output=True, text=True, timeout=45)
    return {"command": args, "returncode": p.returncode, "stdout": p.stdout, "stderr": p.stderr}


def main():
    if os.geteuid() != 0:
        raise SystemExit("Run with sudo; export reads protected system configuration.")
    if len(sys.argv) != 1:
        raise SystemExit("This exporter takes no arguments and never writes system files.")
    records, excluded = [], []
    with tarfile.open(fileobj=sys.stdout.buffer, mode="w|") as archive:
        def blob(name, data, mode=0o600):
            info = tarfile.TarInfo(name)
            info.size, info.mode = len(data), mode
            archive.addfile(info, io.BytesIO(data))

        for root in (Path("/etc"), Path("/usr/local")):
            for directory, dirs, files in os.walk(root, followlinks=False):
                dirs.sort(); files.sort()
                for name in list(dirs):
                    p = Path(directory) / name
                    rel = str(p.relative_to("/"))
                    if any(rel == x or rel.startswith(x + "/") for x in SKIP_TREES):
                        excluded.append({"path": "/" + rel, "reason": "identity store or regenerated data"})
                        dirs.remove(name)
                    elif p.is_symlink():
                        files.append(name); dirs.remove(name)
                for name in files:
                    p = Path(directory) / name
                    rel = str(p.relative_to("/"))
                    if ((p.parent == Path("/etc") and name in SKIP_NAMES)
                            or rel.startswith("etc/ssh/ssh_host_")
                            or name.endswith((".pacnew", ".pacsave", ".bak", ".old", ".log"))
                            or name in ("cache.db", "cache.db-wal", "cache.db-shm")):
                        excluded.append({"path": str(p), "reason": "identity/runtime/backup file"}); continue
                    try:
                        st = p.lstat()
                        if stat.S_ISLNK(st.st_mode):
                            target = os.readlink(p)
                            info = tarfile.TarInfo("system/" + rel)
                            info.type, info.linkname, info.mode = tarfile.SYMTYPE, target, 0o777
                            archive.addfile(info)
                            records.append({"path": rel, "type": "symlink", "target": target,
                                            "uid": st.st_uid, "gid": st.st_gid, "mode": 0o777})
                        elif stat.S_ISREG(st.st_mode):
                            if st.st_size > MAX_FILE:
                                excluded.append({"path": str(p), "reason": "generated file exceeds 45 MiB", "bytes": st.st_size}); continue
                            data = p.read_bytes()
                            if PRIVATE.search(data):
                                excluded.append({"path": str(p), "reason": "private identity key"}); continue
                            blob("system/" + rel, data, stat.S_IMODE(st.st_mode))
                            records.append({"path": rel, "type": "file", "mode": stat.S_IMODE(st.st_mode),
                                            "uid": st.st_uid, "gid": st.st_gid, "bytes": len(data),
                                            "sha256": hashlib.sha256(data).hexdigest()})
                        else:
                            excluded.append({"path": str(p), "reason": "not a regular configuration file"})
                    except (OSError, ValueError) as error:
                        excluded.append({"path": str(p), "reason": type(error).__name__})
        commands = {
            "system-unit-files": ["systemctl", "list-unit-files", "--no-pager", "--no-legend"],
            "system-enabled-services": ["systemctl", "list-unit-files", "--state=enabled", "--no-pager", "--no-legend"],
            "system-masked-services": ["systemctl", "list-unit-files", "--state=masked", "--no-pager", "--no-legend"],
            "system-default-target": ["systemctl", "get-default"],
        }
        for name, args in commands.items():
            blob("inventory/" + name + ".json", (json.dumps(command(args), ensure_ascii=False, indent=2) + "\n").encode())
        blob("metadata/system-files.json", (json.dumps(records, ensure_ascii=False, indent=2) + "\n").encode())
        blob("metadata/system-excluded.json", (json.dumps(excluded, ensure_ascii=False, indent=2) + "\n").encode())


if __name__ == "__main__":
    main()
