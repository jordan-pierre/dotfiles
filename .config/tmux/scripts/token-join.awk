# Joins a URL or file path that an agent TUI split across two lines. Used by
# file-picker.sh before grep matches items. Reads the pane text on stdin and
# prints it with the joins applied. Usage:
#   awk -v width=PANE_WIDTH -f token-join.awk
#
# Rule: join line L with the line below it, with no space, when
#   1. L is full width: its length, without trailing spaces, is at least
#      width - tol;
#   2. the last character of L is a token character;
#   3. the next line, without leading spaces, starts with a token character.
# Joined pieces chain: each physical line is checked against rule 1 on its own.
# Blank lines and lines that start with a non-token character end a join.

BEGIN {
    if (tol == "") tol = 2
    tokenchars = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789._~:/?#&=%+@[]-"
}

function strip_trailing(s) {
    sub(/[ \t]+$/, "", s)
    return s
}

function is_token(c) {
    return c != "" && index(tokenchars, c) > 0
}

{
    lines[NR] = $0
}

END {
    n = NR
    if (width + 0 <= 0) {
        for (i = 1; i <= n; i++) print lines[i]
        exit
    }
    i = 1
    while (i <= n) {
        cur = lines[i]
        phys = strip_trailing(lines[i])
        i++
        while (i <= n && length(phys) >= width - tol && is_token(substr(phys, length(phys), 1))) {
            nxt = lines[i]
            sub(/^[ \t]+/, "", nxt)
            # A list marker such as "- ", "* ", or "2. " starts a new item.
            if (!is_token(substr(nxt, 1, 1)) || nxt ~ /^(-|\*|[0-9]+[.)])([ \t]|$)/) break
            cur = strip_trailing(cur) nxt
            phys = strip_trailing(lines[i])
            i++
        }
        print cur
    }
}
