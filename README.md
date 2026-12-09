# Manjaro 工作站配置恢复仓库

本地工作目录默认为 `~/sys_proxy`，推送目标使用本地 Git 的 `origin`。

这里保存系统与应用配置、软件名称及来源、服务状态、字体和壁纸，并提供新装 Manjaro 的恢复程序。公开快照中的密码、令牌、订阅链接、个人用户名、邮箱、主机名、Wi-Fi 名称等敏感内容统一替换为 `xxxxxx`。每次采集先脱敏再提交。原始配置保留在本机，恢复后需要在对应软件中重新填写凭据。凭据数据库、已知主机记录和输入法学习记录整体保存为占位内容，恢复时跳过这些文件。

## 软件与日期版本

- `up` 管理的软件只保存名称、来源和安装方式，**不记录或固定安装版本**。包括 pacman/AUR、npm、Rust、Koka、Zig、DeepSeek TUI 等。
- 恢复时使用对应软件源当时提供的最新软件。包名本身（如 `linux73`）以及原配置中功能所需的字段、路径不做破坏性改写。
- `VERSION` 和 Git 标签使用北京时间 `YYYY-MM-DD`，表示**配置快照日期**，不是软件版本。
- 这是配置恢复仓库。项目源码、个人文档、整个虚拟环境、安装包缓存不在范围内。滚动发行版的新版软件或不同硬件可能需要适配，不能据此还原相同的程序二进制。

## 内容索引

| 路径 | 内容 |
| --- | --- |
| `inventory/applications.tsv`、`applications.json` | 系统和用户启动器中的应用名称、启动命令 |
| `inventory/packages-*.txt` | 全部包名、原生/外来包、显式安装/依赖、孤立依赖清单，无版本 |
| `inventory/npm-global.json` | npm 全局软件名称和安装前缀，无版本 |
| `inventory/dsh-profiles.json` | DeepSeek profile 和所需 npm 包名称，无锁定版本 |
| `inventory/manual-software.json` | 官方语言工具链、手工软件来源、显卡配置名称 |
| `inventory/*services*`、`*unit-files*` | 系统及用户服务启用、屏蔽状态 |
| `inventory/dconf.ini` | 桌面设置的可迁移文本导出 |
| `home/` | 对应用户 HOME 的配置、脚本、字体、桌面入口和壁纸 |
| `system/etc/` | 系统配置，包括 Mihomo、网络、包源、PAM、systemd、驱动等 |
| `system/usr/local/` | 本机安装在 `/usr/local` 下的脚本和配置 |
| `metadata/*-files.json` | 原文件权限、链接目标和内容校验值 |
| `metadata/*-excluded.json` | 排除或未能读取的文件及原因 |

用户配置覆盖 Hyprland/Hypridle/Hyprlock、Waybar 及本地修补版、Wofi、Kanshi、Kitty、SwayNC、GTK/Qt/Xfce、Fcitx5/Rime、Neovim、Code OSS、OBS、终端代理环境、Codex 配置、Git/SSH 客户端设置等。Firefox 仅保存偏好设置、扩展和外观设置，不保存浏览历史、Cookies、保存的密码或登录状态。

明确排除 SSH/GPG 私钥、OAuth 登录文件、系统密码数据库、机器身份密钥、密钥环、运行时缓存和历史。新系统需要重新创建用户密码、配置 SSH/GPG 私钥、重新登录软件。包含 PEM 私钥的文件也会被排除。查看排除清单了解实际覆盖边界。

## 在新装的 Manjaro 上恢复

先完成官方安装，创建普通用户，确认网络和 sudo 可用，再配置仓库访问。旧机私钥不在仓库中，需要自行安全转移或创建新密钥。

```bash
sudo pacman -Syu --needed git python
git clone ssh://git@ssh.github.com:443/xxxxxx/sys_proxy.git ~/sys_proxy
chmod 700 ~/sys_proxy
cd ~/sys_proxy
python3 scripts/restore.py --all
```

上面的恢复程序默认**只预览**。检查输出后，在同一台电脑重装、显卡等硬件相同时执行：

```bash
python3 scripts/restore.py --apply --all --same-hardware --third-party
```

换电脑时不要加 `--same-hardware`：

```bash
python3 scripts/restore.py --apply --all --third-party
```

