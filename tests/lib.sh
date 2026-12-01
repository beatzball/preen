# tests/lib.sh — minimal bash test harness. No framework.
#
# Sourced by tests/test-*.sh. Needs: git, and whatever the test itself drives.
#
# Every test builds its own throwaway repository under $TMPDIR and removes it
# on exit, so nothing here touches the checkout it is run from — which matters
# more than usual, because half of what preen does is read the repository it is
# standing in.
: "${PREEN_TESTS_PASS:=0}"
: "${PREEN_TESTS_FAIL:=0}"

# The preen under test is always the one in this checkout, never whatever is on
# the developer's PATH. Without this a test would silently grade the installed
# copy, which is the one case where a green suite means nothing.
PREEN_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
PREEN="$PREEN_ROOT/bin/preen"
export PREEN_ROOT PREEN

# ---- assertions -------------------------------------------------------------

assert_eq() {
  if [ "$1" = "$2" ]; then
    PREEN_TESTS_PASS=$((PREEN_TESTS_PASS+1)); printf '  PASS: %s\n' "$3"
  else
    PREEN_TESTS_FAIL=$((PREEN_TESTS_FAIL+1)); printf '  FAIL: %s\n       want [%s] got [%s]\n' "$3" "$2" "$1"
  fi
}

assert_contains() {
  case "$1" in
    *"$2"*) PREEN_TESTS_PASS=$((PREEN_TESTS_PASS+1)); printf '  PASS: %s\n' "$3" ;;
    *)      PREEN_TESTS_FAIL=$((PREEN_TESTS_FAIL+1)); printf '  FAIL: %s\n       [%s] does not contain [%s]\n' "$3" "$1" "$2" ;;
  esac
}

assert_not_contains() {
  case "$1" in
    *"$2"*) PREEN_TESTS_FAIL=$((PREEN_TESTS_FAIL+1)); printf '  FAIL: %s\n       [%s] contains [%s]\n' "$3" "$1" "$2" ;;
    *)      PREEN_TESTS_PASS=$((PREEN_TESTS_PASS+1)); printf '  PASS: %s\n' "$3" ;;
  esac
}

assert_true() {
  # assert_true <exit-status> <label>
  # Pass the status of the command under test, taken immediately before the
  # call: `[ -n "$x" ]; assert_true $? "x is set"`. Written this way rather
  # than as `assert_eq ok ok` inside an if, because that shape prints a PASS
  # line that is not evidence of the thing it names.
  if [ "$1" -eq 0 ] 2>/dev/null; then
    PREEN_TESTS_PASS=$((PREEN_TESTS_PASS+1)); printf '  PASS: %s\n' "$2"
  else
    PREEN_TESTS_FAIL=$((PREEN_TESTS_FAIL+1)); printf '  FAIL: %s\n       exit status was [%s], wanted 0\n' "$2" "$1"
  fi
}

assert_nonempty() {
  if [ -n "$1" ]; then
    PREEN_TESTS_PASS=$((PREEN_TESTS_PASS+1)); printf '  PASS: %s\n' "$2"
  else
    PREEN_TESTS_FAIL=$((PREEN_TESTS_FAIL+1)); printf '  FAIL: %s\n       value was empty\n' "$2"
  fi
}

# ---- fixtures ---------------------------------------------------------------

