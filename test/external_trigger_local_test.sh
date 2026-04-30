#!/usr/bin/env bash
set -euo pipefail

if [ "$#" -ne 1 ]; then
  echo "Usage: $0 <rss-file>"
  exit 2
fi

RSS_FILE="$1"
if [ ! -f "$RSS_FILE" ]; then
  echo "RSS file not found: $RSS_FILE"
  exit 2
fi

SKIP_EXTERNAL_TRIGGER="${SKIP_EXTERNAL_TRIGGER:-}"
RSS_DELAY_MINUTES="${RSS_DELAY_MINUTES:-6}"

printf '# External trigger local test\n'
printf 'RSS file: %s\n' "$RSS_FILE"
printf 'RSS_DELAY_MINUTES: %s\n' "$RSS_DELAY_MINUTES"
printf 'SKIP_EXTERNAL_TRIGGER: %s\n' "${SKIP_EXTERNAL_TRIGGER:-<unset>}"
printf '\n'

if grep -q '^bookstack_master_' <<< "${SKIP_EXTERNAL_TRIGGER}"; then
  printf '> [!NOTE]\n'
  printf '> Github organizational variable `SKIP_EXTERNAL_TRIGGER` contains `bookstack_master_`; will skip trigger if version matches.\n'
elif grep -q '^bookstack_master' <<< "${SKIP_EXTERNAL_TRIGGER}"; then
  printf '> [!WARNING]\n'
  printf '> Github organizational variable `SKIP_EXTERNAL_TRIGGER` contains `bookstack_master`; skipping trigger.\n'
  exit 0
fi

RSS_FEED=$(cat "$RSS_FILE")
EXT_RELEASE=$(printf '%s' "${RSS_FEED}" \
  | awk '/<entry>|<item>/ {found=1} found && /<link>https:\/\/codeberg.org\/bookstack\/bookstack\/releases\/tag\// { gsub(/.*<link>https:\/\/codeberg.org\/bookstack\/bookstack\/releases\/tag\//,"", $0); gsub(/<\/link>.*/,"", $0); print $0; exit }')
RSS_PUBDATE=$(printf '%s' "${RSS_FEED}" \
  | awk '/<item>|<entry>/ {found=1} found && /<pubDate>/ { gsub(/.*<pubDate>/, "", $0); gsub(/<\/pubDate>.*/, "", $0); print; exit }')
if [ -z "${RSS_PUBDATE}" ]; then
  RSS_PUBDATE=$(printf '%s' "${RSS_FEED}" \
    | awk '/<pubDate>/ { gsub(/.*<pubDate>/, "", $0); gsub(/<\/pubDate>.*/, "", $0); print; exit }')
fi

printf 'EXT_RELEASE: %s\n' "${EXT_RELEASE:-<empty>}"
printf 'RSS_PUBDATE: %s\n' "${RSS_PUBDATE:-<empty>}"
printf 'DELAY_MIN: %s\n' "$RSS_DELAY_MINUTES"

if [ -n "${RSS_PUBDATE}" ]; then
  RSS_EPOCH=$(date -d "${RSS_PUBDATE}" +%s 2>/dev/null || true)
  printf 'RSS_EPOCH: %s\n' "${RSS_EPOCH:-<invalid>}"
  if [ -n "${RSS_EPOCH}" ]; then
    NOW_EPOCH=$(date -u +%s)
    AGE_SEC=$((NOW_EPOCH - RSS_EPOCH))
    DELAY_SEC=$((RSS_DELAY_MINUTES * 60))
    printf 'NOW_EPOCH: %s\n' "$NOW_EPOCH"
    printf 'AGE_SEC: %s\n' "$AGE_SEC"
    printf 'DELAY_SEC: %s\n' "$DELAY_SEC"
    if [ "${AGE_SEC}" -lt "${DELAY_SEC}" ]; then
      printf '> [!NOTE]\n'
      printf '> Codeberg RSS was updated %s seconds ago; skipping this run as newest entry has to be older than %s minutes. (Based on RSS pubDate)\n' "$AGE_SEC" "$RSS_DELAY_MINUTES"
      exit 0
    fi
  else
    printf '> [!NOTE]\n'
    printf '> Could not parse RSS pubDate into epoch; proceeding without additional delay.\n'
  fi
else
  printf '> [!NOTE]\n'
  printf '> Could not parse RSS pubDate; proceeding without additional delay.\n'
fi

printf '> [!NOTE]\n'
printf '> RSS age check passed; continuing local test.\n'
exit 0
