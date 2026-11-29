#!/bin/bash
set -euo pipefail

usage() {
    echo "Usage:" >&2
    echo "  $0 [--keep-temp] [YYYY-MM-DD [OUTPUT.csv]]" >&2
    echo "  $0 [--keep-temp] --archive-url WAYBACK_URL [OUTPUT.csv]" >&2
    echo "  $0 [--keep-temp] --snapshot YYYYMMDDhhmmss YYYY-MM-DD [OUTPUT.csv]" >&2
}

validate_schedule_date() {
    if [[ ! "$SCHEDULE_DATE" =~ ^[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]] ||
        ! PARSED_DATE=$(date -d "$SCHEDULE_DATE" +%F 2>/dev/null) ||
        [[ "$PARSED_DATE" != "$SCHEDULE_DATE" ]]; then
        echo "Invalid date: $SCHEDULE_DATE (expected YYYY-MM-DD)." >&2
        exit 2
    fi
    if [[ $(date -d "$SCHEDULE_DATE" +%u) != 6 ]]; then
        echo "Date must be a Saturday: $SCHEDULE_DATE" >&2
        exit 2
    fi
}

KEEP_TEMP=false
if [[ "${1:-}" == "--keep-temp" ]]; then
    KEEP_TEMP=true
    shift
fi

OUTPUT_PATH=""
case "${1:-}" in
    --archive-url)
        if [[ $# -lt 2 || $# -gt 3 ]]; then
            usage
            exit 2
        fi
        URL="$2"
        if [[ ! "$URL" =~ ^https://web\.archive\.org/web/[0-9]{14}/https://www\.metv\.com/schedule/([0-9]{4}-[0-9]{2}-[0-9]{2})/?$ ]]; then
            echo "Invalid Wayback URL: expected an archived MeTV schedule URL." >&2
            exit 2
        fi
        SCHEDULE_DATE="${BASH_REMATCH[1]}"
        OUTPUT_PATH="${3:-}"
        validate_schedule_date
        ;;
    --snapshot)
        if [[ $# -lt 3 || $# -gt 4 ]]; then
            usage
            exit 2
        fi
        SNAPSHOT_TIMESTAMP="$2"
        SCHEDULE_DATE="$3"
        if [[ ! "$SNAPSHOT_TIMESTAMP" =~ ^[0-9]{14}$ ]]; then
            echo "Invalid snapshot timestamp: expected YYYYMMDDhhmmss." >&2
            exit 2
        fi
        validate_schedule_date
        URL="https://web.archive.org/web/$SNAPSHOT_TIMESTAMP/https://www.metv.com/schedule/$SCHEDULE_DATE"
        OUTPUT_PATH="${4:-}"
        ;;
    *)
        if [[ $# -gt 2 ]]; then
            usage
            exit 2
        fi
        if [[ $# -ge 1 ]]; then
            SCHEDULE_DATE="$1"
            validate_schedule_date
        else
            TODAY=$(date +%F)
            DAYS_UNTIL_SATURDAY=$(((6 - $(date +%u)) % 7))
            SCHEDULE_DATE=$(date -d "$TODAY + $DAYS_UNTIL_SATURDAY days" +%F)
        fi
        URL="https://www.metv.com/schedule/$SCHEDULE_DATE"
        OUTPUT_PATH="${2:-}"
        ;;
esac

OUT="${OUTPUT_PATH:-outputs/metv_saturday_stooges_${SCHEDULE_DATE}.csv}"
TMP_FILE=$(mktemp)

cleanup() {
    local exit_status=$?
    if [[ ! -f "$TMP_FILE" ]]; then
        return
    fi
    if (( exit_status != 0 )) || [[ "$KEEP_TEMP" == true ]]; then
        echo "Schedule dump retained at: $TMP_FILE" >&2
    else
        rm -f "$TMP_FILE"
    fi
}
trap cleanup EXIT

if ! lynx -dump -width=1000 "$URL" > "$TMP_FILE"; then
    echo "Failed to fetch MeTV schedule: $URL" >&2
    exit 1
fi

EPISODE_TITLES=$(awk '
    /^[[:space:]]*(\[[0-9]+\][[:space:]]*)?The Three Stooges[[:space:]]*$/ {
        waiting_for_titles = 1
        next
    }
    waiting_for_titles {
        sub(/^[[:space:]]+/, "")
        sub(/[[:space:]]+$/, "")
        if ($0 != "") {
            print
            exit
        }
    }
' "$TMP_FILE")

if [[ -z "$EPISODE_TITLES" ]]; then
    echo "No Three Stooges listing found for $SCHEDULE_DATE." >&2
    exit 1
fi

printf '%s\n' "$EPISODE_TITLES" |
    sed 's/No Census, No Feeling/No Census__METV_TITLE_COMMA__ No Feeling/g; s/, */\n/g; s/__METV_TITLE_COMMA__/,/g' |
    awk '
function url_slug(title,    slug, n, parts, i, part) {
    slug = tolower(title)
    # Replace apostrophes and quotes with nothing
    gsub(/['"'"'"]/, "", slug)
    # Replace ampersands with "and"
    gsub(/&/, " and ", slug)
    # Replace any non-alphanumeric character with a hyphen
    gsub(/[^a-z0-9]+/, "-", slug)
    # Collapse multiple hyphens
    while (gsub(/--/, "-", slug)) {}
    # Trim leading/trailing hyphens
    sub(/^-+/, "", slug)
    sub(/-+$/, "", slug)
    return slug
}
BEGIN {
    print "Title,Review"
}
{
    title = $0
    sub(/^[[:space:]]+/, "", title)
    sub(/[[:space:]]+$/, "", title)
    if (title == "") {
        next
    }
    slug = url_slug(title)
    url = "https://threestooges.com/" slug "/"
    gsub(/"/, "\"\"", title)
    printf "\"%s\",\"%s\"\n", title, url
    written++
}
END {
    if (written == 0) {
        print "No short titles found in the Three Stooges listing." > "/dev/stderr"
        exit 1
    }
}' > "$OUT"

echo "Wrote Letterboxd CSV to $OUT"