# ---- temporary paths, and why nothing here calls mktemp directly ------------
#
# Every path this suite builds comes from mktemp, and those paths are then fed
# to `rm -rf`, to `cd`, and to `git -C`. An unguarded `mktemp` that fails prints
# nothing and returns empty, and all three of those do something bad with an
# empty string:
#
#   rm -rf "$x/sub"   removes ./sub  — or, via the next line, the checkout
#   cd ""             SUCCEEDS and stays put, so `cd "$x" && pwd -P` hands back
#                     the current directory: the checkout, for a trap to delete
#   git -C ""         acts on the repository the suite is running from
#
# None of that is hypothetical. This suite has deleted its own tests/ directory
# and committed the working tree to the live branch, both from nothing more than
# a $TMPDIR that no longer existed.
#
# So the failure is made loud once, here, and no test calls mktemp itself. These
# take the NAME of a variable and set it, rather than printing: a function whose
# output is captured with $(...) runs in a subshell, where `exit` ends only the
# subshell and the caller carries on with the empty string that started this.
#
# The FAIL line goes to stdout so run.sh counts it. Inside a `$(helper)` capture
# that also means the caller's variable holds the FAIL text rather than an empty
# string, so `git -C "$x"` fails instead of acting on the checkout. That is
# luck, not a guard: a helper that sends its own output to /dev/null hands back
# an empty string, and only `|| exit 1` and the sweep stand behind it.
_preen_tmpfail() {
  printf '  FAIL: no temporary %s under TMPDIR=%s\n' "$1" "${TMPDIR:-/tmp}"
  printf 'RUNNER: refusing to continue — an empty path here reaches rm -rf, cd and git -C\n' >&2
  exit 1
}

# The sweep in test-harness.sh fails one call at a time, and it has to know which
# call it is looking at. The template name alone is not enough: new_repo and a
# quiet helper of a test's own can share `preen-test`, and failing the first use
# of the name never reaches the second caller. So every call says which
# functions asked for it, innermost first: `preen-test+new_repo`, or
# `preen-test+quiet_repo+setup`. The stand-in mktemp keys on that, and a call
# that arrives WITHOUT it did not come through these helpers, which the sweep
# reports as a raw mktemp. Outside the sweep nothing reads it.
#
# FUNCNAME is [0] this, [1] mktmpd or mktmpf, then the callers, and in a script
# file bash's own `main` frame last. Only that frame is dropped, and never by
# its name alone: dropping by NAME let a test's own function called `main` share
# the bare top-level key, so its calls were never failed on their own.
#
# bash's own frame exists only when bash runs a script FILE, and it is "called"
# from line 0. Under `bash -c` there is no such frame, so a last `main` is the
# test's — and bash 3.2 also reports line 0 for it on a one-line command string,
# so the line alone is not proof. BASH_EXECUTION_STRING is set exactly under
# `bash -c`, which settles it. Under `bash -s` a user `main` has a real line.
# Checked on bash 3.2.57 and 5.2.21. A `source` frame always stays, so a call
# made while lib.sh is being sourced reads `preen-dep+source`.
_preen_tmp_via() {
  local _i=2 _n=${#FUNCNAME[@]}
  _preen_via="$1"
  if [ "${FUNCNAME[_n-1]}" = main ] && [ "${BASH_LINENO[_n-1]}" = 0 ] \
     && [ -z "${BASH_EXECUTION_STRING+set}" ]; then
    _n=$((_n - 1))
  fi
  while [ "$_i" -lt "$_n" ]; do
    _preen_via="$_preen_via+${FUNCNAME[_i]}"; _i=$((_i + 1))
  done
}

mktmpd() {
  # mktmpd <varname> <name> -> sets <varname> to a fresh directory, or exits
  local _v="$1" _p
  _preen_tmp_via "$2"
  _p="$(PREEN_MKTEMP_VIA="$_preen_via" mktemp -d "${TMPDIR:-/tmp}/$2.XXXXXX" 2>/dev/null)" || _p=""
  [ -n "$_p" ] && [ -d "$_p" ] || _preen_tmpfail "directory ($2)"
  eval "$_v=\$_p"
}

mktmpf() {
  # mktmpf <varname> <name> -> sets <varname> to a fresh file, or exits
  local _v="$1" _p
  _preen_tmp_via "$2"
  _p="$(PREEN_MKTEMP_VIA="$_preen_via" mktemp "${TMPDIR:-/tmp}/$2.XXXXXX" 2>/dev/null)" || _p=""
  [ -n "$_p" ] && [ -f "$_p" ] || _preen_tmpfail "file ($2)"
  eval "$_v=\$_p"
}

tmp_refused_for() {
  # tmp_refused_for <dir> <name> -> a stand-in mktemp in <dir> that fails <name>
  #
  # Put <dir> first on PATH. A template named <name> fails and leaves <dir>/asked
  # behind, so a test can tell the failure was reached; every other template is
  # passed to the real one. Here because this is the one file allowed to name it.
  local _real
  _real="$(command -v mktemp)"
  cat > "$1/mktemp" <<EOF
#!/bin/sh
for a in "\$@"; do
  case "\$a" in
    */$2.XXXXXX) : > "$1/asked"; exit 1 ;;
  esac
done
exec "$_real" "\$@"
EOF
  chmod +x "$1/mktemp"
}

