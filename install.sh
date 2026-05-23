#!/usr/bin/env bash
# QA-Agent installer
# 用法（在你的 web 项目根目录运行）：
#   curl -fsSL https://raw.githubusercontent.com/Zechee/qa-agent/main/install.sh | bash
# 或：
#   bash <(curl -fsSL https://raw.githubusercontent.com/Zechee/qa-agent/main/install.sh)
#
# 可选环境变量：
#   QA_AGENT_REF=main           # 想锁版本就写 tag/commit，例如 v1.1
#   QA_AGENT_DEST=.qa-agent     # 安装到的目录，默认当前项目根下的 .qa-agent
#   QA_AGENT_FORCE=1            # 覆盖已存在的 .qa-agent

set -euo pipefail

REPO="Zechee/qa-agent"
REF="${QA_AGENT_REF:-main}"
DEST="${QA_AGENT_DEST:-.qa-agent}"
FORCE="${QA_AGENT_FORCE:-0}"

bold() { printf '\033[1m%s\033[0m\n' "$*"; }
info() { printf '  • %s\n' "$*"; }
fail() { printf '\033[31m✗ %s\033[0m\n' "$*" >&2; exit 1; }
ok()   { printf '\033[32m✓ %s\033[0m\n' "$*"; }

bold "QA-Agent installer (ref=$REF, dest=$DEST)"

# 1. 安全检查：当前目录是否像一个项目根
if [ ! -e package.json ] && [ ! -e pyproject.toml ] && [ ! -e go.mod ] && [ ! -e Cargo.toml ] && [ ! -e .git ]; then
  info "当前目录没有检测到 package.json / pyproject.toml / go.mod / Cargo.toml / .git"
  printf "  继续安装到 \033[1m%s\033[0m 吗？[y/N] " "$(pwd)"
  read -r ans </dev/tty || ans=N
  case "$ans" in [yY]|[yY][eE][sS]) : ;; *) fail "已取消";; esac
fi

# 2. 目的地冲突
if [ -e "$DEST" ]; then
  if [ "$FORCE" = "1" ]; then
    info "QA_AGENT_FORCE=1 → 删除已存在的 $DEST"
    rm -rf "$DEST"
  else
    fail "$DEST 已存在。要覆盖请加 QA_AGENT_FORCE=1，要换路径请改 QA_AGENT_DEST"
  fi
fi

# 3. 选择下载方式
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

download_tarball() {
  local url="https://codeload.github.com/${REPO}/tar.gz/${REF}"
  info "下载 $url"
  if command -v curl >/dev/null 2>&1; then
    curl -fsSL "$url" -o "$TMP/src.tar.gz"
  elif command -v wget >/dev/null 2>&1; then
    wget -qO "$TMP/src.tar.gz" "$url"
  else
    fail "缺少 curl 或 wget"
  fi
  tar -xzf "$TMP/src.tar.gz" -C "$TMP"
  # 解压目录名形如 qa-agent-<ref>
  EXTRACTED="$(find "$TMP" -mindepth 1 -maxdepth 1 -type d -name "qa-agent-*" | head -n1)"
  [ -n "$EXTRACTED" ] || fail "解压失败"
}

download_tarball

# 4. 校验关键文件
SRC="$EXTRACTED/.qa-agent"
[ -d "$SRC" ]                          || fail "源包里没找到 .qa-agent/ 目录"
[ -f "$SRC/AGENTS.md" ]                || fail "源包里没找到 AGENTS.md"
[ -d "$SRC/skills" ]                   || fail "源包里没找到 skills/"

# 5. 复制
mkdir -p "$(dirname "$DEST")"
cp -R "$SRC" "$DEST"
ok "已安装 $DEST"

# 6. 写一个空的 run/ 占位 + gitignore
mkdir -p "$DEST/run"
cat > "$DEST/run/.gitignore" <<'EOF'
# QA-Agent 每次运行产生的临时产物，默认不入仓
*
!.gitignore
EOF

# 7. 顶层 .gitignore 追加（若是 git 仓库且未忽略）
if [ -d .git ] && [ -f .gitignore ] && ! grep -q '\.qa-agent/run/' .gitignore 2>/dev/null; then
  printf '\n# QA-Agent run artifacts\n.qa-agent/run/\n' >> .gitignore
  info "已追加 .qa-agent/run/ 到 .gitignore"
fi

# 8. 友好提示
cat <<EOF

$(bold "下一步：")
  1. 在 Docs/PRD.md 或 requirements.md 写下你的产品需求（QA-Agent 会自动抽取）
  2. 打开 Codex / Claude Code / Copilot Chat，在本项目根目录发：

       请按 .qa-agent/AGENTS.md 对当前项目做完整 QA。
       需求来源：Docs/PRD.md
       模式：M3

  3. 报告会落到 .qa-agent/run/<timestamp>/qa-report.md

$(bold "模式可选：")
  M1 = 只抽需求（产品阶段）
  M2 = 抽需求 + 功能测试（CI 推荐）
  M3 = 完整：功能 + UI 审计 + AI 味检测（上线前）

EOF
ok "Done."
