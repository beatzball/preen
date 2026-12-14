---
title: Changelog
description: Every released version of preen, what it added, and what it fixed.
editUrl: https://github.com/beatzball/preen/edit/main/CHANGELOG.md
sidebar:
  order: 8
---

<!-- GENERATED FILE — do not edit.
     Source: CHANGELOG.md at the repository root.
     Regenerate: cd site && node scripts/sync-changelog.mjs -->

All notable changes to this project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project uses [Semantic Versioning](https://semver.org/).

## [Unreleased]

### Fixed

- **Side-by-side works without `install.sh`.** A packaged preen, or a plain copy
  of `bin/preen`, now starts side-by-side on a fresh account, and `ctrl-s`
  flips it. Your own `delta.sbs` and `delta.inline` features still win.

## [0.8.0]

### Added

- **Color and indent JSON** from stdin or a `.json` file (#85). Newline-delimited
  JSON keeps every value. Optional `jq` adds indentation. Without it, preen
  colors the input with its original indentation.

## [0.7.0]

### Added

- **`ctrl-g` jumps to a Markdown heading** in the picker (#59). Choose a
  heading to scroll to its position in the current preview. Requires fzf
  0.57 or newer.

## [0.6.0]

### Added

- **`ctrl-y` sends saved worktree review notes through roost** (#54). Choose
  a matching agent pane, review the one-line payload, and confirm. Sending
  requires roost 0.13.0 or newer and uses its agent guard. Preen shows the
  saved note paths when guarded delivery is unavailable.

## [0.5.0]

### Added

- **`ctrl-l` follows relative Markdown links** in the Markdown picker (#59).
  Choose a link to select its file, or see a message when it is outside the list.
  The link menu requires fzf 0.45 or newer.
- **Install and upgrade preen with Homebrew** (#58). The tap ships tagged
  releases and installs the three tools preen needs. Theme and Git setup are
  optional steps in Getting Started.

## [0.4.0]

### Added

- **`preen log [RANGE]` browses commit history** (#56). Pick a commit to see
  its files and diffs against its first parent, or the empty tree for a root
  commit. The default range starts at the merge-base with the default branch,
  falling back to the last 50 commits when that range is empty or unavailable.
  Viewed marks persist per commit, and `ctrl-e` opens your local file at the
  commit's first hunk. Ranges with missing parent history report an error
  without fetching or presenting false root additions.
- **`ctrl-n` edits a review note per file** in diff, PR, commit, and worktree
  pickers (#52), with a separate `✎` mark. Notes persist outside checkouts, survive
  content changes, and clear when the editor saves an empty buffer.
  **`preen notes` exports plain Markdown** in the review's file order; revision,
  PR, commit SHA, and worktree targets have separate exports.

## [0.3.0]

### Added

- **`ctrl-e` opens at the first diff hunk** (#55) in recognized editors,
  using the same comparison as the preview. Unknown editors and Markdown
  still open plainly; PR mode opens your local copy of the file.
- **`ctrl-v` marks a file as viewed** in diff, PR, and worktree reviews (#51).
  Marks and a viewed count survive restarting the same review, and a changed
  diff clears its mark. Review progress is stored under `XDG_STATE_HOME/preen`,
  outside the checkout.
- **`preen watch [REV]` follows local diffs as files change** (#53). The list
  and preview refresh, the selected file stays selected, and the header shows
  when changes were last detected. Viewed marks clear when content changes.
  A clean repository waits for its first change; quitting stops polling. Watch needs fzf 0.73 or newer for stable
  selection across reloads. Other modes keep their existing fzf support.

## [0.2.0]

### Added

- **`git config preen.layout inline` starts preen inline** (#8, PR #62). Set
  it in one repository, or with `--global` for every one. `PREEN_LAYOUT` still
  wins for a single run. The docs used to say this key did nothing.

## [0.1.1]

### Added

- **preening.dev has a changelog page** (#42, PR #47), generated from this
  file. CI fails when the page drifts from it.
- **The README and the docs say how to update preen.** Pull the checkout, or
  run the install line again.

### Fixed

- **Piped input stops when there is no temporary directory** (#33, PR #46).
  With an unusable `TMPDIR`, `preen -` used to write the input to `/input.md`
  and, as root, leave it there and exit 0. It now says
  `no temporary directory under TMPDIR=...` and exits 1.

## [0.1.0]

The first numbered version. It does not try to describe everything preen does;
the README does that. It records the work that landed before versioning began:
mostly names and paths that preen listed wrong or could not open, and the CI
that now runs on the platform preen is most used on.

### Added

- **`preen --version` says which preen this is** (`-V`, or `preen version`). It
  reads the `VERSION` file at the root of the checkout preen was run from, which
  it finds by resolving the symlink `install.sh` puts on your `PATH`. A checkout
  whose `VERSION` cannot be read answers `preen unknown` and still exits 0: the
  version is what you ask for when something is wrong, so it is the one question
  that must not fail.
- **CI runs the test suite on macOS as well as Linux** (#23, PR #26). macOS
  ships bash 3.2 and BSD `sort`, `find` and `awk`, and the file lists are built
  from exactly the constructs where those disagree with bash 5 and GNU. The
  macOS job is pinned to the system bash, so a newer one on the runner cannot
  quietly take the 3.2 coverage away. Tried against 16 constructs that break on
  3.2 or BSD, the macOS job failed on all 16 and the Linux job on none.
- **CI runs `site/sync-assets.sh` instead of only parsing it** (#27, PR #29). A
  `--dry-run` resolves every source and destination without encoding anything,
  and the workflow compares the destinations with the five images the site
  actually reads. A renamed tape or a mistyped output name now fails CI; before,
  it shipped green and left the old image in place. A third runner OS added to
  the matrix now stops with a message naming it, not deep inside the suite.
- **Every GitHub Action is pinned to a commit** (#28, PR #29), with its version
  in a comment and Dependabot keeping both current. A tag can be moved to other
  code; a commit cannot. The workflow also states `permissions: contents: read`
  instead of inheriting the repository default, which took away a
  `packages: read` nothing used.

### Fixed

- **A filename with a quote, a backslash or a newline is listed and opens**
  (#3, PR #19). git escapes those bytes whatever `core.quotePath` says, so the
  name was listed in a spelling nothing could open, and the preview was blank.
  A newline was worse: it also split one file into two entries, so a
  worktree's count was too high. Every list is now read on NUL, the one byte a
  filename cannot hold, and fzf is told to read it that way.
- **`pr` mode previews an accented or odd name** (PR #19). git quotes the whole
  path in a `diff --git` header when the name holds a quote, a backslash, a
  control character or any byte above ASCII, so every accented name arrived
  quoted and the preview matched nothing. preen decodes the header now.
- **A tab in a worktree's directory name no longer breaks worktrees mode** (#24,
  PR #31). The record joined its label and its path with a tab, and the label
  already ended with the path, so the split landed in the wrong place. The pane
  counted two files, showed a blank preview, and then said the branch had
  changed nothing. The two fields are joined on a byte no real name uses.
- **A worktree preen cannot open is explained honestly** (#25, PR #31). A
  worktree deleted by hand without `git worktree prune` was blamed on git
  being older than 2.36, on any git, and preen exited 1 if it was the only one.
  Now the advice is to prune if it is gone for good, and git's version is named
  only when git really is too old. On that older git, a newline in a worktree's
  name used to list a plausible worktree that did not exist; that entry is
  dropped now, and the picker's header says one went.
- **`preen md` on a directory whose name starts with a dash finds its files**
  (#22, PR #31). `find` read the name as options.
- **`pr` mode no longer previews two files stitched together** (#22, PR #31). A
  PR holding `x.md` and a file named ` b/x.md` matched both when previewing
  `x.md`. The header is now split exactly instead of matched on its tail.
- **The mouse wheel scrolls a rendered file** (#36, PR #37). `preen FILE.md` and
  piped input page through `less`, which was never asked for the mouse, so
  under tmux the wheel did nothing while every picker mode scrolled. `less` is
  given `--mouse` when it supports it. The cost: a plain drag now selects inside
  `less`, so copying a line wants tmux copy mode or a modifier key, and the docs
  now say so (PR #39).
- **A narrow pane no longer folds a render twice** (PR #41). preen asked `tput`
  for the width in a way that often answered 80 whatever the pane was, so in a
  66-column pane a piped render was 80 wide and `less` wrapped every line again,
  mid-word. preen now asks the terminal itself. `COLUMNS` still wins, and 80 is
  still the answer when there is no terminal at all.
- **The site stopped serving its build manifest** (#7, PR #30). `/nitro.json`
  was public with a week-long cache, for a file that changes on every deploy and
  that nothing reads. It is left out of the image now.
- **An image the site cannot size fails the build** (#5, PR #30). The site reads
  sizes from PNG and WebP headers only. Anything else reserved no space on the
  page, so the layout shifted as it loaded, and nothing said so. The build now
  stops and names every such image. Converting it to WebP, or writing the tag
  with both `width` and `height`, is the way out.

### Known limits

- **`pr` mode cannot list a filename that contains a newline.** `gh pr diff
  --name-only` separates its output with newlines and has no NUL form, so such a
  name cannot be told apart from two. Every other odd name lists and opens in
  `pr` mode.
