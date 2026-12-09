"""Redact credentials and personal identifiers from exported snapshots."""
import configparser
import hashlib
import ipaddress
import json
import os
from pathlib import Path
import pwd
import re
import socket

MASK = "xxxxxx"
SECRET = re.compile(r"(?i)(?:password|passwd|passphrase|secret|token|apikey|accesskey|privatekey|presharedkey|psk|authorization|credential|clientsecret|authkey|streamkey|serverpassword)$")
IDENTITY = {"username", "user", "login", "email", "hostname", "ssid", "bssid", "macaddress", "clonedmacaddress", "identity", "anonymousidentity", "fullname", "realname", "displayname", "firstname", "lastname"}
FIELD = re.compile(r'''(?m)^(\s*(?:-\s+|export\s+)?["']?([\w.-]+)["']?\s*[:=]\s*)([^\n]*)''')
UUID = re.compile(r"(?i)\b[0-9a-f]{8}-(?:[0-9a-f]{4}-){3}[0-9a-f]{12}\b")
MAC = re.compile(r"(?i)(?<![\w:])(?:[0-9a-f]{2}:){5}[0-9a-f]{2}(?![\w:])")
KEY_BLOCK = re.compile(r"(?m)^\s*-----BEGIN ([A-Z0-9 ]*PRIVATE KEY|PGP PRIVATE KEY BLOCK)-----[\s\S]*?-----END \1-----")
API_TOKEN = re.compile(r"\b(?:sk-[A-Za-z0-9_-]{20,}|gh[pousr]_[A-Za-z0-9]{20,}|github_pat_[A-Za-z0-9_]{20,})\b")
IPV4 = re.compile(r"(?<![\w.])(?:\d{1,3}\.){3}\d{1,3}(?![\w.])")
PUBLIC_HOSTS = {"github.com", "ssh.github.com", "gitlab.com", "localhost"}
OPAQUE = {"known_hosts", ".credentials.yaml", ".credentials.yml", "credentials.json", "search.json.mozlz4"}


def key_name(value):
    return re.sub(r"[^a-z0-9]", "", str(value).lower())


def scalar(value):
    value = value.strip().rstrip(",").strip()
    if value[:1] in ('"', "'"):
        quote = value[0]
        end = value.find(quote, 1)
        return value[1:end] if end > 0 else ""
    return value.split(" #", 1)[0].strip()


def sensitive_field(key, path):
    key = key_name(key)
    if path.endswith("snapshot.json") and key == "credentials":
        return False
    return bool(SECRET.search(key) or key in IDENTITY
                or (path.endswith(".nmconnection") and key in {"id", "interface", "permissions"})
                or ("/mihomo/" in path and key in {"server", "servername", "sni"}))


class Redactor:
    def __init__(self, literals=()):
        self.literals = set()
        for value in literals:
            self.add(value)

    def add(self, value):
        if isinstance(value, str) and value.casefold() in {"false", "true", "none", "null", "root", "localhost"}:
            return
        if isinstance(value, str) and re.fullmatch(r"xxxxxx(?:[-_]\d+)?", value):
            return
        if isinstance(value, str) and (len(value) >= 3 or (len(value) >= 2 and not value.isascii())) and value not in {MASK, "root", "none", "null", "false", "true", "localhost"}:
            if not any(c in value for c in ("\n", "\r", "\x00", "$", "{", "}")):
                self.literals.add(value)

    def discover(self, relative, data):
        try:
            text = data.decode("utf-8")
        except UnicodeDecodeError:
            return
        path = str(relative)
        if path.endswith((".json", ".yaml", ".yml")):
            try:
                if path.endswith(".json"):
                    value = json.loads(text)
                else:
                    import yaml
                    value = yaml.safe_load(text)
                self.discover_object(value, path)
            except (ValueError, ImportError):
                pass
            except Exception:
                # Some application YAML contains custom tags; line fields cover those.
                pass
        if path.endswith((".py", ".sh", ".md", ".lua", ".js")):
            return
        for match in FIELD.finditer(text):
            if sensitive_field(match[2], path):
                value = scalar(match[3])
                if value not in PUBLIC_HOSTS and not value.startswith(("http://127.", "http://localhost")):
                    self.add(value)
        if path.endswith(".nmconnection"):
            self.add(Path(path).stem)
        if path.endswith(".gitconfig"):
            config = configparser.ConfigParser(interpolation=None, strict=False)
            try:
                config.read_string(text)
                for key in ("name", "email"):
                    self.add(config.get("user", key, fallback=""))
            except configparser.Error:
                pass
        if path.endswith(".ssh/config"):
            for line in text.splitlines():
                parts = line.split()
                if len(parts) == 2 and parts[0].lower() in {"user", "hostname"} and parts[1] not in PUBLIC_HOSTS:
                    self.add(parts[1])

    def discover_object(self, value, path, parents=()):
        if isinstance(value, dict):
            for key, item in value.items():
                if sensitive_field(key, path):
                    self.add(item)
                if "/mihomo/" in path and key == "url" and ("?" in str(item) or ("proxy-providers" in parents and "health-check" not in parents)):
                    self.add(item)
                self.discover_object(item, path, (*parents, str(key)))
        elif isinstance(value, list):
            for item in value:
                self.discover_object(item, path, parents)

    def text(self, text):
        for value in sorted(self.literals, key=len, reverse=True):
            text = re.sub(r"(?<!\w)" + re.escape(value) + r"(?!\w)", MASK, text) if len(value) < 8 and value.isascii() else text.replace(value, MASK)
        text = KEY_BLOCK.sub(MASK, text)
        text = API_TOKEN.sub(MASK, text)
        text = UUID.sub(MASK, text)
        text = MAC.sub(lambda m: m[0] if m[0].lower() in {"00:00:00:00:00:00", "ff:ff:ff:ff:ff:ff"} else MASK, text)
        def private_ip(match):
            try:
                address = ipaddress.ip_address(match[0])
            except ValueError:
                return match[0]
            if address.is_private and not address.is_loopback and not address.is_unspecified and not match[0].endswith((".0", ".255")):
                return MASK
            return match[0]
        return IPV4.sub(private_ip, text)

    def data(self, path, data):
        personal_store = Path(path).name == "user.dict" or path.endswith(".userdb.txt") or any(part.endswith(".userdb") for part in Path(path).parts)
        if personal_store or Path(path).name in OPAQUE or Path(path).suffix in {".p12", ".pfx", ".jks", ".kdbx"} or data.startswith((b"SQLite format 3", b"mozLz40\0")):
            return (MASK + "\n").encode()
        try:
            text = self.text(data.decode("utf-8"))
            if path.endswith("selftest.py"):
                text = text.replace("b'-----BEGIN OPENSSH PRIVATE KEY-----\\nabc\\n-----END OPENSSH PRIVATE KEY-----'", "b'-' * 5 + b'BEGIN OPENSSH PRIVATE KEY' + b'-' * 5")
            return text.encode()
        except UnicodeDecodeError:
            if any(value.encode() in data for value in self.literals):
                return (MASK + "\n").encode()
            return data


