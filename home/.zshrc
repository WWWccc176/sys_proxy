# Enable Powerlevel10k instant prompt. Should stay close to the top of ~/.zshrc.
# Initialization code that may require console input (password prompts, [y/n]
# confirmations, etc.) must go above this block; everything else may go below.
if [[ -r "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh" ]]; then
  source "${XDG_CACHE_HOME:-$HOME/.cache}/p10k-instant-prompt-${(%):-%n}.zsh"
fi

# Use powerline
USE_POWERLINE="true"
# Has weird character width
# Example:
#    is not a diamond
HAS_WIDECHARS="false"
# Source manjaro-zsh-configuration
if [[ -e /usr/share/zsh/manjaro-zsh-config ]]; then
  source /usr/share/zsh/manjaro-zsh-config
fi
# Use manjaro zsh prompt
if [[ -e /usr/share/zsh/manjaro-zsh-prompt ]]; then
  source /usr/share/zsh/manjaro-zsh-prompt
fi

function asd() {
	setxkbmap us -v colemak && xset -r 66
}
function ars() {
	setxkbmap us 
}

export LC_TIME=en_US.UTF-8
unset LE_BRACKETED_PASTE
# ---------------------------------------------------
# Catppuccin Mocha ZSH Syntax Highlighting
# ---------------------------------------------------
source /usr/share/zsh/plugins/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh

ZSH_HIGHLIGHT_HIGHLIGHTERS=(main brackets pattern cursor)
typeset -A ZSH_HIGHLIGHT_STYLES
ZSH_HIGHLIGHT_STYLES[comment]='fg=#585b70,bold'
ZSH_HIGHLIGHT_STYLES[alias]='fg=#a6e3a1,bold'
ZSH_HIGHLIGHT_STYLES[suffix-alias]='fg=#a6e3a1,bold'
ZSH_HIGHLIGHT_STYLES[global-alias]='fg=#a6e3a1,bold'
ZSH_HIGHLIGHT_STYLES[function]='fg=#89b4fa,bold'
ZSH_HIGHLIGHT_STYLES[command]='fg=#89b4fa,bold'
ZSH_HIGHLIGHT_STYLES[precommand]='fg=#89b4fa,bold'
ZSH_HIGHLIGHT_STYLES[autodirectory]='fg=#f9e2af,bold'
ZSH_HIGHLIGHT_STYLES[single-hyphen-option]='fg=#94e2d5,bold'
ZSH_HIGHLIGHT_STYLES[double-hyphen-option]='fg=#94e2d5,bold'
ZSH_HIGHLIGHT_STYLES[back-quoted-argument]='fg=#cba6f7,bold'
ZSH_HIGHLIGHT_STYLES[single-quoted-argument]='fg=#f5c2e7'
ZSH_HIGHLIGHT_STYLES[double-quoted-argument]='fg=#f5c2e7'
ZSH_HIGHLIGHT_STYLES[dollar-quoted-argument]='fg=#f5c2e7'
ZSH_HIGHLIGHT_STYLES[path]='fg=#f5e0dc,bold'
ZSH_HIGHLIGHT_STYLES[history-expansion]='fg=#cba6f7,bold'
ZSH_HIGHLIGHT_STYLES[assign]='fg=#cba6f7,bold'
eval "$(starship init zsh)"

export PATH="$HOME/.cargo/bin:$PATH"

# Go Proxy
export GOPROXY=https://goproxy.cn,direct

# =========================
# Terminal proxy functions
# =========================

proxy_on() {
  export http_proxy="http://xxxxxx:7890"
  export https_proxy="http://xxxxxx:7890"
  export all_proxy="socks5h://xxxxxx:7890"

  export HTTP_PROXY="$http_proxy"
  export HTTPS_PROXY="$https_proxy"
  export ALL_PROXY="$all_proxy"

  export no_proxy="localhost,xxxxxx,::1,.localhost,.local,.lan,10.0.0.0/8,172.16.0.0/12,192.168.0.0/16,deepseek.com,.deepseek.com,deepseek.cn,.deepseek.cn,tsinghua.edu.cn,.tsinghua.edu.cn,ustc.edu.cn,.ustc.edu.cn,sjtu.edu.cn,.sjtu.edu.cn,nju.edu.cn,.nju.edu.cn,mirrors.aliyun.com,mirrors.cloud.tencent.com,repo.huaweicloud.com,mirrors.huaweicloud.com,npmmirror.com,.npmmirror.com,goproxy.cn,.goproxy.cn"
  export NO_PROXY="$no_proxy"

  echo "Terminal proxy: ON -> xxxxxx:7890"
}

