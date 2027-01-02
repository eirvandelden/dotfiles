# herdr-app look: Solunized themes

The `portrait` layout lives in `eirvandelden/herdr-portrait-layout`, with the `folder-bar`, `pane-header` and `tabs-bottom` mods. The `landscape` layout is `main-folders` of `jankeesvw/herdr-space-folders`. `packages.conf` installs both (see `herdr-app-cores.md`, "Pinned mods and layouts"). `landscape` is the laptop look: `settings.json` gives it the `main` block's values (`pane_gaps` 4, `sidebar_button` rail, `space_marks` color, `helpers` show). The accent is blue.

## The themes

The package holds two themes in `herdr-app/.config/herdr-app/themes/`: `solunized-light-blue` and `solunized-dark-blue`. Each file is a byte-for-byte copy of a Dist theme. The solunized repository generates the Dist themes with `ruby generate_themes.rb`. The `theme` in `settings.json` names the pair; the layout release has no root theme.

Copy the Dist themes after each change in the solunized repository. Run the loop from the root of the dotfiles repository:

```sh
for name in light-blue dark-blue; do
  cp ~/Developer/solunized/dist/herdr-app/solunized-$name.json herdr-app/.config/herdr-app/themes/
done
```

Then run `bin/test test/herdr_app_look_test.rb`. `test_the_themes_match_the_solunized_dist` compares each copy with its Dist theme. Set `SOLUNIZED_DIR` to read another solunized checkout. The test skips when the checkout has no `dist/herdr-app`.

`settings.json` holds no `colors`. A settings `colors.accent` overrides the accent of every theme.

## Check a mod

Run `herdr-app check <mod folder>` with `HERDR_APP_HOME` set to a short scratch folder under `/tmp`. Never use `~/.config/herdr-app` for a check.

## Check the look in a sandbox

Never send a command or a keystroke to Etienne's own herdr-app window. Never start, stop or restart the `default` core.

1. Make a short home path, or the socket path is too long: `ln -sfn <scratch>/hac4-home /tmp/hac4h`. Copy into it: `layouts/main-folders.json` and `mods/space-folders` from `jankeesvw/herdr-space-folders`, the first as `layouts/landscape.json`; `layouts/portrait.json` and `mods/` from the portrait repository, but not its own `layouts/landscape.json`; and the package's `themes/` and `settings.json`.
2. Start the sandbox: `HERDR_APP_HOME=/tmp/hac4h HC_SESSION=hac4 /Applications/Herdr.app/Contents/MacOS/Herdr &`. Note the pid. `HC_SESSION=hac4` keeps the sandbox off the real core.
3. Run `export HERDR_APP_HOME=/tmp/hac4h`, then `herdr-app do layout.switch --name landscape`. `herdr-app status` must show no errors.
4. herdr-app renders only a visible window. Before each `herdr-app shot`, run `herdr-app do window.maximize` twice.
5. Look at the shots. The panes have 4 px gaps. The folder sidebar shows its Spaces and Agents lists, with the traffic lights over the sidebar. The focus border is blue. `main-folders` keeps an 8 px margin right and below, so do not check for no margin.
6. Stop the sandbox window by its pid. Stop a scratch core only with `HC_SESSION=<name> hc server stop`.
