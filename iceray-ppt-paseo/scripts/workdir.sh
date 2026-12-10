#!/usr/bin/env bash
# 管理 iceray-ppt-paseo 工人工作文件夹：<工作根>/.iceray-ppt/workdirs/<名字>/
# <名字> 同时作为 paseo 子会话标题（[PPT/<role>] <名字>）。参考自 fable5.2-working-paseo/scripts/workdir.sh。
# 用法:
#   workdir.sh list                                         列出已有的工作文件夹和各自的任务
#   workdir.sh ensure <名字> <任务ID> <一句话目标> [--merge]
#       不存在 → 新建（带 TASK.md），stdout 输出绝对路径
#       已存在且属于同一任务ID → 复用（返工）；属于别的任务 → 退出码 3，除非带 --merge
#   workdir.sh log <名字> <一行记录>                        往 TASK.md 追加一条派工记录
# 环境变量: IP_PROJECT 覆盖工作根目录（默认当前目录）
set -euo pipefail

PROJECT="${IP_PROJECT:-$PWD}"
ROOT="$PROJECT/.iceray-ppt/workdirs"

check_name() {
  [[ "$1" =~ ^[A-Za-z0-9][A-Za-z0-9._-]{0,47}$ ]] || {
    echo "名字不合规: '$1'（只用字母、数字、. _ -，≤48 字符，例如 ds-audit、fable-refine）" >&2; exit 64; }
}
field() { sed -n "s/^- $2：//p" "$1" 2>/dev/null | head -1; }

cmd="${1:-}"; shift || true
case "$cmd" in
  list)
    [ -d "$ROOT" ] || { echo "（$ROOT 还不存在，没有已有任务）"; exit 0; }
    found=0
    for d in "$ROOT"/*/; do
      [ -d "$d" ] || continue; found=1
      n="$(basename "$d")"; t="$d/TASK.md"
      printf '%s\t任务=%s\t建立=%s\t目标=%s\n' "$n" "$(field "$t" 任务ID)" "$(field "$t" 建立)" "$(field "$t" 目标)"
    done
    [ "$found" = 1 ] || echo "（$ROOT 下没有已有任务）" ;;
  ensure)
    [ $# -ge 3 ] || { echo "用法: workdir.sh ensure <名字> <任务ID> <一句话目标> [--merge]" >&2; exit 64; }
    name="$1"; task="$2"; goal="$3"; merge="${4:-}"
    check_name "$name"
    wd="$ROOT/$name"
    if [ -d "$wd" ]; then
      if [ -f "$wd/TASK.md" ]; then
        old="$(field "$wd/TASK.md" 任务ID)"
        if [ -n "$old" ] && [ "$old" != "$task" ] && [ "$merge" != "--merge" ]; then
          echo "工作文件夹已存在且属于任务 '$old'：$wd" >&2
          echo "同一件事请加 --merge；不同任务请换一个新名字" >&2
          exit 3
        fi
        [ "$old" = "$task" ] || printf -- '- %s 并入任务 %s：%s\n' "$(date '+%F %T')" "$task" "$goal" >> "$wd/TASK.md"
      else
        cat > "$wd/TASK.md" <<EOF
# $name

- paseo 会话名：[PPT/<role>] $name
- 任务ID：$task
- 目标：$goal
- 建立：$(date '+%F %T')

## 记录

EOF
      fi
    else
      mkdir -p "$wd"
      cat > "$wd/TASK.md" <<EOF
# $name

- paseo 会话名：[PPT/<role>] $name
- 任务ID：$task
- 目标：$goal
- 建立：$(date '+%F %T')

## 记录

EOF
    fi
    echo "$wd" ;;
  log)
    [ $# -ge 2 ] || { echo "用法: workdir.sh log <名字> <一行记录>" >&2; exit 64; }
    check_name "$1"
    [ -f "$ROOT/$1/TASK.md" ] || { echo "没有这个工作文件夹: $ROOT/$1" >&2; exit 1; }
    printf -- '- %s %s\n' "$(date '+%F %T')" "$2" >> "$ROOT/$1/TASK.md" ;;
  *)
    echo "用法: workdir.sh list | ensure <名字> <任务ID> <一句话目标> [--merge] | log <名字> <一行记录>" >&2; exit 64 ;;
esac
