# AUR 包维护仓库

lingdiansr 维护的 AUR 包集合。单一 git 仓库统一管理全部包源码与自动化脚本,由 GitHub Actions 每日自动检查上游版本、构建验证并发布到 AUR;用户通过 AUR 安装时在本地自行构建。

## 包列表

| 包名 | 说明 | 版本检测 |
|---|---|---|
| [steamcommunity302](https://aur.archlinux.org/packages/steamcommunity302) | 羽翼城制作的 Steam/GitHub 反代加速工具(`s302` 启动) | dogfight360 博客(脚本解析) |
| [1panel-v2-bin](https://aur.archlinux.org/packages/1panel-v2-bin) | 1Panel v2 开源 Linux 服务器运维面板官方二进制 | 官方 CDN |
| [usbeam-hosts-editor](https://aur.archlinux.org/packages/usbeam-hosts-editor) | 羽翼城制作的 UsbEAm Hosts Editor(`uhe` 启动) | dogfight360 博客(脚本解析) |
| [jetbrains-lxgw-nerd-mono-ttf](https://aur.archlinux.org/packages/jetbrains-lxgw-nerd-mono-ttf) | JetBrains Mono + 霞鹜文楷合并 Nerd Font(2:1 CJK 比例) | GitHub tag |
| [dsh-desktop-linux-bin](https://aur.archlinux.org/packages/dsh-desktop-linux-bin) | DeepSeek Harness 桌面端 Linux 预构建包 | GitHub Release Arch 包(脚本解析) |
| [securelink](https://aur.archlinux.org/packages/securelink) | 网宿 SecureLink SDP/零信任客户端(Ubuntu GUI 版) | 手动更新(官网 WAF 无版本锚点) |
| [libfprint-fpc-disum](https://aur.archlinux.org/packages/libfprint-fpc-disum) | libfprint with the FPC Disum 10a5:9201 fingerprint driver | GitHub tag |
| [typora-community-plugin](https://aur.archlinux.org/packages/typora-community-plugin) | Typora 社区插件系统(插件市场/命令面板/多标签工作区) | GitHub tag |
| [srun-portal-bin](https://aur.archlinux.org/packages/srun-portal-bin) | 深澜 Srun 门户认证与断线重连客户端预构建包 | GitHub tag |
| [zotero-pdf2zh-system](https://aur.archlinux.org/packages/zotero-pdf2zh-system) | Zotero PDF2zh 插件本地翻译服务端(Release server.zip + 系统 Python 依赖) | GitHub tag |
| [ipclue-bin](https://aur.archlinux.org/packages/ipclue-bin) | GeoClue2 兼容的 IP 定位服务预构建包(上游 Arch 包,替代 geoclue) | GitHub tag |

## 目录结构

```
.
├── <包名>/               # 每个包一个目录:PKGBUILD + .SRCINFO + install 等
├── scripts/
│   ├── check-<pkg>.sh    # 需要额外解析的源的版本检测脚本(Release asset 名/博客/CDN)
│   ├── update-version.sh # 改版本、重置 pkgrel、重算校验和、重生成 .SRCINFO
│   ├── apply-updates.py  # 将更新 JSON 的 key 应用到 PKGBUILD
│   └── publish.sh        # 推送包到 AUR(幂等,无差异自动跳过)
├── nvchecker.toml        # nvchecker 版本检测配置
├── old.json              # 各包已跟踪的版本(增量检测基准)
├── new.json              # nvchecker 运行产物(gitignore)
└── .github/workflows/
    ├── check-updates.yml # 每日检测 + 自动更新 + 直推后发布
    └── publish-aur.yml   # main 推送/PR 合并后发布,也可被更新流程直接调用
```

## 自动化更新流程

[check-updates.yml](.github/workflows/check-updates.yml) 每日北京时间 08:00(UTC 00:00) 运行(也可手动触发),分四阶段:

1. **check** — `nvchecker` 对比 `old.json` 检测上游新版本。GitHub tag 源直接走 API;需要额外解析的源(Release asset 名、博客页面、CDN)由 `scripts/check-<pkg>.sh` 给出。
2. **update**(按包并行 matrix)— `update-version.sh` 修改 PKGBUILD(含派生变量)、重置 `pkgrel`、重算 sha256sum、重生成 .SRCINFO;随后 `makepkg` 构建验证。artifact 只含包脚本(构建产物已清理,用户本地自行构建)。

   依赖本身只在 AUR 上的包(typora-community-plugin → typora)容器里装不上依赖,构建验证自动改用 `--nodeps`,只验证能构建出包。
3. **commit / pr** — 同步 `old.json` 并提交 main;或按模式开 PR。
4. **publish** — 直推模式由 `check-updates.yml` 在提交后直接调用 `publish-aur.yml`; GitHub Actions 的 `GITHUB_TOKEN` 推送不会再次触发 `push` workflow。PR 模式由 main 合并后的 push 触发发布；手动触发时发布全部包。

### 运行模式

| 模式 | 行为 | 启用方式 |
|---|---|---|
| 直推(默认) | 检测到更新 → 构建 → 提交 main → 发布变更包到 AUR | 不设 `PR_MODE` |
| PR | 检测到更新 → 开 PR → review 合并 main → 发布变更包到 AUR | 仓库变量 `PR_MODE=true`,或手动触发时勾选 `pr_mode` |

## 本地维护

```bash
# 检查某包是否有上游更新
nvchecker --file nvchecker.toml && nvcmp --file nvchecker.toml

# 手动更新一个包到指定版本(会重算校验和、重生成 .SRCINFO)
scripts/update-version.sh <包名> <新版本>

# 手动发布包到 AUR(需要 ~/.ssh 配置 aur 密钥与 git 身份)
scripts/publish.sh <包名>
```

`publish.sh` 幂等:与 AUR 无差异自动跳过;不在 AUR 上的包自动跳过。

## GitHub 配置

首次推送后需在仓库 Settings 配置:

**Secrets**(发布必需):
- `AUR_SSH_KEY` — AUR 账号注册的 SSH 私钥(AUR 要求专用密钥,勿与其他服务共用)
- `AUR_USER_NAME` / `AUR_USER_EMAIL` — 提交身份

**Variables**(可选):
- `PR_MODE` — `true` 时定时任务走 PR 模式

**Workflow 权限**:Settings → Actions → General → *Read and write permissions*(workflow 需推送 main、开 PR)。

## 仓库许可证

本仓库中由维护者编写的打包定义、安装与自动化脚本、CI 和配置文件使用
[GNU AGPL-3.0-or-later](LICENSE)。各 `PKGBUILD` 的 `license=()` 字段描述其
所打包上游载荷的许可证，不会因本仓库许可证而改变。发布到 AUR 时仅提交包
自身所需的文件，不复制本仓库根许可证。
