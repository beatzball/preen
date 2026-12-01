---
title: Pipes
description: Pipe a diff, JSON, or Markdown into preen to render it in your terminal.
sidebar:
  order: 3
---

## Pipe anything in

![git diff piped into preen, then a markdown file piped in](/preen-pipes.webp)

Give `preen` something on stdin and no file argument, and it renders it and
quits. No picker, no fzf.

```sh
git diff | preen           # delta renders it
gh pr diff 42 | preen      # so does a PR diff
cat NOTES.md | preen       # glow renders it
preen - < NOTES.md         # the same, said out loud
git diff | preen > out.txt # color is kept in the file too
```

A single `-` is the explicit form. It asks for the same behavior out loud,
which is what you want in a script where stdin might or might not be a pipe.

## How it picks a renderer

It sniffs the content. In the first 200 lines it looks for the headers a
unified diff always has:

- a `diff --git ` line, **or**
- an `@@ ... @@` hunk header, **or**
- a `--- ` line **and** a `+++ ` line

Any one of those means `delta`. After the diff check, preen looks for JSON
objects and arrays. Other input goes to `glow` as Markdown.

The `--- ` test needs `+++ ` alongside it because markdown uses `---` too — for
a horizontal rule, and for the top of a frontmatter block. On its own it would
send half your notes to delta.

**The sniff strips ANSI escapes first.** `git diff --color=always` paints its
own header lines, so without that step `^--- ` would never match and a colored
diff would be read as markdown. This works:

```sh
git diff --color=always | preen
```

## JSON

Pipe JSON into preen or open a `.json` file directly:

```sh
tool scan --json | preen
preen scan.json
```

If the first non-whitespace character is `{` or `[`, preen tries JSON.
It removes ANSI colors before checking, so output from `jq -C` works too.
With `jq` installed, preen indents and colors the result and shows every
value in newline-delimited JSON. If parsing fails, Glow renders piped input
as Markdown or opens the original named file directly.

`jq` is optional. Without it, Glow colors the JSON using its original
indentation.

## Terminal or pipe

`preen` looks at where its own output is going:

- **To a terminal** — the result is paged through `less -R`, with `--mouse`
  when your `less` knows it, so the wheel scrolls. Search with `/`, quit with
  `q`. While `less` holds the mouse a plain drag stops selecting text — under
  tmux use `prefix + [`, which selects within the pane. The same trade as in
  [browsing](/docs/browsing).
- **To a pipe or a file** — there is no pager, and the color codes stay in the
  output.

That second case is deliberate. `git diff | preen > out.txt` keeps the color
in the file, so `less -R out.txt` later looks the same as it did live. So does
`git diff | preen | head -40`.

## Layout

The starting layout applies here too. `git config preen.layout inline` is read
from the directory you run preen in, and `PREEN_LAYOUT` beats it:

```sh
git diff | PREEN_LAYOUT=inline preen
```

Put the variable after the `|`. Written before `git diff`, it is set for git,
not for preen, and preen ignores it: you get `git config preen.layout`, or
side-by-side.

There is no `ctrl-s` on this path — there is no picker to press it in — so
those two are the only way to choose. See
[Theming](/docs/theming#starting-in-inline).

## What it needs

A piped diff needs `delta`. Markdown and JSON without `jq` need `glow` 3
or newer. These commands work without `fzf` and outside a git repository.

If stdin is empty, preen says `nothing on stdin` and exits rather than opening
an empty pager.

## Where this is already wired up for you

The `preen` difftool in your git config is built on exactly this: it makes a
plain unified diff and pipes it into `preen -`. See
[Git integration](/docs/git-integration).
