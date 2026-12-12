# dotsync-profile

Copy a reviewed whitelist of dotfiles from this checkout into any machine's
home directory, with a dry run before anything is written.

## Quick start

```
git clone https://github.com/lyubovk-fet1985e/dotsync-profile.git
cd dotsync-profile
bin/dotsync plan --home "$HOME"
```

`plan` never writes anything. It prints one row per whitelisted entry:

```
STATE          MODE  TARGET
absent         copy  /home/ana/.bashrc
same           copy  /home/ana/.gitconfig
differs        link  /home/ana/.config/nginx/logrotate.conf
```

Then apply the same list:

```
bin/dotsync apply --home "$HOME"
```

and confirm the result later with `bin/dotsync verify --home "$HOME"`, which
exits non-zero when anything still differs.

## How it works

`bin/dotsync` loads `config/whitelist.json`, expands `~` against the
destination home, and compares each source with its target using `cmp` for
copies and `readlink` for links. Nothing outside the whitelist is read or
written, so an unexpected file in `$HOME` is never touched.

## Whitelist format

```
{
  "version": 1,
  "entries": [
    { "source": "home/bashrc", "target": "~/.bashrc", "mode": "copy" },
    { "source": "home/gitconfig", "target": "~/.gitconfig", "mode": "copy" }
  ]
}
```

| field | required | notes |
| --- | --- | --- |
| `source` | yes | repo-relative, no leading slash, no `..` segment |
| `target` | yes | `~` expands against `--home`, unique per entry |
| `mode` | no | `copy` (default) or `link` |

The loader exits 2 on an empty entry list, a missing field, an unsafe source,
an unknown mode, or a duplicated target.

## Commands and exit codes

| command | effect | exit |
| --- | --- | --- |
| `plan` | print states, write nothing | 0, or 2 on bad input |
| `apply` | copy or link stale entries | 0, or 2 on bad input |
| `verify` | print states and fail when dirty | 0 clean, 1 dirty |

Add `--dry-run` to `apply` to see the planned copies without touching disk.

## Project layout

```
bin/dotsync            command line entry point
lib/whitelist.sh       whitelist loading and path expansion
lib/sync.sh            state detection and apply logic
config/whitelist.json  default entry list
tests/run_tests.sh     end to end checks
```

## Development and tests

```
bash -n bin/dotsync lib/*.sh tests/run_tests.sh
shellcheck -S error bin/dotsync lib/*.sh tests/run_tests.sh
bash tests/run_tests.sh
```

## Limitations

Copy mode overwrites the target without a backup, and the whitelist is flat:
no per-machine overrides yet.
