#!/usr/bin/env bash
set -euo pipefail
repo=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)
if [[ ${1:-} != --user-only ]]; then
    sudo install -D -o root -g root -m 0755 "$repo/scripts/export-system.py" /usr/local/libexec/sys-proxy-export-system
fi
chmod 700 "$repo"
chmod 755 "$repo/scripts/snapshot.py" "$repo/scripts/restore.py"
mkdir -p "$HOME/.local/bin" "$HOME/.local/state/sys-proxy"
chmod 700 "$HOME/.local/state/sys-proxy"
ln -sfn "$repo/scripts/snapshot.py" "$HOME/.local/bin/sys-proxy-sync"
git -C "$repo" remote set-url origin git@github.com:xxxxxx/sys_proxy.git
git -C "$repo" config core.sshCommand 'ssh -F /dev/null -o BatchMode=yes -o StrictHostKeyChecking=yes -o HostName=ssh.github.com -o Port=443 -o HostKeyAlias=github.com -o ConnectTimeout=10'
python3 - <<'PY'
from datetime import datetime
from pathlib import Path
import shutil
p=Path.home()/'.zshrc'
text=p.read_text()
marker='    # sys_proxy: snapshot before the first upgrade of each calendar month.'
if marker not in text:
    anchor='    command chmod 755 "$up_tmp" "$up_tmp/pacman"\n'
    if text.count(anchor)!=1:
        raise SystemExit('Cannot find the expected up function; no shell configuration was changed.')
    backup=Path.home()/'.local/state/sys-proxy'/('zshrc-before-hook-'+datetime.now().strftime('%Y%m%d-%H%M%S'))
    shutil.copy2(p,backup)
    block='''
    # sys_proxy: snapshot before the first upgrade of each calendar month.
    if [[ -x "$HOME/.local/bin/sys-proxy-sync" ]]; then
        "$HOME/.local/bin/sys-proxy-sync" monthly || up_failed=1
    fi
'''
    p.write_text(text.replace(anchor,anchor+block))
print('Installed sys-proxy-sync and the monthly up hook.')
PY
zsh -n "$HOME/.zshrc"