proxy_off() {
  unset http_proxy https_proxy all_proxy
  unset HTTP_PROXY HTTPS_PROXY ALL_PROXY
  unset no_proxy NO_PROXY

  echo "Terminal proxy: OFF"
}

proxy_status() {
  echo "http_proxy=$http_proxy"
  echo "https_proxy=$https_proxy"
  echo "all_proxy=$all_proxy"
  echo "no_proxy=$no_proxy"
}

alias pon='proxy_on'
alias poff='proxy_off'
alias pstat='proxy_status'

alias pacup='sudo http_proxy="" https_proxy="" all_proxy="" pacman -Syu'

#eza commands
alias ei='eza --icons'
alias el='eza -alh --icons'
alias et='eza --tree --icons'

alias ff='fastfetch'
alias ruup='rustup update'
alias rb='reboot'
alias sn='shutdown now'

bindkey -v

# To customize prompt, run `p10k configure` or edit ~/.p10k.zsh.
[[ ! -f ~/.p10k.zsh ]] || source ~/.p10k.zsh

#function upp() {
#    echo -e "\033[1;35m:: Starting Full System Upgrade...\033[0m"
#    yay -Syu --devel
#
#    echo -e "\n\033[1;34m:: Syncing local custom git packages...\033[0m"
#    
#    local_pkgs=(
#        "$HOME/workspace/builds/fplll-git"
#        "$HOME/workspace/builds/ffmpeg-git"
#    )
#
#    for dir in "${local_pkgs[@]}"; do
#        if [[ -d "$dir" && -f "$dir/PKGBUILD" ]]; then
#            cd "$dir"
#            pkg_name=$(basename "$dir")
#            echo -e " -> Checking \033[1;32m$pkg_name\033[0m upstream..."
#            
#            repo_url=$(grep -oP 'git\+\Khttps?://[^\x27\x22)#\s\?]+' PKGBUILD | head -n1)
#            
#            if [[ -z "$repo_url" ]]; then
#                echo -e "    \033[1;31m[WARNING] URL parsing failed for $pkg_name. Skipping...\033[0m"
#                continue
#            fi
#            
#            remote_hash=$(timeout 30 git ls-remote "$repo_url" HEAD | awk '{print $1}')
#            
#            if [[ -z "$remote_hash" ]]; then
#                echo -e "    \033[1;31m[WARNING] Cannot fetch remote hash for $pkg_name. Skipping...\033[0m"
#                continue
#            fi
#            
#            local_hash=""
#            [[ -f ".last_build_hash" ]] && local_hash=$(cat .last_build_hash)
#
#            if [[ "$remote_hash" != "$local_hash" ]]; then
#                echo -e "    \033[1;33m[UPDATE] New commit detected! Compiling with native optimizations...\033[0m"
#                
#                # -siCc: s(同步依赖) i(安装) C(编译前清理) c(编译后清理临时目录)
#                if makepkg -siCc --noconfirm; then
#                    echo "$remote_hash" > .last_build_hash
#                    echo -e "    \033[1;32m[SUCCESS] $pkg_name upgraded successfully.\033[0m"
#                    
#                    # 极客物理清理逻辑：不留任何痕迹
#                    echo -e "    \033[1;36m[CLEANUP] Purging git clone and package artifacts...\033[0m"
#                    # 动态截取包名去掉 -git 后缀 (例如 ffmpeg-git -> ffmpeg)，这是源码文件夹的名字
#                    rm -rf "${pkg_name%-git}" *.pkg.tar.zst *.pkg.tar.xz
#                else
#                    echo -e "    \033[1;31m[ERROR] Compilation failed for $pkg_name.\033[0m"
#                fi
#            else
#                echo -e "    \033[1;30m    Already cutting-edge.\033[0m"
#            fi
#        fi
#    done
#    cd ~
#}
#
#function up() {
#    echo -e "\033[1;35m:: Starting System Upgrade...\033[0m"
#
#    echo -e "\n\033[1;34m:: Upgrading official repository packages with pacman...\033[0m"
#    sudo pacman -Syu
#
#    echo -e "\n\033[1;34m:: Upgrading AUR packages with yay...\033[0m"
#    yay -Sua --devel
#
#    echo -e "\n\033[1;32m:: System upgrade finished.\033[0m"
#}