resolve_dir() {
  # resolve_dir <varname> -> rewrites <varname> as its physical path, or exits
  #
  # `cd "" && pwd -P` is the line that deleted tests/. It does not fail: cd with
  # an empty argument stays in the current directory and pwd answers for that,
  # so an empty variable comes back as the checkout. The emptiness is refused
  # before cd ever sees it.
  local _v="$1" _cur _p
  eval "_cur=\${$_v:-}"
  [ -n "$_cur" ] && [ -d "$_cur" ] || _preen_tmpfail "directory to resolve (\$$_v)"
  _p="$(cd "$_cur" && pwd -P)" || _preen_tmpfail "physical path for \$$_v"
  [ -n "$_p" ] || _preen_tmpfail "physical path for \$$_v"
  eval "$_v=\$_p"
}

# Commit without depending on the developer's git identity, and without writing
# to their config.
#
# Named tgit, not g: `g` is a common interactive alias for git, and a shell
# that has one refuses to define a function over it — which breaks sourcing
# this file by hand to poke at a fixture.
tgit() { git -c user.name=preen-test -c user.email=test@example.com "$@"; }

new_repo() {
  # new_repo -> prints the path of a fresh repo with one commit
  #
  # Call it as `d="$(new_repo)" || exit 1`. This runs in a subshell, so when
  # mktmpd cannot get a directory it can only end the subshell; without the
  # `|| exit 1` the caller carries on with an empty d, and the `git -C "$d"`
  # lines below act on the repository the suite is running from.
  local d; mktmpd d preen-test
  git init -q -b main "$d"
  printf 'base\n' > "$d/f.txt"
  tgit -C "$d" add -A; tgit -C "$d" commit -qm init
  printf '%s\n' "$d"
}

# ---- driving preen ----------------------------------------------------------
#
# preen's picker is fzf, which cannot be driven headlessly. But the file list
# and every preview are computed by preen itself and reachable without it: the
# list through the same commands the script runs, and the previews through the
# `--preview` and `--show` callbacks fzf itself invokes.
#
# So the tests drive those callbacks directly. That is not a workaround — it is
# the same entry point fzf uses, with the same $PREEN_STATE contract.

preen_state() {
  # preen_state <kind> [mode] [rev] [dir] -> prints a state dir
  # Same contract as new_repo: `s="$(preen_state ...)" || exit 1`.
  local d; mktmpd d preen-state
  printf '%s' "${1:-diff}"  > "$d/kind"
  printf '%s' "${2:-sbs}"   > "$d/mode"
  printf '%s' "${3:-}"      > "$d/rev"
  printf '%s' "${4:-}"      > "$d/dir"
  printf '%s\n' "$d"
}

preview() {
  # preview <state-dir> <target> -> the preview fzf would show, ANSI stripped
  PREEN_STATE="$1" FZF_PREVIEW_COLUMNS="${FZF_PREVIEW_COLUMNS:-100}" \
    "$PREEN" --preview "$2" 2>/dev/null | strip_ansi
}

strip_ansi() { sed "s/$(printf '\033')\[[0-9;]*[a-zA-Z]//g"; }

# ---- read-only proof --------------------------------------------------------
#
# The docs claim pr and worktrees modes never write. Asserting "no checkout
# happened" by eye is not a test; this snapshots enough to catch any write.

