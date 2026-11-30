# Delivery account: node-26-default

Behaviour delivered: Node 26 from Homebrew is the default. `~/.nodes/node-26` links to brew's Node. Install task 31 links brew's Node instead of building with `node-build`, and refuses conflicts and wrong majors. The pre-push version check accepts a major. The `dotfiles-maintenance` skill says new Nodes come from brew.

Evidence: `bin/test` 97 runs, 0 failures. `install_node_runtime` and `isolated_git` tests: 33 runs, 0 failures. shellcheck, rubocop, yamllint and markdownlint clean. A fresh shell prints v26.13.1 through `~/.nodes/node-26/bin/node`. `readlink ~/.nodes/node-26` equals `brew --prefix node`.

Review: five rounds. Round 1 raised one Important and three nits, round 2 one Important and two nits, rounds 3 and 4 one nit each. All fixed. Round 5 found nothing.

Limits: task 31 ran against a fake brew in tests, not for real, because `node-26` already links to brew on this machine.