function upp() {
    echo -e "\033[1;35m:: Starting Full System Upgrade\033[0m"
    yay -Syu --devel
    echo -e "\n\033[1;34m:: Syncing local custom git packages\033[0m"
    local old_dir="$PWD"
    local_pkgs=(
        "$HOME/workspace/builds/fplll-git"
    )
    for dir in "${local_pkgs[@]}"; do
        if [[ -d "$dir" && -f "$dir/PKGBUILD" ]]; then
            cd "$dir" || continue
            pkg_name=$(basename "$dir")
            echo -e " -> Checking \033[1;32m$pkg_name\033[0m upstream"
            repo_url=$(grep -oP 'git\+\Khttps?://[^\x27\x22)#\s\?]+' PKGBUILD | head -n1)
            if [[ -z "$repo_url" ]]; then
                echo -e "    \033[1;31m[WARNING] URL parsing failed for $pkg_name. Skipping\033[0m"
                continue
            fi
            remote_hash=$(timeout 30 git ls-remote "$repo_url" HEAD | awk '{print $1}')
            if [[ -z "$remote_hash" ]]; then
                echo -e "    \033[1;31m[WARNING] Cannot fetch remote hash for $pkg_name. Skipping\033[0m"
                continue
            fi
            local_hash=""
            [[ -f ".last_build_hash" ]] && local_hash=$(cat .last_build_hash)
            if [[ "$remote_hash" != "$local_hash" ]]; then
                echo -e "    \033[1;33m[UPDATE] New commit detected! Compiling with native optimizations\033[0m"

                if makepkg -siCc --noconfirm; then
                    echo "$remote_hash" > .last_build_hash
                    echo -e "    \033[1;32m[SUCCESS] $pkg_name upgraded successfully.\033[0m"
                    echo -e "    \033[1;36m[CLEANUP] Purging source and package artifacts\033[0m"
                    rm -rf "${pkg_name%-git}" src pkg
                    rm -f *.pkg.tar.zst *.pkg.tar.xz *.pkg.tar.zst.sig *.pkg.tar.xz.sig
                else
                    echo -e "    \033[1;31m[ERROR] Compilation failed for $pkg_name.\033[0m"
                fi
            else
                echo -e "    \033[1;95m    Already cutting-edge.\033[0m"
            fi
        fi
    done

    cd "$old_dir" || cd ~
}

