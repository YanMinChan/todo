#!/usr/bin/env bash
# Personal todo list kept in ~/todo: one markdown file per todo plus INDEX.md
set -euo pipefail

TODO_DIR=${TODO_DIR:-$HOME/todo}
INDEX="$TODO_DIR/INDEX.md"

usage() {
    cat <<EOF
Usage: $(basename "$0") <command>

  list                      Show the todos, open ones first
  add "<task>" ["step"...]  Add a todo; each extra argument becomes one step
  start <words>             Mark the matching todo In progress
  done <words>              Mark the matching todo Done
  show <words>              Print the matching todo's file
  path                      Print the todo folder

<words> match the task name, in any order and any case.
The folder is \$TODO_DIR, default ~/todo.
EOF
}

die() { echo "todo: $*" >&2; exit 1; }

ensure_index() {
    mkdir -p "$TODO_DIR"
    [[ -f $INDEX ]] && return
    cat >"$INDEX" <<'EOF'
# Todo list

One file per todo in this folder. Status is `Open`, `In progress` or `Done`.

| Date | Task | Status | Done on | File |
|---|---|---|---|---|
EOF
}

# Prints the table rows whose status is (want=1) or is not (want=0) Done.
rows() {
    awk -F'|' -v want="$1" '
        /^\| *[0-9]{4}-[0-9]{2}-[0-9]{2} *\|/ {
            status = $4; gsub(/^ +| +$/, "", status)
            if ((status == "Done") == (want == 1)) print
        }' "$INDEX"
}

cmd_list() {
    ensure_index
    echo "| Date | Task | Status | Done on | File |"
    echo "|---|---|---|---|---|"
    rows 0
    rows 1
}

# Prints the file names of the todos that are not Done and whose task has every word.
matches() {
    awk -F'|' -v words="$*" '
        BEGIN { n = split(tolower(words), w, " ") }
        /^\| *[0-9]{4}-[0-9]{2}-[0-9]{2} *\|/ {
            status = $4; gsub(/^ +| +$/, "", status)
            if (status == "Done") next
            task = tolower($3)
            for (i = 1; i <= n; i++) if (index(task, w[i]) == 0) next
            file = $6; sub(/^.*\(/, "", file); sub(/\).*$/, "", file)
            print file
        }' "$INDEX"
}

# Prints the one matching file name, or stops when none or several match.
one_match() {
    (($#)) || die "say which todo, for example: todo done batch payment"
    ensure_index
    local found
    found=$(matches "$@")
    [[ -n $found ]] || die "no open todo matches: $*"
    if (($(wc -l <<<"$found") > 1)); then
        echo "todo: more than one todo matches '$*':" >&2
        sed 's/^/  /' <<<"$found" >&2
        exit 1
    fi
    echo "$found"
}

set_status() { # set_status <file name> <status>
    local name=$1 status=$2 file="$TODO_DIR/$1" today tmp
    today=$(date +%F)
    [[ -f $file ]] || die "file is missing: $file"

    tmp=$(mktemp)
    awk -v status="$status" -v today="$today" '
        /^- \*\*Done on:\*\*/ { next }
        /^- \*\*Status:\*\*/ {
            print "- **Status:** " status
            if (status == "Done") print "- **Done on:** " today
            next
        }
        { print }' "$file" >"$tmp"
    cat "$tmp" >"$file"

    awk -F'|' -v OFS='|' -v link="($name)" -v status="$status" -v today="$today" '
        index($6, link) {
            $4 = " " status " "
            if (status == "Done") $5 = " " today " "
        }
        { print }' "$INDEX" >"$tmp"
    cat "$tmp" >"$INDEX"
    rm -f "$tmp"

    echo "$status: $file"
}

cmd_add() {
    (($#)) || die "give the task, for example: todo add \"Test the reschedule fix\""
    ensure_index
    local task=$1 today slug name n=2 step
    shift
    today=$(date +%F)
    slug=$(tr '[:upper:]' '[:lower:]' <<<"$task" | sed -E 's/[^a-z0-9]+/-/g; s/^-+|-+$//g' | cut -c1-50 | sed -E 's/-+$//')
    [[ -n $slug ]] || die "the task needs at least one letter or digit"
    name="$today-$slug.md"
    while [[ -e $TODO_DIR/$name ]]; do
        name="$today-$slug-$n.md"
        n=$((n + 1))
    done

    {
        echo "# $task"
        echo
        echo "- **Date:** $today"
        echo "- **Status:** Open"
        echo "- **Project:** none"
        echo
        echo "## Summary"
        echo
        echo
        echo "## What I need to do"
        echo
        if (($#)); then
            for step in "$@"; do echo "- [ ] $step"; done
        else
            echo "- [ ] $task"
        fi
    } >"$TODO_DIR/$name"

    echo "| $today | ${task//|/-} | Open | | [$name]($name) |" >>"$INDEX"
    echo "Added: $TODO_DIR/$name"
}

case ${1:-} in
    list | ls | "") cmd_list ;;
    add) shift; cmd_add "$@" ;;
    start) shift; name=$(one_match "$@"); set_status "$name" "In progress" ;;
    done) shift; name=$(one_match "$@"); set_status "$name" "Done" ;;
    show) shift; name=$(one_match "$@"); cat "$TODO_DIR/$name" ;;
    path) echo "$TODO_DIR" ;;
    -h | --help | help) usage ;;
    *) usage >&2; die "unknown command: $1" ;;
esac
