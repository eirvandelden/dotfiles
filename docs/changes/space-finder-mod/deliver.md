# Delivery account: space-finder-mod

## Behaviour delivered

- `install.sh` installs the space finder mod from `eirvandelden/herdr-space-finder`: `packages.conf` lists `space-finder=eirvandelden/herdr-space-finder:mods/space-finder` in `HERDR_APP_MODS`, and the mod install task clones it and links `~/.config/herdr-app/mods/space-finder`.
- `; space` opens the space finder (`mod.open:space-finder`), also inside a terminal. `cmd-p` and `ctrl-shift-k` still open the shipped picker.
- A keys test fails when a `mod.open` binding names a mod that is not shipped, stowed or installed through `HERDR_APP_MODS`.
- `herdr-app-cores.md` documents the new binding; `GLOSSARY.md` holds the term **Space finder**.

## Evidence

- Mod release check: `eirvandelden/herdr-space-finder` is public, `main` (72d87cb) holds `mods/space-finder/mod.json`, and `herdr-app check` passes on it.
- Scratch install (`install-task-scratch`): the real task, `HERDR_APP_MODS_GIT_BASE` unset, scratch `HERDR_APP_MODS_DIR` and `HERDR_APP_HOME`, exited 0; `space-finder` links into the `eirvandelden/herdr-space-finder` clone; `herdr-app check` passed.

## Check results (fresh at 36099115)

- `full-suite`: `bin/test`, 129 files, 0 failed.
- `keys-and-mods`: keys test 11 runs, mods install test 11 runs, 0 failures.
- `rubocop`: 2 files, no offenses.
- `yamllint-markdownlint`: lefthook pre-commit on every changed file, all jobs green.

## Review outcome

- Round 1 (Claude reviewer, e8223c61): one nit, no test tied a `mod.open:<name>` to an existing mod → fixed in `Check that every mod.open binding names a known mod`.
- Round 2 (Claude reviewer, 36099115): no findings. Codex review: not enabled.

## Limitations

- The live `; space` press is not checked: `keys.json` reaches the window only through the stowed main checkout after merge. Etienne presses `; space` in a window and in a terminal after merge.
- The mod is not pinned: an existing clone fast-forwards its checked-out branch, so a bad push to `herdr-space-finder` reaches every machine at the next install.