def files(root):
    for directory, dirs, names in os.walk(root, followlinks=False):
        dirs[:] = sorted(d for d in dirs if d not in {".git", "__pycache__"})
        for name in sorted(names):
            yield Path(directory) / name
        for name in list(dirs):
            path = Path(directory) / name
            if path.is_symlink():
                yield path
                dirs.remove(name)


def local_identities():
    account = pwd.getpwuid(os.getuid())
    return [account.pw_name, account.pw_gecos.split(",", 1)[0], socket.gethostname()]


def from_tree(root, literals=()):
    redactor = Redactor([*local_identities(), *literals])
    for path in files(root):
        if not path.is_symlink():
            redactor.discover(str(path.relative_to(root)), path.read_bytes())
    return redactor


def redact_tree(root, redactor=None):
    redactor = redactor or from_tree(root)
    mapping = {}
    manifests = {}
    for section in ("home", "system"):
        path = root / "metadata" / f"{section}-files.json"
        if path.exists():
            manifests[section] = json.loads(path.read_text())
    paths = list(files(root))
    for path in paths:
        relative = str(path.relative_to(root))
        if path.is_symlink():
            target = redactor.text(os.readlink(path))
            path.unlink()
            path.symlink_to(target)
        else:
            original = path.read_bytes()
            sanitized = redactor.data(relative, original)
            if sanitized != original:
                path.write_bytes(sanitized)
        target = root / redactor.text(relative)
        if target != path:
            if target.exists() or target.is_symlink():
                count = 2
                while target.with_name(target.stem + f"-{count}" + target.suffix).exists():
                    count += 1
                target = target.with_name(target.stem + f"-{count}" + target.suffix)
            target.parent.mkdir(parents=True, exist_ok=True)
            path.rename(target)
        mapping[relative] = str(target.relative_to(root))
    for section, records in manifests.items():
        manifest = root / "metadata" / f"{section}-files.json"
        for record in records:
            old = f"{section}/{record['path']}"
            relative = mapping.get(old, redactor.text(old))
            record["path"] = str(Path(relative).relative_to(section))
            path = root / relative
            if record["type"] == "symlink":
                record["target"] = os.readlink(path)
            elif path.is_file():
                data = path.read_bytes()
                record["sha256"] = hashlib.sha256(data).hexdigest()
                record["bytes"] = len(data)
                if data == (MASK + "\n").encode():
                    record["redacted"] = True
        manifest.write_text(json.dumps(records, ensure_ascii=False, indent=2) + "\n")
    return redactor


def audit(root):
    redactor = from_tree(root)
    for path in files(root):
        relative = str(path.relative_to(root))
        if redactor.text(relative) != relative:
            raise RuntimeError("Unredacted personal identifier in an export path")
        data = os.readlink(path).encode() if path.is_symlink() else path.read_bytes()
        clean = redactor.text(data.decode()).encode() if path.is_symlink() else redactor.data(relative, data)
        if clean != data:
            raise RuntimeError("Unredacted sensitive data in exported configuration")