# Official release updates; keep only the installed version and use temporary downloads.
_up_official_languages() {
    command python3 - "$@" <<'PY'
import fcntl
import hashlib
import json
import os
from pathlib import Path
import re
import signal
import subprocess
import sys
import tarfile
import tempfile

def interrupted(signum, frame):
    raise SystemExit(128 + signum)

signal.signal(signal.SIGTERM, interrupted)
signal.signal(signal.SIGINT, interrupted)
prefix = Path.home() / ".local"
opt = prefix / "opt"
curl = ["curl", "--fail", "--location", "--silent", "--show-error",
        "--retry", "2", "--connect-timeout", "15", "--max-time", "300",
        "--proto", "=https", "--proto-redir", "=https"]

def fetch_json(url):
    return json.loads(subprocess.check_output(curl + [url], text=True))

def release(name):
    if name == "koka":
        data = fetch_json("https://api.github.com/repos/koka-lang/koka/releases/latest")
        tag = data["tag_name"]
        if not re.fullmatch(r"v\d+\.\d+\.\d+", tag):
            raise RuntimeError("Unexpected Koka stable version: " + tag)
        asset = next(a for a in data["assets"]
                     if a["name"] == f"koka-{tag}-linux-x64.tar.gz")
        return tag[1:], asset["browser_download_url"], (asset.get("digest") or "").removeprefix("sha256:")
    data = fetch_json("https://ziglang.org/download/index.json")
    versions = [v for v in data if re.fullmatch(r"\d+\.\d+\.\d+", v)]
    version = max(versions, key=lambda v: tuple(map(int, v.split("."))))
    asset = data[version]["x86_64-linux"]
    return version, asset["tarball"], asset["shasum"]

def binary_version(binary, name):
    args = ["--version", "--console=raw"] if name == "koka" else ["version"]
    output = subprocess.check_output([str(binary), *args], text=True).strip()
    match = re.search(r"\b\d+\.\d+\.\d+\b", output)
    if not match:
        raise RuntimeError("Cannot read installed version: " + output)
    return match.group(0)

def update(name):
    version, url, checksum = release(name)
    if not re.fullmatch(r"[0-9a-f]{64}", checksum):
        raise RuntimeError("Official SHA-256 is missing or invalid")
    target = opt / name
    relative_binary = Path("bin/koka") if name == "koka" else Path("zig")
    binary = target / relative_binary
    link = prefix / "bin" / name
    if link.exists() or link.is_symlink():
        if not link.is_symlink() or link.resolve() != binary.resolve():
            raise RuntimeError(f"Refusing to replace an unrelated command: {link}")
    if target.exists() or target.is_symlink():
        if target.is_symlink() or not binary.is_file():
            raise RuntimeError(f"Unexpected installation directory: {target}")
        current = binary_version(binary, name)
        if tuple(map(int, current.split("."))) >= tuple(map(int, version.split("."))):
            if not link.is_symlink():
                link.parent.mkdir(parents=True, exist_ok=True)
                link.symlink_to(os.path.relpath(binary, link.parent))
            print(f":: {name} {current}: already up to date", flush=True)
            return
    print(f":: Installing official {name} {version}", flush=True)
    with tempfile.TemporaryDirectory(prefix=f".{name}-update-", dir=opt) as directory:
        work = Path(directory)
        archive = work / "release.tar"
        subprocess.run(curl + ["--output", str(archive), url], check=True)
        with archive.open("rb") as source:
            actual = hashlib.file_digest(source, "sha256").hexdigest()
        if actual != checksum:
            raise RuntimeError(f"{name}: SHA-256 mismatch")
        unpacked = work / "unpacked"
        unpacked.mkdir()
        with tarfile.open(archive) as bundle:
            bundle.extractall(unpacked, filter="data")
        stage = unpacked
        if name == "zig":
            roots = list(unpacked.iterdir())
            if len(roots) != 1 or not roots[0].is_dir():
                raise RuntimeError("Unexpected Zig archive layout")
            stage = roots[0]
        else:
            if not (stage / "share" / "koka" / ("v" + version)).is_dir():
                raise RuntimeError("Koka standard library is missing")
            executable = stage / "bin" / "koka"
            versioned = executable.with_name("koka-v" + version)
            executable.rename(versioned)
            executable.symlink_to(versioned.name)
        if binary_version(stage / relative_binary, name) != version:
            raise RuntimeError(f"{name}: downloaded compiler version mismatch")
        previous = work / "previous"
        had_previous = target.exists()
        if had_previous:
            target.rename(previous)
        try:
            stage.rename(target)
            if binary_version(binary, name) != version:
                raise RuntimeError(f"{name}: installed compiler verification failed")
            link.parent.mkdir(parents=True, exist_ok=True)
            pending_link = work / "command-link"
            pending_link.symlink_to(os.path.relpath(binary, link.parent))
            os.replace(pending_link, link)
        except BaseException:
            if target.exists():
                target.rename(work / "failed-install")
            if had_previous:
                previous.rename(target)
            raise
        print(f":: {name} {version} installed at {target}", flush=True)

def main():
    names = sys.argv[1:] or ["koka", "zig"]
    if any(name not in ("koka", "zig") for name in names):
        raise SystemExit("Usage: _up_official_languages [koka|zig]")
    opt.mkdir(parents=True, exist_ok=True)
    failed = False
    lock = os.open(opt, os.O_RDONLY)
    try:
        fcntl.flock(lock, fcntl.LOCK_EX)
        for name in names:
            try:
                update(name)
            except Exception as error:
                print(f":: {name} update failed: {error}", file=sys.stderr, flush=True)
                failed = True
    finally:
        os.close(lock)
    return int(failed)

if __name__ == "__main__":
    sys.exit(main())
PY
}

_up_language_toolchains() {
    local language_failed=0
    command rustup update || language_failed=1
    _up_official_languages koka zig || language_failed=1
    return "$language_failed"
}