程序会配置记录的 Manjaro 分支与软件源，安装最新原生包和可用的 AUR 包，恢复用户配置，重建 npm/语言工具链与 DeepSeek profiles，再恢复选定的系统配置和服务。`--third-party` 会从已记录的社区桌面软件上游构建 Codex Desktop；不加此参数则需自行安装该软件。

仅恢复用户配置：

```bash
python3 scripts/restore.py --apply
```

已有目标文件会备份到 `~/.local/state/sys-proxy/restore-backup-日期时间/`。源 HOME 路径会替换为目标用户 HOME。软件源已移除的包和没有可用来源的外来包会写入 `software-needs-review.txt`，不会安装不明同名替代品。历史遗留的外来包 `linux-headers` 需要人工判断，不能把 Arch 的内核头文件机械套到 Manjaro 内核。

`--same-hardware` 才会应用记录的显卡、驱动、内核启动等机器相关配置，并重建 initramfs/GRUB 配置。即便指定此参数，也不会覆盖新安装的 `fstab`、`crypttab`、主机名、hosts、DNS 动态链接、用户/密码数据库和机器身份。重新分区后 UUID 会变化，必须保留新安装生成的挂载和解密配置。

恢复结束后核对显示器、磁盘、网络与服务，手动重启。在不同硬件上，Hyprland/Kanshi 的显示器端口名和部分本地源码路径仍可能需要调整。恢复脚本不会克隆个人项目，也不会还原未保存的应用会话。

## 每月首次 up 自动刷新

安装命令：

```bash
bash scripts/install.sh
source ~/.zshrc
```

它只安装一个 root 所有的**只读配置导出器**和用户入口 `sys-proxy-sync`，并在现有 `up` 的升级开始前增加一次调用，不替换现有更新流程。

规则：

1. 采用 `Asia/Shanghai` 时区，以月份为单位判断；当月第一次 `up` 保存升级前的当前配置。
2. 如果 1 号没有运行 `up`，在当月第一次实际运行时补做，版本号为实际采集当天的日期。
3. 保存配置、提交、创建日期标签，原子推送 `main` 和标签。
4. 仅在推送成功后记录“本月已同步”。失败会保留待上传记录，下次 `up` 先重试。快照失败会报告错误，原有升级仍继续。
5. 当月后续 `up` 立即跳过，不再次导出、不重复上传。初始化时生成的首份快照计入当前月份。
6. 同时运行多个 `up` 时，文件锁保证只有一个快照任务执行。已有日期标签不会被强制覆盖。

单次推送默认最多等待 15 分钟，适应首次字体、词典、壁纸等较大的传输；该时限可在 `config/policy.json` 调整。超时不会删除本地版本，后续会重试上传。

查看状态：

```bash
sys-proxy-sync status
```

手动触发“本月如有需要则同步”：

```bash
sys-proxy-sync monthly
```

只采集到本地、不上传：`sys-proxy-sync capture`。需要先生成本地提交和日期标签、检查后再上传时，用 `sys-proxy-sync prepare`，再运行 `sys-proxy-sync monthly`。对当天尚无日期标签的手动额外快照，可用 `sys-proxy-sync sync`；已有日期标签保持不可变。

本地成功状态 `state.json`、待上传队列 `pending/`、锁和恢复备份位于 `~/.local/state/sys-proxy/`，不提交到 Git。断网也会先保存本月的本地日期版本，联网后按日期顺序补传；跨月仍会保留新月份第一次运行时的快照。修改 `scripts/export-system.py` 后，要重新运行 `scripts/install.sh` 更新 root 所有的导出器。恢复仓库里的 Hyprlock 独立 PAM 规则时，应在今后 pambase 调整系统认证策略后同步检查。

## 验证与维护

```bash
python3 scripts/selftest.py
python3 scripts/snapshot.py audit
python3 scripts/restore.py --all --same-hardware
```

这些检查不执行实际系统恢复。完整恢复仅应在新装系统或测试虚拟机中验证，不能用当前工作站覆盖自己来冒充验证。

采用的上游方式：[GitHub SSH 443](https://docs.github.com/en/authentication/troubleshooting-ssh/using-ssh-over-the-https-port)、[Arch Linux CN 软件源及 keyring](https://wiki.archlinuxcn.org/zh-cn/Arch_Linux_%E4%B8%AD%E6%96%87%E7%A4%BE%E5%8C%BA%E4%BB%93%E5%BA%93)、[社区 Codex Desktop 构建入口](https://github.com/ilysenko/codex-desktop-linux#install)。