snapshot() {
  # snapshot <dir> -> one string covering HEAD, the index, and every file
  local d="$1"
  {
    git -C "$d" rev-parse HEAD 2>/dev/null
    git -C "$d" status --porcelain 2>/dev/null
    git -C "$d" stash list 2>/dev/null
    # Content, not just names: a rewritten file with the same name would
    # otherwise slip past.
    find "$d" -type f -not -path '*/.git/*' -exec shasum {} + 2>/dev/null | sort
  }
}

# ---- capturing the real file list -------------------------------------------
#
# preen builds $FILES and pipes it straight into fzf, so there is no flag that
# prints it. Reimplementing the same git commands in a test would grade the
# copy in the test rather than the code, and would keep passing after bin/preen
# changed underneath it.
#
# So put a fake `fzf` first on PATH that writes its stdin out and exits. What
# that captures is exactly the list the real picker would have been given.

preen_list_raw() {
  # preen_list_raw <outfile> <cwd> <preen args...>
  #   -> NUL-framed path fields in <outfile>, exact transport in <outfile>.records
  #
  # A file, not a string, because the list is NUL-delimited and a filename may
  # contain a newline: bash cannot hold a NUL, and "$(...)" would drop the
  # separators and glue two names into one.
  local out="$1" cwd="$2"; shift 2
  local shim
  [ -n "$out" ] || { printf '  FAIL: preen_list_raw was given no outfile\n'; return 1; }
  mktmpd shim preen-shim
  # Truncate both, so a run that dies before reaching fzf leaves an empty list
  # rather than the previous call's one for the next assertions to grade.
  : > "$out"; : > "$out.argv"
  cat > "$shim/fzf" <<EOF
#!/bin/sh
printf '%s\n' "\$@" > "$out.argv"
cat > "$out.records"
if [ -d "\$PREEN_STATE/paths" ] && [ "\$(cat "\$PREEN_STATE/kind")" != wt ]; then
  python3 "$PREEN_ROOT/tests/picker-paths.py" < "$out.records" > "$out"
else
  cp "$out.records" "$out"
fi
exit 0
EOF
  chmod +x "$shim/fzf"
  ( cd "$cwd" && PATH="$shim:$PATH" "$PREEN" "$@" >/dev/null 2>&1 )
  rm -rf "$shim"
}

preen_list_raw2() {
  # preen_list_raw2 <outfile> <cwd> <preen args...>
  #   -> the SECOND list preen builds, plus the flags that went with it
  #
  # worktrees mode has two levels, and the shim above only ever sees the first:
  # it prints nothing, so `sel` comes back empty and the loop stops. This shim
  # accepts the first record instead, which is what drives preen into level two,
  # and captures that list and its flags. The third call returns nothing so the
  # loop ends rather than cycling for ever.
  #
  # The record is fed back a line at a time, so this seam cannot drive a
  # worktree whose own directory name contains a newline. The files inside one
  # are what it is for, and those it carries whole.
  local out="$1" cwd="$2"; shift 2
  local shim
  [ -n "$out" ] || { printf '  FAIL: preen_list_raw2 was given no outfile\n'; return 1; }
  mktmpd shim preen-shim2
  : > "$out"; : > "$out.argv"; rm -f "$out.n"; rm -rf "$out.state"
  cat > "$shim/fzf" <<EOF
#!/bin/sh
n=\$(cat "$out.n" 2>/dev/null || echo 0)
n=\$((n + 1)); printf '%s' "\$n" > "$out.n"
case "\$n" in
  1) cat > "$out.level1"
     # The record fzf would print on enter, fed back whole: label, preen's own
     # field separator, then the path. Which byte that is stays preen's
     # business, never this shim's.
     # (No dollar sign anywhere in here: this heredoc is unquoted, so a name
     #  written out would be expanded by the test shell and tripped by set -u.)
     tr '\0' '\n' < "$out.level1" | head -n 1 ;;
  2) printf '%s\n' "\$@" > "$out.argv"
     cat > "$out.records"
     if [ -d "\$PREEN_STATE/paths" ]; then
       python3 "$PREEN_ROOT/tests/picker-paths.py" < "$out.records" > "$out"
       cp -R "\$PREEN_STATE" "$out.state"
     else
       cp "$out.records" "$out"
     fi ;;
  *) cat > /dev/null ;;
