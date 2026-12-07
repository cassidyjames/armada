# Prints what a package's build uses from packages/Containerfile: the global
# ARGs plus every stage target depends on (mode=text), or the build-context
# paths those stages COPY (mode=sources).
# POSIX awk only: CI runners use mawk.

function is_flag(word) {
    return word ~ /^--/
}

# FROM [--flags] <base> [AS <name>]
function start_stage(    i, base) {
    stage_count++
    stage_text[stage_count] = $0
    for (i = 2; i <= NF; i++) {
        if (is_flag($i)) continue
        if (base == "") base = $i
        else if (toupper($i) == "AS" && i < NF) stage_name[stage_count] = $(i + 1)
    }
    stage_deps[stage_count] = base
}

# --from=<stage> and --mount=...,from=<stage>
function add_from_deps(    line, ref) {
    line = $0
    while (match(line, /from=[^ ,\\]+/)) {
        ref = substr(line, RSTART + length("from="), RLENGTH - length("from="))
        stage_deps[stage_count] = stage_deps[stage_count] " " ref
        line = substr(line, RSTART + RLENGTH)
    }
}

# COPY [--flags] <source>... <destination>
function add_copy_sources(    i, last_word) {
    if (toupper($1) != "COPY" || $0 ~ /--from=/) return
    for (i = 2; i <= NF; i++) if (!is_flag($i)) last_word = i
    for (i = 2; i < last_word; i++) {
        if (!is_flag($i)) stage_sources[stage_count] = stage_sources[stage_count] " " $i
    }
}

function mark_needed(stage,    deps, dep_count, i) {
    if (stage in needed) return
    needed[stage] = 1
    dep_count = split(stage_deps[stage], deps, " ")
    for (i = 1; i <= dep_count; i++) {
        if (deps[i] in stage_by_name) mark_needed(stage_by_name[deps[i]])
    }
}

function print_words(list,    words, word_count, i) {
    word_count = split(list, words, " ")
    for (i = 1; i <= word_count; i++) print words[i]
}

/^[[:space:]]*(#|$)/ { next }

{ sub(/[[:space:]]+$/, "") }

toupper($1) == "FROM" { start_stage(); next }

stage_count == 0 { preamble = preamble $0 "\n"; next }

{
    stage_text[stage_count] = stage_text[stage_count] "\n" $0
    add_from_deps()
    add_copy_sources()
}

END {
    for (s = 1; s <= stage_count; s++) {
        if (stage_name[s] != "") stage_by_name[stage_name[s]] = s
    }
    if (!(target in stage_by_name)) {
        print "package-stages.awk: no stage named " target > "/dev/stderr"
        exit 1
    }
    mark_needed(stage_by_name[target])

    if (mode == "text") printf "%s", preamble
    for (s = 1; s <= stage_count; s++) {
        if (!(s in needed)) continue
        if (mode == "text") print stage_text[s]
        else print_words(stage_sources[s])
    }
}
