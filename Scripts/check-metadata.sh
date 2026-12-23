#!/bin/bash
# Checks the App Store texts against App Store Connect's length limits.
set -euo pipefail
cd "$(dirname "$0")/../AppStore/metadata/en-US"
export LC_ALL=en_US.UTF-8
status=0
check() { # file limit
  local length; length=$(printf %s "$(cat "$1")" | wc -m | tr -d ' ')
  local mark=ok; if [ "$length" -gt "$2" ]; then mark="TOO LONG"; status=1; fi
  printf '%-22s %5s / %-5s %s\n' "$1" "$length" "$2" "$mark"
}
check name.txt 30; check subtitle.txt 30; check keywords.txt 100
check promotional_text.txt 170; check description.txt 4000; check release_notes.txt 4000
# Words already in the name and subtitle are indexed; repeating them wastes keyword space.
for word in $(tr ',' ' ' < keywords.txt); do
  if tr '[:upper:]' '[:lower:]' < name.txt | cat - subtitle.txt | tr '[:upper:]' '[:lower:]' | grep -qw "$word"; then
    echo "repeated keyword: $word"; status=1
  fi
done
exit $status