esac
exit 0
EOF
  chmod +x "$shim/fzf"
  ( cd "$cwd" && PATH="$shim:$PATH" "$PREEN" "$@" >/dev/null 2>&1 )
  rm -rf "$shim"
}

list_bind() {
  # list_bind <raw-list-file> <key> -> the --bind preen set for that key
  list_flags "$1" | sed -n "s/^$2://p"
}

list_flags() {
  # list_flags <raw-list-file> -> the arguments preen gave fzf, one per line
  #
  # The list being NUL-framed is only half of it: fzf splits on newline unless
  # it is told otherwise, so a name containing one arrives as two entries even
  # from a perfect list. Nothing else in the suite can see a flag, because the
  # shim stands where fzf would.
  cat "$1.argv" 2>/dev/null
}

preen_list() {
  # preen_list <cwd> <preen args...> -> the list preen hands fzf, one per line
  #
  # For the many names that hold no newline this is the readable form. A test
  # about a name that does hold one wants preen_list_raw and list_has.
  local cwd="$1"; shift
  local raw; mktmpf raw preen-list
  preen_list_raw "$raw" "$cwd" "$@"
  tr '\0' '\n' < "$raw"
  rm -f "$raw" "$raw.argv" "$raw.records"       # captured transport goes with it
}

# ---- asking a NUL-delimited list about one name -----------------------------
#
# python3 rather than grep or awk: the entries are separated by NUL and one of
# them contains a newline, which is exactly the pair of bytes the line-oriented
# tools cannot both handle. It is already a dependency of with_tty below.

list_names_py='
import sys, os
try:
    raw = open(sys.argv[1], "rb").read()
except OSError:
    sys.exit(1)
names = [n for n in raw.split(b"\0") if n]
'

list_has() {
  # list_has <raw-list-file> <name> -> exit 0 if the list holds exactly <name>
  python3 -c "$list_names_py"'
sys.exit(0 if os.fsencode(sys.argv[2]) in names else 1)
' "$1" "$2"
}

list_holds_name() {
  # list_holds_name <raw-list-file> <name>
  #   -> exit 0 if the name's own bytes appear in the list, as they are
  #
  # Deliberately blind to WHICH byte separates the entries -- NUL or newline --
  # so it asks only whether git escaped the name. That is the half of the bug
  # `-z` fixes, and a quote or a backslash fails it on its own, whatever the
  # framing. It does insist on a boundary at each end: without that,
  # `plain.txt` would be found inside `untracked-plain.txt` and the assertion
  # would pass for the wrong entry.
  python3 -c '
import sys, os
try:
    raw = open(sys.argv[1], "rb").read()
except OSError:
    sys.exit(1)
n = os.fsencode(sys.argv[2])
i = raw.find(n)
while i != -1:
    before = i == 0 or raw[i-1:i] in (b"\0", b"\n")
    j = i + len(n)
    after = j == len(raw) or raw[j:j+1] in (b"\0", b"\n")
    if before and after:
        sys.exit(0)
    i = raw.find(n, i + 1)
sys.exit(1)
' "$1" "$2"
}

list_in_order() {
  # list_in_order <raw-list-file> -> exit 0 if the entries are in byte order
  #
  # The picker shows the list in the order preen hands it over, and preen sorts
  # it. `sort -u` on a NUL-delimited stream sees one enormous line and sorts
  # nothing, so this is what notices a `-z` going missing from a sort.
  python3 -c "$list_names_py"'
sys.exit(0 if names == sorted(names) else 1)
' "$1"
}

list_count() {
  # list_count <raw-list-file> -> how many entries the list holds
  python3 -c "$list_names_py"'
print(len(names))
' "$1"
}

