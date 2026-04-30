#!/usr/bin/env bash
set -euo pipefail

WORKDIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SCRIPT="$WORKDIR/external_trigger_local_test.sh"

cleanup() {
  rm -f "$WORKDIR/rss-fresh.rss" "$WORKDIR/rss-old.rss" "$WORKDIR/rss-no-pubdate.rss"
}
trap cleanup EXIT

if [ ! -x "$SCRIPT" ]; then
  chmod +x "$SCRIPT" || true
fi

fresh_date=$(LC_ALL=C date -u -d '120 seconds ago' '+%a, %d %b %Y %H:%M:%S %z')
old_date=$(LC_ALL=C date -u -d '10 minutes ago' '+%a, %d %b %Y %H:%M:%S %z')

cat > "$WORKDIR/rss-fresh.rss" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0">
  <channel>
    <title>bookstack releases</title>
    <link>https://codeberg.org/bookstack/bookstack/releases</link>
    <description>Latest releases</description>
    <item>
      <title>BookStack v1.10.0</title>
      <link>https://codeberg.org/bookstack/bookstack/releases/tag/v1.10.0</link>
      <description>Release notes</description>
      <pubDate>${fresh_date}</pubDate>
    </item>
  </channel>
</rss>
EOF

cat > "$WORKDIR/rss-old.rss" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0">
  <channel>
    <title>bookstack releases</title>
    <link>https://codeberg.org/bookstack/bookstack/releases</link>
    <description>Latest releases</description>
    <item>
      <title>BookStack v1.9.9</title>
      <link>https://codeberg.org/bookstack/bookstack/releases/tag/v1.9.9</link>
      <description>Release notes</description>
      <pubDate>${old_date}</pubDate>
    </item>
  </channel>
</rss>
EOF

cat > "$WORKDIR/rss-no-pubdate.rss" <<EOF
<?xml version="1.0" encoding="utf-8"?>
<rss version="2.0">
  <channel>
    <title>bookstack releases</title>
    <link>https://codeberg.org/bookstack/bookstack/releases</link>
    <description>Latest releases</description>
    <item>
      <title>BookStack v1.10.0</title>
      <link>https://codeberg.org/bookstack/bookstack/releases/tag/v1.10.0</link>
      <description>Release notes</description>
    </item>
  </channel>
</rss>
EOF

printf 'Running local external trigger tests in %s\n\n' "$WORKDIR"

run_case() {
  local name="$1" expected="$2" env_line="$3" file="$4"
  printf '=== %s ===\n' "$name"
  if output=$(RSS_DELAY_MINUTES=${env_line} "$SCRIPT" "$file" 2>&1); then
    echo "$output"
    if grep -q "$expected" <<< "$output"; then
      printf 'PASS: %s\n\n' "$name"
    else
      printf 'FAIL: expected text not found: %s\n\n' "$expected"
      exit 1
    fi
  else
    printf 'FAIL: script returned non-zero for %s\n' "$name"
    exit 1
  fi
}

run_case 'fresh feed with 6-min delay' 'skipping this run as newest entry has to be older than 6 minutes' 6 "$WORKDIR/rss-fresh.rss"
run_case 'old feed with 6-min delay' 'RSS age check passed; continuing local test.' 6 "$WORKDIR/rss-old.rss"
run_case 'no pubdate feed' 'Could not parse RSS pubDate; proceeding without additional delay.' 6 "$WORKDIR/rss-no-pubdate.rss"
run_case 'fresh feed with 1-min delay' 'RSS age check passed; continuing local test.' 1 "$WORKDIR/rss-fresh.rss"

printf 'All local external trigger tests passed.\n'
