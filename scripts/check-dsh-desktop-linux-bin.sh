#!/usr/bin/env bash
# 检查 ffyfox/dsh-desktop-linux 最新的 Linux x86_64 Arch 包产物。
# 输出 JSON:{"pkgver": "0.3.0alpha1", "_assetrel": 1}
#
# 该 fork 在上游 deepseek-ai/deepseek-harness 桌面端(官方自 0.3.0 起只提供 x64 AppImage)的
# 基础上打补丁构建 Linux 版,每个 Release 同时提供 deb/AppImage/rpm 与 Arch 包
# (dsh-desktop-linux-<pkgver>-<pkgrel>-<arch>.pkg.tar.zst);本包只封装 x86_64 的 Arch 包
# (PKGBUILD 顶部有理由),其余产物忽略。
#
# pkgver 逐字取资产文件名里的版本串(与该 fork PKGBUILD 的 pkgver 一致),_assetrel 取它后面的
# pkgrel —— 本包自己的 pkgrel 固定 1,资产 URL 里的那个必须单独跟。
#
# 约定:Release tag 必须是 v<版本串>,因为 PKGBUILD 的下载 URL 按 v$pkgver 拼。对不上就报错,
# 让 CI 停下来,而不是悄悄给出一个下不动的 URL。
#
# Release 里可能混有历史版本线(如 0.1.7rc2 的补丁发布在 0.2.0 之后),所以候选集按 pacman
# 的 vercmp 语义取最大值,而不是取 API 返回的第一项;版本串的拼法(0.3.0alpha1 与
# 0.3.0alpha.1 谁大)也交给 vercmp,与 pacman 自己的判断保持一致。
#
# 局限:该 fork 用同一个 pkgver 重建(只改 pkgrel)时 pkgver 不变,nvchecker 不会报更新,
# 此时需要手工更新 PKGBUILD 的 _assetrel 并重算校验和。
set -euo pipefail

command -v vercmp >/dev/null || { echo "error: 需要 pacman 提供的 vercmp" >&2; exit 1; }

api='https://api.github.com/repos/ffyfox/dsh-desktop-linux/releases?per_page=100'

# 有 GITHUB_TOKEN 时带上(CI 里由 workflow 提供),避免匿名请求撞速率限制
auth=()
if [[ -n "${GITHUB_TOKEN:-}" ]]; then
  auth=(-H "Authorization: Bearer $GITHUB_TOKEN")
fi

tmp="$(mktemp)"
trap 'rm -f "$tmp"' EXIT

curl -fsSL "${auth[@]}" -H 'Accept: application/vnd.github+json' "$api" -o "$tmp"

python3 - "$tmp" <<'PY'
import functools
import json
import re
import subprocess
import sys

# 资产文件名:dsh-desktop-linux-<pkgver>-<pkgrel>-x86_64.pkg.tar.zst
asset_re = re.compile(r"^dsh-desktop-linux-(.+)-(\d+)-x86_64\.pkg\.tar\.zst$")


def vercmp(a, b):
    """pacman 的 vercmp:返回 -1/0/1。版本谁大这个问题只有它能给准确答案。"""
    out = subprocess.run(["vercmp", a, b], capture_output=True, text=True, check=True)
    return int(out.stdout.strip())


with open(sys.argv[1]) as f:
    releases = json.load(f)

if not isinstance(releases, list) or not releases:
    sys.exit("error: GitHub releases API 返回异常(不是非空数组)")

candidates = []
for release in releases:
    tag = release.get("tag_name") or ""
    for asset in release.get("assets") or []:
        m = asset_re.fullmatch(asset["name"])
        if not m:
            continue
        version, pkgrel = m.group(1), int(m.group(2))
        if tag != f"v{version}":
            sys.exit(f"error: {asset['name']} 所在的 Release tag 是 {tag},不是 v{version};"
                     "PKGBUILD 的下载 URL 按 v<版本串> 拼,先改 PKGBUILD 再放行")
        candidates.append((version, pkgrel))

if not candidates:
    sys.exit("error: 没有任何 Release 提供 x86_64 的 Arch 包产物")


def compare(x, y):
    return vercmp(f"{x[0]}-{x[1]}", f"{y[0]}-{y[1]}")


version, pkgrel = max(candidates, key=functools.cmp_to_key(compare))
json.dump({"pkgver": version, "_assetrel": pkgrel}, sys.stdout)
print()
PY
