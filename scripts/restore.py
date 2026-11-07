#!/usr/bin/python3
"""Restore this configuration on an installed Manjaro system. Preview is the default."""
import argparse
from datetime import datetime
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys

REPO=Path(__file__).resolve().parents[1]
HOME=Path.home()
NEVER_SYSTEM=('etc/fstab','etc/crypttab','etc/hostname','etc/hosts','etc/resolv.conf','etc/passwd','etc/group','etc/shadow','etc/gshadow','etc/machine-id','etc/subuid','etc/subgid','etc/ssh/ssh_host_')
PORTABLE=('etc/mihomo/','etc/systemd/system/','etc/fonts/','etc/xdg/','etc/gtk-','etc/environment','etc/environment.d/','etc/profile.d/','etc/locale.conf','etc/locale.gen','etc/vconsole.conf','etc/sddm','etc/lightdm/','etc/pam.d/hyprlock','usr/local/')
HARDWARE_PACKAGE=re.compile(r'^(linux\d+($|-)|nvidia|lib32-nvidia|mhwd-nvidia|cuda($|-))')


def read_json(relative):return json.loads((REPO/relative).read_text())
def names(relative):return [x.strip() for x in (REPO/relative).read_text().splitlines() if x.strip()]
def run(args,**kw):return subprocess.run([str(x) for x in args],check=True,timeout=3600,**kw)
def selected_system(path,same_hardware):
    if any(path==x or path.startswith(x) for x in NEVER_SYSTEM):return False
    if path.startswith(('etc/pacman.conf','etc/pacman-mirrors.conf','etc/pacman.d/')):return False
    return same_hardware or path.startswith(PORTABLE)


def verify():
    for section in ('home','system'):
        for record in read_json('metadata/'+section+'-files.json'):
            p=REPO/section/record['path']
            if record['type']=='symlink':
                if not p.is_symlink() or os.readlink(p)!=record['target']:raise RuntimeError('Symlink verification failed: '+str(p))
            elif record['type']=='file':
                if p.is_symlink() or not p.is_file() or hashlib.sha256(p.read_bytes()).hexdigest()!=record['sha256']:
                    raise RuntimeError('File verification failed: '+str(p))


def rebase(data,machine,target_home):
    try:text=data.decode('utf-8')
    except UnicodeDecodeError:return data
    text=text.replace(machine['home'],str(target_home))
    if machine['user']!=target_home.name:
        text=text.replace('/run/user/'+str(machine['uid']),'/run/user/'+str(os.getuid()))
    return text.encode('utf-8')


def save_and_copy(record,section,target,backup,machine):
    if record.get('redacted'):return
    source=REPO/section/record['path']
    if target.exists() or target.is_symlink():
        saved=backup/section/record['path'];saved.parent.mkdir(parents=True,exist_ok=True)
        if section=='system':run(['sudo','cp','-a','--',target,saved])
        elif target.is_symlink():saved.symlink_to(os.readlink(target))
        elif target.is_file():shutil.copy2(target,saved)
        else:raise RuntimeError('Refusing to replace a directory with a file: '+str(target))
    if record['type']=='symlink':
        link=record['target'].replace(machine['home'],str(HOME))
        if section=='system':
            run(['sudo','mkdir','-p','--',target.parent]);run(['sudo','ln','-sfn','--',link,target])
        else:
            target.parent.mkdir(parents=True,exist_ok=True)
            target.unlink(missing_ok=True);target.symlink_to(link)
    else:
        data=rebase(source.read_bytes(),machine,HOME)
        if section=='system':
            # install replaces a destination symlink rather than following it.
            import tempfile
            with tempfile.NamedTemporaryFile() as f:
                f.write(data);f.flush()
                if target.is_symlink():run(['sudo','unlink','--',target])
                run(['sudo','install','-D','-m',format(record['mode'],'o'),'-o',str(record['uid']),'-g',str(record['gid']),f.name,target])
        else:
            target.parent.mkdir(parents=True,exist_ok=True)
            if target.is_symlink():target.unlink()
            target.write_bytes(data);target.chmod(record['mode'])


