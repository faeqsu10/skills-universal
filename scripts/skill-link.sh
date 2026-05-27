#!/usr/bin/env bash
# skill-link - 마스터 디렉토리의 스킬을 Claude Code와 Codex 양쪽에
# 심볼릭 링크로 등록/해제/동기화하는 스크립트.
#
# 환경변수로 디렉토리 위치를 오버라이드할 수 있다:
#   SKILL_MASTER_DIR (기본: ~/skill-test/master)
#   SKILL_CLAUDE_DIR (기본: ~/skill-test/claude-fake/skills)
#   SKILL_CODEX_DIR  (기본: ~/skill-test/codex-fake/skills)

set -euo pipefail

MASTER_DIR="${SKILL_MASTER_DIR:-$HOME/skill-test/master}"
CLAUDE_DIR="${SKILL_CLAUDE_DIR:-$HOME/skill-test/claude-fake/skills}"
CODEX_DIR="${SKILL_CODEX_DIR:-$HOME/skill-test/codex-fake/skills}"

usage() {
  cat <<EOF
Usage: $0 <command> [skill-name]

Commands:
  link <name>     마스터의 스킬을 Claude/Codex 양쪽에 심볼릭 연결
  unlink <name>   양쪽 심볼릭 해제 (마스터는 보존)
  sync            마스터의 모든 스킬을 양쪽에 일괄 등록
  list            현재 등록 상태 출력
  check <name>    이름의 SKILL.md를 양쪽에서 동일하게 읽는지 검증

Env:
  SKILL_MASTER_DIR=$MASTER_DIR
  SKILL_CLAUDE_DIR=$CLAUDE_DIR
  SKILL_CODEX_DIR=$CODEX_DIR
EOF
}

ensure_dirs() {
  mkdir -p "$CLAUDE_DIR" "$CODEX_DIR"
}

cmd_link() {
  local name="$1"
  local src="$MASTER_DIR/$name"
  [[ -d "$src" ]] || { echo "Error: master에 '$name'이 없습니다: $src" >&2; exit 1; }
  ensure_dirs
  for tgt in "$CLAUDE_DIR/$name" "$CODEX_DIR/$name"; do
    if [[ -L "$tgt" ]]; then
      local current
      current="$(readlink "$tgt")"
      if [[ "$current" == "$src" ]]; then
        echo "  ok: $tgt (이미 연결됨)"
      else
        echo "  WARN: $tgt -> $current (다른 곳을 가리킴, 건드리지 않음)"
      fi
    elif [[ -e "$tgt" ]]; then
      echo "  WARN: $tgt 가 일반 파일/디렉토리입니다 (안전을 위해 건너뜀)"
    else
      ln -s "$src" "$tgt"
      echo "  linked: $tgt -> $src"
    fi
  done
}

cmd_unlink() {
  local name="$1"
  for tgt in "$CLAUDE_DIR/$name" "$CODEX_DIR/$name"; do
    if [[ -L "$tgt" ]]; then
      rm "$tgt"
      echo "  unlinked: $tgt"
    elif [[ -e "$tgt" ]]; then
      echo "  WARN: $tgt 는 심볼릭이 아닙니다 (건너뜀)"
    else
      echo "  -: $tgt (없음)"
    fi
  done
}

cmd_sync() {
  ensure_dirs
  shopt -s nullglob
  for dir in "$MASTER_DIR"/*/; do
    cmd_link "$(basename "$dir")"
  done
}

cmd_list() {
  echo "Master: $MASTER_DIR"
  if [[ -d "$MASTER_DIR" ]]; then
    for d in "$MASTER_DIR"/*/; do
      [[ -d "$d" ]] && echo "  - $(basename "$d")"
    done
  fi
  echo
  for label in claude codex; do
    if [[ "$label" == claude ]]; then dir="$CLAUDE_DIR"; else dir="$CODEX_DIR"; fi
    echo "$label: $dir"
    if [[ -d "$dir" ]]; then
      for entry in "$dir"/*; do
        [[ -e "$entry" || -L "$entry" ]] || continue
        if [[ -L "$entry" ]]; then
          echo "  - $(basename "$entry") -> $(readlink "$entry")"
        else
          echo "  - $(basename "$entry") (real)"
        fi
      done
    fi
    echo
  done
}

cmd_check() {
  local name="$1"
  local m="$MASTER_DIR/$name/SKILL.md"
  local c="$CLAUDE_DIR/$name/SKILL.md"
  local x="$CODEX_DIR/$name/SKILL.md"
  for f in "$m" "$c" "$x"; do
    if [[ ! -f "$f" ]]; then
      echo "  MISSING: $f"
      return 1
    fi
  done
  local mh ch xh
  mh="$(sha256sum "$m" | awk '{print $1}')"
  ch="$(sha256sum "$c" | awk '{print $1}')"
  xh="$(sha256sum "$x" | awk '{print $1}')"
  echo "  master: $mh"
  echo "  claude: $ch"
  echo "  codex : $xh"
  if [[ "$mh" == "$ch" && "$mh" == "$xh" ]]; then
    echo "  → OK: 모두 동일한 내용"
  else
    echo "  → FAIL: 내용 불일치"
    return 1
  fi
}

case "${1:-help}" in
  link)   cmd_link   "${2:?스킬 이름 필요}";;
  unlink) cmd_unlink "${2:?스킬 이름 필요}";;
  sync)   cmd_sync;;
  list)   cmd_list;;
  check)  cmd_check  "${2:?스킬 이름 필요}";;
  *)      usage; exit 1;;
esac
