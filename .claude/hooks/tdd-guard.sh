#!/bin/bash
# TDD 훅: 소스 파일을 쓰거나 고치기 전에 대응하는 테스트 파일이 있는지 확인한다.
# 테스트가 없으면 Write/Edit을 막고 "테스트부터 작성"하라고 Claude에게 알려준다.

input=$(cat)
file_path=$(jq -r '.tool_input.file_path // empty' <<<"$input")
[ -z "$file_path" ] && exit 0

root="${CLAUDE_PROJECT_DIR:-$(pwd)}"
base=$(basename "$file_path")
ext="${base##*.}"
name="${base%.*}"

# 검사 대상 소스 확장자만 처리
case "$ext" in
  ts|tsx|js|jsx|mjs|cjs|py|go|java|kt) ;;
  *) exit 0 ;;
esac

# 프로젝트 밖, 설정/의존성 폴더는 건너뜀
case "$file_path" in
  "$root"/*) ;;
  *) exit 0 ;;
esac
case "$file_path" in
  */.claude/*|*/node_modules/*|*/dist/*|*/build/*) exit 0 ;;
esac

# 테스트 파일 자체는 항상 허용
case "$base" in
  *.test.*|*.spec.*|test_*.py|*_test.py|*_test.go|*Test.java|*Test.kt|conftest.py) exit 0 ;;
esac
case "$file_path" in
  */__tests__/*|*/tests/*|*/test/*) exit 0 ;;
esac

# 설정 파일류는 건너뜀 (예: vite.config.ts, jest.config.js)
case "$name" in
  *.config|*.d|__init__|setup) exit 0 ;;
esac

# 대응 테스트 파일 찾기
found=$(find "$root" \( -name node_modules -o -name .git -o -name dist -o -name build \) -prune -o -type f \( \
  -name "$name.test.*" -o -name "$name.spec.*" \
  -o -name "test_$name.py" -o -name "${name}_test.py" \
  -o -name "${name}_test.go" \
  -o -name "${name}Test.java" -o -name "${name}Test.kt" \
  \) -print -quit)

[ -n "$found" ] && exit 0

reason="TDD 규칙: '$base'에 대응하는 테스트 파일이 없습니다. 먼저 실패하는 테스트를 작성하세요 (예: $name.test.$ext, test_$name.py, ${name}_test.go, ${name}Test.java). 테스트를 만든 뒤 소스를 작성/수정하세요."

jq -n --arg r "$reason" '{
  hookSpecificOutput: {
    hookEventName: "PreToolUse",
    permissionDecision: "deny",
    permissionDecisionReason: $r
  }
}'
exit 0
