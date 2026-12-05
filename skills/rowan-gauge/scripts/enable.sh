#!/bin/bash
set -euo pipefail

skill_dir=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
asset="$skill_dir/assets/emerald-runtime.zip"
requirement='anchor apple generic and identifier "net.onemux.emerald-usage" and certificate leaf[subject.OU] = "BDW9YRZ7TV" and certificate leaf[field.1.2.840.113635.100.6.1.13] exists'

verify_app() {
  /usr/bin/codesign --verify --strict --all-architectures -R="$requirement" "$1"
}

# Publish a complete, verified version. An older, running copy can finish normally.
prepare_runtime() (
  set -eu
  umask 077
  local cache=$1 expected actual target work app_name='Rowan Gauge.app'
  read -r expected < "$skill_dir/assets/runtime.sha256" || return 1
  actual=$(/usr/bin/shasum -a 256 "$asset") || return 1
  actual=${actual%% *}
  if [[ "$actual" != "$expected" ]]; then
    echo 'Usage component check failed. Reinstall the Skill. / 用量组件校验失败，请重新安装 Skill。' >&2
    return 1
  fi
  target="$cache/$actual/$app_name"
  if [[ ! -d "$target" ]]; then
    mkdir -p "$cache" || return 1
    work=$(/usr/bin/mktemp -d "$cache/.prepare.XXXXXXXX") || return 1
    trap '/bin/rm -rf "$work"' EXIT
    mkdir "$work/$actual" || return 1
    /usr/bin/ditto -x -k "$asset" "$work/$actual" || return 1
    verify_app "$work/$actual/$app_name" || return 1
    /bin/mv "$work/$actual" "$cache/" 2>/dev/null || [[ -d "$target" ]] || return 1
  fi
  verify_app "$target" || return 1
  printf '%s\n' "$target"
)

main() {
  if [[ $(uname -s) != Darwin ]]; then
    echo 'Rowan Gauge requires Codex on macOS. / 祖母绿用量栏目前支持 Mac 版 Codex。' >&2
    return 1
  fi
  local app
  app=$(prepare_runtime "$HOME/Library/Application Support/Emerald Usage/skill-runtime") || return 1
  /usr/bin/open "$app"
}
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then main "$@"; fi