# Update the official DeepSeek Harness and Codex CLI releases.
_up_ai_cli() {
    command python3 - "$1" <<'PY'
import json
import os
from pathlib import Path
import subprocess
import sys

work = Path(sys.argv[1])
prefix = Path.home() / ".npm-global"
env = dict(os.environ, npm_config_cache=str(work / "npm-cache"),
           npm_config_registry="https://registry.npmjs.org",
           npm_config_audit="false", npm_config_fund="false",
           npm_config_fetch_timeout="30000",
           npm_package_config_node_gyp_devdir=str(work / "node-gyp"),
           XDG_CACHE_HOME=str(work / "xdg-cache"),
           XDG_STATE_HOME=str(work / "xdg-state"))
failed = False
for package, field in (("@openai/codex", "version"), ("@deepseek-ai/dsh", "versions")):
    try:
        release = json.loads(subprocess.check_output(
            ["npm", "view", package, field, "--json", "--prefer-online"], env=env, text=True))
        # npm returns published versions in semantic-version order.
        version = release[-1] if isinstance(release, list) else release
        manifest = prefix / "lib/node_modules" / package / "package.json"
        installed = json.loads(manifest.read_text())["version"] if manifest.is_file() else None
        if installed == version:
            print(f":::: {package} {version}: already up to date ::::", flush=True)
            continue
        print(f":::: Updating {package} to {version} ::::", flush=True)
        args = ["npm", "install", "--global", "--prefix", str(prefix), f"{package}@{version}"]
        if package == "@deepseek-ai/dsh":
            args.append("--allow-scripts=@deepseek-ai/dsh-subprocess-local,koffi,node-pty,protobufjs,@google/genai")
        subprocess.run(args, env=env, check=True)
        if json.loads(manifest.read_text())["version"] != version:
            raise RuntimeError("Installed version does not match the selected release")
        subprocess.run(["npm", "ls", "--prefix", str(manifest.parent), "--omit=dev", "--depth=0"],
                       env=env, check=True, stdout=subprocess.DEVNULL)
    except Exception as error:
        print(f":::: {package} update failed: {error} ::::", file=sys.stderr, flush=True)
        failed = True
sys.exit(int(failed))
PY
}

function up() (
    emulate -L zsh
    local up_tmp up_failed=0
    up_tmp=$(mktemp -d "${TMPDIR:-/tmp}/up-XXXXXXXX") || return 1
    trap 'command rm -rf -- "$up_tmp"' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    command mkdir -p "$up_tmp/pacman"
    command chmod 755 "$up_tmp" "$up_tmp/pacman"

    # sys_proxy: snapshot before the first upgrade of each calendar month.
    if [[ -x "$HOME/.local/bin/sys-proxy-sync" ]]; then
        "$HOME/.local/bin/sys-proxy-sync" monthly || up_failed=1
    fi

    echo -e "\033[1;35m:: Starting System Upgrade\033[0m"
    echo -e "\n\033[1;34m:: Upgrading official repository packages with pacman\033[0m"
    if ! sudo pacman -Syu --cachedir "$up_tmp/pacman"; then
        print -u2 -r -- ":: Official repository upgrade failed; stopping before AUR updates."
        return 1
    fi
    echo -e "\n\033[1;34m:: Upgrading AUR packages with yay\033[0m"
    yay -Sua --devel --cachedir "$up_tmp/pacman" --builddir "$up_tmp/yay-build" --cleanafter || up_failed=1

    echo -e "\n\033[1;34m:: Updating Rust, Koka and Zig toolchains\033[0m"
    _up_language_toolchains || up_failed=1
    echo -e "\n\033[1;34m:::: Updating DeepSeek Harness and Codex TUI ::::\033[0m"
    _up_ai_cli "$up_tmp" || up_failed=1

    if (( ! up_failed )); then
        echo -e "\n\033[1;32m:: System upgrade finished.\033[0m"
    fi
    return "$up_failed"
)

# Commands from the official Koka and Zig installations.
case ":$PATH:" in
  *":$HOME/.local/bin:"*) ;;
  *) export PATH="$HOME/.local/bin:$PATH" ;;
esac
# CUDA Toolkit
export PATH="/opt/cuda/bin:$PATH"
export CUDA_HOME="/opt/cuda"
export CUDA_PATH="/opt/cuda"
[[ -x /usr/bin/g++-15 ]] && export NVCC_CCBIN="/usr/bin/g++-15"

export G6K_GPU_HOME="$HOME/workspace/builds/g6k"
export PYTHONPATH="$G6K_GPU_HOME:$HOME/DRL/scripts/analyse:$PYTHONPATH"
export LD_LIBRARY_PATH="$G6K_GPU_HOME/kernel:/opt/cuda/lib64:/usr/local/cuda/lib64:$LD_LIBRARY_PATH"
export PATH="$HOME/.npm-global/bin:$PATH"

# Keep terminal proxy and mirror bypass settings in one place.
proxy_on >/dev/null

# pnpm
export PNPM_HOME="/home/xxxxxx/.local/share/pnpm"
case ":$PATH:" in
  *":$PNPM_HOME/bin:"*) ;;
  *) export PATH="$PNPM_HOME/bin:$PATH" ;;
esac
# pnpm end
# Keep only the TUI project's standard profile on PATH.
path=("${(@)path:#$HOME/.dsh/profiles/tui/node_modules/.bin}")
case ":$PATH:" in
  *":$HOME/.dsh/profiles/dsh-tui/node_modules/.bin:"*) ;;
  *) export PATH="$HOME/.dsh/profiles/dsh-tui/node_modules/.bin:$PATH" ;;
esac
