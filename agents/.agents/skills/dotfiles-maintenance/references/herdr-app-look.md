# herdr-app look: Solunized themes and the right sidebar

The `right` layout puts the sidebar on the right, with the `space-folders` and `agents` lists. Panes are cards on a frame, as in the herdr TUI. The accent is blue.

## The themes

The package holds two themes in `herdr-app/.config/herdr-app/themes/`: `solunized-light-blue` and `solunized-dark-blue`. Each file is a byte-for-byte copy of a Dist theme. The solunized repository generates the Dist themes with `ruby generate_themes.rb`. The root of `layouts/right.json` names the pair as its theme.

Copy the Dist themes after each change in the solunized repository. Run the loop from the root of the dotfiles repository:

```sh
for name in light-blue dark-blue; do
  cp ~/Developer/solunized/dist/herdr-app/solunized-$name.json herdr-app/.config/herdr-app/themes/
done
```

Then run `bin/test test/herdr_app_look_test.rb`. `test_the_themes_match_the_solunized_dist` compares each copy with its Dist theme. Set `SOLUNIZED_DIR` to read another solunized checkout. The test skips when the checkout has no `dist/herdr-app`.

`settings.json` holds no `colors`. A settings `colors.accent` overrides the accent of every theme.

## The tabs bar

`mods/tabs-right/` is a clone of the shipped `tabs` mod. It has three hand edits, listed in `HAND_EDITS` in `test/herdr_app_look_test.rb`:

1. The traffic-light padding drops the sidebar-width term, because the sidebar is not left of the tabs bar.
2. `enabled` drops `issues` from `workspace.panels` and adds it back only when the layout holds an `issues` block.
3. An Issues panel button follows the Changes button. Its icon is `data/issues/icons/issue.svg`, which the issues mod writes on its first run.

The clone gets no herdr-app updates. When `test_the_cloned_tabs_mod_differs_from_tabs_only_in_the_hand_edits` fails, clone `tabs` again in a sandbox home with `herdr-app do mod.clone '{"name":"tabs","as":"tabs-right"}'`. Copy `main.js`, `mod.json` and the `.svg` files into the package. Do not copy `jsconfig.json` or the `.d.ts` files. Then apply the three hand edits again: remove ` - (sidebar?.hidden ? 0 : sidebar?.size?.px ?? 0)` from the padding line, and make the other two edits as `HAND_EDITS` shows.

The Issues view comes from the third-party `issues` mod. `packages.conf` lists it in `HERDR_APP_MODS`, and task 55 clones and links it. The `issues` block in `layouts/right.json` and the `; i` key use it.

## Check a mod

Run `herdr-app check <mod folder>` with `HERDR_APP_HOME` set to a short scratch folder under `/tmp`. Never use `~/.config/herdr-app` for a check.

## Check the look in a sandbox

Never send a command or a keystroke to Etienne's own herdr-app window. Never start, stop or restart the `default` core.

1. Make a short home path, or the socket path is too long: `ln -sfn <scratch>/hac4-home /tmp/hac4h`. Copy the package's `layouts/right.json`, `mods/tabs-right/`, `themes/` and `settings.json` into it.
2. Start the sandbox: `HERDR_APP_HOME=/tmp/hac4h HC_SESSION=hac4 /Applications/Herdr.app/Contents/MacOS/Herdr &`. Note the pid. `HC_SESSION=hac4` keeps the sandbox off the real core.
3. Run `export HERDR_APP_HOME=/tmp/hac4h`, then `herdr-app do layout.switch --name right`. `herdr-app status` must show no errors.
4. herdr-app renders only a visible window. Before each `herdr-app shot`, run `herdr-app do window.maximize` twice.
5. Look at the shots. The sidebar is on the right. The first tab is clear of the traffic lights, with the sidebar shown and hidden (`herdr-app do layout.toggle --id sidebar`). The cards stand out from the frame. The focus border is blue.
6. Stop the sandbox window by its pid. Stop a scratch core only with `HC_SESSION=<name> hc server stop`.
