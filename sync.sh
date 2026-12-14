#!/usr/bin/env bash
# 把技能书里的技能同步到本机各个 agent 的 skills 目录。
# 用法：
#   ./sync.sh                                   # 全部技能 → 全部目标
#   ./sync.sh release-todo                      # 指定技能 → 全部目标
#   ./sync.sh release-todo api-testing          # 多个技能
#   ./sync.sh release-todo --to ~/.claude/skills --to ~/.pi/agent/skills
set -euo pipefail

SRC_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# 存这套个人技能的目标目录（不存在则跳过并提示）
DEFAULT_TARGETS=(
  "$HOME/.pi/agent/skills"
  "$HOME/.claude/skills"
  "$HOME/.codex/skills"
  "$HOME/.cursor/skills"
  "$HOME/.config/opencode/skills"
  "$HOME/.joycode/skills"
  "$HOME/.joyit/skills"
)

SKILLS=()
TARGETS=()
while [[ $# -gt 0 ]]; do
  case "$1" in
    --to) shift; TARGETS+=("$1"); shift ;;
    -h|--help) sed -n '2,7p' "${BASH_SOURCE[0]}" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) SKILLS+=("$1"); shift ;;
  esac
done

if [[ ${#SKILLS[@]} -eq 0 ]]; then
  for d in "$SRC_DIR"/*/; do
    [[ -f "$d/SKILL.md" ]] && SKILLS+=("$(basename "$d")")
  done
fi
[[ ${#TARGETS[@]} -eq 0 ]] && TARGETS=("${DEFAULT_TARGETS[@]}")

fail=0
for skill in "${SKILLS[@]}"; do
  src="$SRC_DIR/$skill"
  if [[ ! -f "$src/SKILL.md" ]]; then echo "跳过 ${skill}：源目录没有 SKILL.md"; fail=1; continue; fi
  ver="$(grep -m1 -E '^  version:' "$src/SKILL.md" | sed -E 's/.*"(.*)".*/\1/')"
  for t in "${TARGETS[@]}"; do
    if [[ ! -d "$t" ]]; then echo "跳过 ${t}（目录不存在）"; continue; fi
    mkdir -p "$t/$skill"
    # rsync 覆盖并删除目标侧多余文件，保证与源完全一致
    rsync -a --delete --exclude=".DS_Store" --exclude=".git" "$src/" "$t/$skill/"
    if diff -rq -x ".DS_Store" -x ".git" "$src" "$t/$skill" >/dev/null; then
      echo "✓ $skill v${ver:-?} → $t/$skill"
    else
      echo "✗ ${skill} 同步后仍不一致：$t/$skill"; fail=1
    fi
  done
done

echo "完成：${#SKILLS[@]} 个技能 × ${#TARGETS[@]} 个目标"
exit $fail