def install_software(args,machine,backup):
    run(['sudo','pacman-mirrors','--api','--set-branch',machine['manjaro_branch']])
    for path in ('etc/pacman.conf','etc/pacman-mirrors.conf','etc/pacman.d/mirrorlist','etc/pacman.d/archlinuxcn-mirrorlist'):
        source=REPO/'system'/path
        if source.is_file():
            target=Path('/')/path
            if target.exists():
                saved=backup/'system'/path;saved.parent.mkdir(parents=True,exist_ok=True);run(['sudo','cp','-a','--',target,saved])
            run(['sudo','install','-D','-m','644',source,target])
    config=(REPO/'system/etc/pacman.conf').read_text()
    if '[archlinuxcn]' in config:
        # Official keyring bootstrap sequence, immediately followed by a full upgrade.
        run(['sudo','pacman','-Sy','--needed','--noconfirm','archlinuxcn-keyring'])
    run(['sudo','pacman','-Syu','--needed','--noconfirm'])
    available=set(subprocess.check_output(['pacman','-Slq'],text=True).splitlines())
    wanted=names('inventory/packages-native.txt')
    skipped=[x for x in wanted if x not in available or (not args.same_hardware and HARDWARE_PACKAGE.match(x))]
    wanted=[x for x in wanted if x not in skipped]
    if wanted:run(['sudo','pacman','-S','--needed','--noconfirm',*wanted])
    foreign=names('inventory/packages-foreign.txt')
    manual=read_json('inventory/manual-software.json')
    aur=[]
    for name in foreign:
        if name in manual['foreign_not_in_aur']:continue
        if shutil.which('yay') and subprocess.run(['yay','-Si','--',name],stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL).returncode==0:aur.append(name)
        else:skipped.append(name)
    if aur:run(['yay','-S','--needed','--noconfirm',*aur])
    installed=set(subprocess.check_output(['pacman','-Qq'],text=True).splitlines())
    for flag,path in [('--asdeps','packages-dependencies'),('--asexplicit','packages-explicit-native'),('--asexplicit','packages-explicit-foreign')]:
        selected=[x for x in names('inventory/'+path+'.txt') if x in installed]
        if selected:run(['sudo','pacman','-D',flag,*selected])
    for item in read_json('inventory/npm-global.json'):
        prefix=str(HOME/'.npm-global') if item['prefix'].startswith(machine['home']) else item['prefix']
        command=['npm','install','--global','--prefix',prefix,item['name']+'@latest','--registry=https://registry.npmjs.org']
        if item['name']=='@deepseek-ai/dsh':command.append('--allow-scripts=@deepseek-ai/dsh-subprocess-local,koffi,node-pty,protobufjs,@google/genai')
        run(command)
    skipped += [x for x in manual['foreign_not_in_aur'] if x!='codex-desktop']
    (backup/'software-needs-review.txt').write_text('\n'.join(sorted(set(skipped)))+'\n')
    if skipped:print('Packages needing manual review:',', '.join(sorted(set(skipped))))


def restore_extras(args,backup):
    if not shutil.which('rustup') and not (HOME/'.cargo/bin/rustup').exists():
        installer=backup/'rustup-init.sh'
        run(['curl','--proto','=https','--tlsv1.2','-fsSL','https://sh.rustup.rs','-o',installer])
        run(['sh',installer,'-y','--no-modify-path'])
    env=os.environ.copy();env['PATH']=str(HOME/'.cargo/bin')+':'+str(HOME/'.npm-global/bin')+':'+str(HOME/'.local/bin')+':'+env.get('PATH','')
    rust=read_json('inventory/rust-channels.json')
    for channel in rust['channels']:run(['rustup','toolchain','install',channel],env=env)
    run(['rustup','default',rust['default']],env=env)
    for name in names('inventory/rust-components.txt'):run(['rustup','component','add',name.split()[0]],env=env)
    for name in names('inventory/rust-targets.txt'):run(['rustup','target','add',name.split()[0]],env=env)
    run(['zsh','-ic','_up_official_languages koka zig'],env=env)
    for alias in read_json('inventory/manual-software.json').get('managed_python_aliases',[]):run(['uv','python','install',alias],env=env)
    for name in read_json('inventory/manual-software.json').get('cargo_packages',[]):run(['cargo','install',name,'--locked'],env=env)
    for profile in read_json('inventory/dsh-profiles.json'):
        dest=HOME/'.dsh/profiles'/profile['name'];dest.mkdir(parents=True,exist_ok=True)
        if not (dest/'package.json').exists():(dest/'package.json').write_text('{"private":true,"dependencies":{}}\n')
        for package in profile['packages']:run(['pnpm','--dir',dest,'add',package+'@latest','--registry=https://registry.npmjs.org'],env=env)
    ext=REPO/'inventory/vscode-extensions.txt'
    if shutil.which('code') and ext.exists():
        for name in names('inventory/vscode-extensions.txt'):run(['code','--install-extension',name],env=env)
    if args.third_party:
        checkout=HOME/'.local/src/codex-desktop-linux';checkout.parent.mkdir(parents=True,exist_ok=True)
        if not checkout.exists():run(['git','clone','https://github.com/ilysenko/codex-desktop-linux.git',checkout],env=env)
        for relative in ('config.toml','linux-features/features.json'):
            settings=HOME/'codex-desktop-linux'/relative
            if settings.is_file():
                (checkout/relative).parent.mkdir(parents=True,exist_ok=True)
                shutil.copy2(settings,checkout/relative)
        run(['make','-C',checkout,'bootstrap-native'],env=env)


