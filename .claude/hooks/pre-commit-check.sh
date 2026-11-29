#!/bin/bash
# 프리커밋 훅: Claude가 `git commit`을 실행하기 직전에 린트 → 빌드 → 테스트를 돌린다.
# 하나라도 실패하면 커밋을 막고, 실패한 단계와 출력 끝부분을 Claude에게 알려준다.
#
# 아래 명령은 아직 플레이스홀더다. 프로젝트에 맞게 채우면 바로 동작한다.
# 비워 두면 그 단계는 건너뛴다.  예) LINT_CMD="npm run lint"
LINT_CMD=""
BUILD_CMD=""
TEST_CMD=""

input=$(cat)
cmd=$(jq -r '.tool_input.command // empty' <<<"$input")

# git commit 명령일 때만 동작 (git commit, git -C x commit, && git commit 등)
grep -Eq '(^|[;&|[:space:]])git([[:space:]]+-[^[:space:]]+([[:space:]]+[^-[:space:]][^[:space:]]*)?)*[[:space:]]+commit([[:space:]]|$)' <<<"$cmd" || exit 0

root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
cd "$root" || exit 0

run_step() {
  local label="$1" step_cmd="$2"
  [ -z "$step_cmd" ] && { echo "[pre-commit] $label: 명령 미설정, 건너뜀" >&2; return 0; }
  local out
  if ! out=$(bash -c "$step_cmd" 2>&1); then
    local reason="프리커밋 검사 실패: $label 단계(\`$step_cmd\`)가 실패해 커밋을 막았습니다. 원인을 고친 뒤 다시 커밋하세요.

$(tail -n 40 <<<"$out")"
    jq -n --arg r "$reason" '{
      hookSpecificOutput: {
        hookEventName: "PreToolUse",
        permissionDecision: "deny",
        permissionDecisionReason: $r
      }
    }'
    exit 0
  fi
}

run_step "린트" "$LINT_CMD"
run_step "빌드" "$BUILD_CMD"
run_step "테스트" "$TEST_CMD"
exit 0
