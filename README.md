# fableplan

**Fable plans, Opus executes.** `fableplan` starts Claude Code with the latest
Fable in plan mode and the latest Opus for everything after it, so you get
Fable's plan without paying Fable's price to carry it out.

<img width="1335" height="299" alt="Fable Plan in Claude Code" src="https://github.com/user-attachments/assets/116e7728-4633-4fcc-a2a5-af2a8f316ac2" />

Claude Code has a built-in mode like this, called
[`opusplan`](https://code.claude.com/docs/en/model-config#opusplan-model-setting),
which plans with Opus and executes with Sonnet. fableplan moves both up a model.

## Use it

```sh
fableplan                  # start a new session in plan mode
fableplan -c               # continue the latest session in plan mode
fableplan --resume <id>    # resume a session by ID in plan mode
```

Leave plan mode as you usually do, and Claude Code switches to Opus. Any other
`claude` option works too, except `--model`.

## Install

You need Claude Code 2.1.280 or later, signed in to an account that can use
Fable. The newest models need a newer version, such as 2.1.354 for Opus 5.6.
Except in PowerShell, you also need [`jq`](https://jqlang.org) 1.7 or later.

**zsh**

```sh
git clone https://github.com/tylerlaprade/fableplan ~/.fableplan
echo 'source ~/.fableplan/fableplan.sh' >> ~/.zshrc
```

**bash**

```sh
git clone https://github.com/tylerlaprade/fableplan ~/.fableplan
echo 'source ~/.fableplan/fableplan.sh' >> ~/.bashrc    # ~/.bash_profile on macOS
```

**fish**

```sh
git clone https://github.com/tylerlaprade/fableplan ~/.fableplan
mkdir -p ~/.config/fish/functions
ln -s ~/.fableplan/fableplan.fish ~/.config/fish/functions/fableplan.fish
```

**PowerShell**, including Windows PowerShell 5.1

```powershell
git clone https://github.com/tylerlaprade/fableplan "$HOME\.fableplan"
New-Item -ItemType Directory -Force (Split-Path $PROFILE) | Out-Null
Add-Content -LiteralPath $PROFILE -Value ("`n" + '. "$HOME\.fableplan\fableplan.ps1"')
. "$HOME\.fableplan\fableplan.ps1"
```

If PowerShell then says that running scripts is disabled, run
`Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`.

Open a new terminal tab and run `fableplan`.

With a zsh plugin manager, use `antigen bundle tylerlaprade/fableplan` or
`zinit light tylerlaprade/fableplan` instead. For Oh My Zsh, clone the
repository into `${ZSH_CUSTOM:-~/.oh-my-zsh/custom}/plugins/fableplan` and add
`fableplan` to `plugins=(...)`.

To update, run `git pull` in the `.fableplan` folder and open a new tab. To
uninstall, remove the line, link or plugin entry you added, then delete the
folder.

## Good to know

- **Resume with `fableplan`, not `claude`.** Plain `claude` goes back to
  planning with Opus and executing with Sonnet.
- **It only changes the session you start with it.** Your settings and your
  other sessions stay as they are.
- **Inside the session, `opus` means Fable and `sonnet` means Opus.** That
  includes subagents that ask for one of those by name. The startup banner still
  says Opus Plan, and `/model` says Fable Plan.
- **Start a fresh session to plan again after a long one.** Above 200,000 tokens,
  Claude Code has kept using Opus in plan mode without saying so.
- **Fable may be billed separately.** On some plans it uses
  [usage credits](https://code.claude.com/docs/en/model-config#fable-and-usage-credits).

At API prices, carrying out a 100,000-token plan over about 50 turns costs $3.85
on Opus 5.6, compared with $6.10 on Fable 5.2.
[How that's worked out](docs/details.md#cost)

[More details](docs/details.md): using an older Fable or Opus, your own
`--settings`, other cloud providers, and checking which model is in use.

## License

[GPL-3.0](LICENSE)