def restore_services():
    run(['sudo','systemctl','daemon-reload'])
    available=set(line.split()[0] for line in subprocess.check_output(['systemctl','list-unit-files','--no-legend','--no-pager'],text=True).splitlines() if line.split())
    for line in read_json('inventory/system-enabled-services.json')['stdout'].splitlines():
        name=line.split()[0]
        if name in available and '@.' not in name:run(['sudo','systemctl','enable','--',name])
    for line in read_json('inventory/system-masked-services.json')['stdout'].splitlines():
        name=line.split()[0]
        if name in available:run(['sudo','systemctl','mask','--',name])
    run(['systemctl','--user','daemon-reload'])
    available=set(line.split()[0] for line in subprocess.check_output(['systemctl','--user','list-unit-files','--no-legend','--no-pager'],text=True).splitlines() if line.split())
    for line in names('inventory/user-enabled-services.txt'):
        name=line.split()[0]
        if name in available and '@.' not in name:run(['systemctl','--user','enable','--',name])


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--apply',action='store_true',help='Actually change this machine; otherwise only preview')
    parser.add_argument('--all',action='store_true',help='Software, portable system configuration, toolchains and services')
    parser.add_argument('--software',action='store_true')
    parser.add_argument('--system',action='store_true')
    parser.add_argument('--services',action='store_true')
    parser.add_argument('--toolchains',action='store_true')
    parser.add_argument('--same-hardware',action='store_true',help='Also restore recorded hardware settings, but never disk UUID files or host identity')
    parser.add_argument('--third-party',action='store_true',help='Build the community Codex desktop from its recorded upstream source')
    args=parser.parse_args()
    if args.all:args.software=args.system=args.services=args.toolchains=True
    if os.geteuid()==0:raise RuntimeError('Run as your normal desktop user; this tool uses sudo only for system operations')
    machine=read_json('inventory/machine.json');verify()
    homes=read_json('metadata/home-files.json')
    systems=[r for r in read_json('metadata/system-files.json') if selected_system(r['path'],args.same_hardware)]
    print('Snapshot date:',(REPO/'VERSION').read_text().strip())
    print('Target home:',HOME,'; source branch:',machine['manjaro_branch'])
    print('Home entries:',len(homes),'; selected system entries:',len(systems) if args.system else 0)
    print('Software: names only, latest from configured sources; no installed-version pins.')
    print('Disk UUIDs, passwords, machine identity and SSH/GPG identity keys are not overwritten.')
    if not args.apply:
        print('PREVIEW ONLY. Add --apply to perform the selected operations.');return
    if 'ID=manjaro' not in Path('/etc/os-release').read_text():raise RuntimeError('This restore is intended for an installed Manjaro system')
    backup=HOME/'.local/state/sys-proxy'/('restore-backup-'+datetime.now().strftime('%Y%m%d-%H%M%S'))
    backup.mkdir(parents=True,mode=0o700)
    if args.software:install_software(args,machine,backup)
    for record in homes:save_and_copy(record,'home',HOME/record['path'],backup,machine)
    if args.system:
        for record in systems:save_and_copy(record,'system',Path('/')/record['path'],backup,machine)
        if (REPO/'system/etc/mihomo/config.yaml').exists():
            run(['sudo','mihomo','-t','-d','/etc/mihomo','-f','/etc/mihomo/config.yaml'])
            run(['sudo','systemctl','daemon-reload'])
            run(['sudo','systemctl','start','mihomo'])
    if args.toolchains:restore_extras(args,backup)
    if shutil.which('fc-cache'):run(['fc-cache','-f'])
    if shutil.which('dconf') and (REPO/'inventory/dconf.ini').exists():
        with (REPO/'inventory/dconf.ini').open() as f:run(['dconf','load','/'],stdin=f)
    if args.system and (REPO/'system/etc/mihomo/config.yaml').exists():run(['sudo','mihomo','-t','-d','/etc/mihomo','-f','/etc/mihomo/config.yaml'])
    if args.services:restore_services()
    if args.same_hardware and args.system:
        if shutil.which('mkinitcpio'):run(['sudo','mkinitcpio','-P'])
        if Path('/boot/grub/grub.cfg').exists():run(['sudo','grub-mkconfig','-o','/boot/grub/grub.cfg'])
    run(['bash',REPO/'scripts/install.sh'])
    print('Restore completed. Backups and package review list:',backup)
    print('Review display/disk/network settings, then reboot manually. Sign in to applications again.')


if __name__=='__main__':
    try:main()
    except (OSError,ValueError,RuntimeError,subprocess.SubprocessError) as error:
        print('Restore stopped:',error,file=sys.stderr);sys.exit(1)