# ---- satisfying preen's dependency gates ------------------------------------
#
# preen refuses to start without glow 3, and every mode checks for delta and
# fzf. No test in this suite asserts on glow's OUTPUT — the diff previews go
# through delta, and test-stdin.sh shims both renderers itself — so a stub that
# answers the version check is enough, and it keeps glow off the CI runner.
#
# delta and fzf are NOT stubbed here: several tests assert on rendered diff
# content, and fzf is stubbed per-call by preen_list where it matters.
mktmpd _preen_dep_shim preen-dep
if ! command -v glow >/dev/null 2>&1; then
  cat > "$_preen_dep_shim/glow" <<'EOF'
#!/bin/sh
# Version-only stub. Anything that actually renders markdown in a test brings
# its own shim, so reaching this path with real arguments means a test is
# depending on glow output it should be asserting some other way.
case "$1" in --version) printf 'glow version 3.0.0\n'; exit 0 ;; esac
cat > /dev/null
EOF
  chmod +x "$_preen_dep_shim/glow"
  PATH="$_preen_dep_shim:$PATH"
  export PATH
fi
trap 'rm -rf "$_preen_dep_shim"' EXIT

# ---- running preen on a real terminal ---------------------------------------
#
# preen decides whether to page by asking `[ -t 1 ]`, so the paging tests need
# stdout to be a terminal. A test harness has a pipe. `script` cannot help:
# it wants a terminal on stdin too, which CI does not have either.
#
# So allocate a pty directly and hand the child its slave end. python3 is on
# both the macOS and the ubuntu runners; if it is missing the tests fail loudly
# rather than skipping, because a silently skipped paging test is the one that
# lets this regress.

# The timeout is not decoration. A pty stays readable while ANY process holds
# the slave end, so one stray background child makes the read loop wait for
# ever -- and the CI job it would hang in has no time limit of its own.
PREEN_TTY_TIMEOUT="${PREEN_TTY_TIMEOUT:-30}"
export PREEN_TTY_TIMEOUT

with_tty() {
  # with_tty <cmd> [args...] -> what the command wrote to a terminal, stdout
  # and stderr together, exactly as a person at a terminal would see them.
  # Exits 124 if the command outlived PREEN_TTY_TIMEOUT seconds.
  #
  # A fresh pty has no size at all -- `stty size` on it says `0 0` -- so a
  # test about width sets PREEN_TTY_COLS and the terminal is that many columns
  # wide, the way a tmux pane is. Left unset, the pty stays sizeless, which is
  # what every other test here has always run against.
  python3 - "$@" <<'PY'
import fcntl, os, pty, select, struct, subprocess, sys, termios, time
deadline = time.monotonic() + float(os.environ.get("PREEN_TTY_TIMEOUT", "30"))
master, slave = pty.openpty()
cols = int(os.environ.get("PREEN_TTY_COLS", "0") or 0)
if cols > 0:
    fcntl.ioctl(slave, termios.TIOCSWINSZ, struct.pack("HHHH", 24, cols, 0, 0))
p = subprocess.Popen(sys.argv[1:], stdin=subprocess.DEVNULL,
                     stdout=slave, stderr=slave)
out, timed_out = b"", False
while True:
    left = deadline - time.monotonic()
    if left <= 0:
        timed_out = True
        break
    # macOS can discard unread output when the last slave descriptor closes.
    # Keep ours open until the child exits and the master has drained.
    wait = 0 if p.poll() is not None else min(left, 0.05)
    if not select.select([master], [], [], wait)[0]:
        if wait == 0:
            break
        continue
    chunk = os.read(master, 65536)
    if not chunk:
        break
    out += chunk
os.close(slave)
os.close(master)
if timed_out:
    p.kill()
    sys.stderr.write("with_tty: timed out\n")
p.wait()
sys.stdout.write(out.decode("utf-8", "replace"))
sys.exit(124 if timed_out else p.returncode)
PY
}
