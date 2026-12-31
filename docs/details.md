# Details

## How it works

Claude Code's `opusplan` mode uses whatever the `opus` alias names in plan mode,
and whatever `sonnet` names otherwise. fableplan points both somewhere else for
one session, through `--settings`:

| Mode | Alias | Variable fableplan sets | Model |
| --- | --- | --- | --- |
| Plan | `opus` | `ANTHROPIC_DEFAULT_OPUS_MODEL` | The latest Fable |
| Everything else | `sonnet` | `ANTHROPIC_DEFAULT_SONNET_MODEL` | The latest Opus |

Those variables need full model names, so each launch first asks your installed
Claude Code what `fable` and `opus` stand for. That takes about half a second and
makes no API call. When a new Fable or Opus comes out, you get it with the Claude
Code update that adds it. If Claude Code can't name one of them, fableplan stops
with an error.

It also sets `CLAUDE_CODE_SUBAGENT_MODEL=inherit`. Subagents that don't choose
a model use the session's current one, and the rest keep their choice.

## Using an older Fable or Opus

Set `ANTHROPIC_DEFAULT_FABLE_MODEL` to an older Fable, or
`ANTHROPIC_DEFAULT_OPUS_MODEL` to an older Opus, in your shell or your settings.
fableplan uses it and prints a warning. To give a model older than Opus 4.7 a 1M
context window, add `[1m]` to its name.

In your shell or settings files, a name from the wrong family is ignored. In
`--settings`, it stops the launch, and so does `ANTHROPIC_DEFAULT_SONNET_MODEL`.

## Your own `--settings` and `--model`

Claude Code keeps only the last `--settings` it's given, so fableplan merges
yours into its own. You can pass a JSON string or a file, more than once.

`--model` stops the launch, because it would replace the plan-and-execute split.

fableplan adds Fable Plan to `/model` through `ANTHROPIC_CUSTOM_MODEL_OPTION`. If
you pass that variable in `--settings`, your entry appears instead. One set in
your shell or settings files is replaced for the session. Settings managed by
your organization override everything fableplan passes.

## Amazon Bedrock, Google Cloud and Microsoft Foundry

When a request is flagged by a model's safety checks, Claude Code can
[run it again on another model](https://code.claude.com/docs/en/model-config#automatic-model-fallback).
On these providers it uses the model in `ANTHROPIC_DEFAULT_OPUS_MODEL`, which
fableplan points at Fable, so a flagged request can be refused instead.

## Planning in a long session

Above 200,000 tokens, Claude Code 2.1.282 kept using Opus in plan mode and
showed no notice. To plan with Fable again, start a fresh session from the plan
file.

## Cost

Prices per million tokens on December 31, 2026, from
[Anthropic's pricing page](https://platform.claude.com/docs/en/about-claude/pricing):

| Model | Input | Output | 5-minute cache write | Cache read |
| --- | --- | --- | --- | --- |
| Fable 5.2 | $8 | $40 | $10 | $0.20 |
| Opus 5.6 | $4 | $20 | $5 | $0.20 |

Planning costs the same either way, so this compares only what comes after. It
assumes a 100,000-token plan that you review for more than five minutes, and
about 50 turns of work that grow the session to 250,000 tokens, with 8 million
tokens read from cache and 50,000 written as output.

| | Fable 5.2 | Opus 5.6 |
| --- | --- | --- |
| Cache writes, 250,000 tokens | $2.50 | $1.25 |
| Output, 50,000 tokens | $2.00 | $1.00 |
| Cache reads, 8 million tokens | $1.60 | $1.60 |
| **Total** | **$6.10** | **$3.85** |

Each model has its own cache. Going back to plan mode writes the whole session
to Fable's cache again, which costs up to $2 at 200,000 tokens.

## Check which model is in use

These two commands each send one short request. The first should name a Fable,
and the second an Opus. They need `jq`:

```sh
fableplan -p --output-format json "Reply OK" | jq '.modelUsage | keys'
fableplan -p --permission-mode acceptEdits --output-format json "Reply OK" | jq '.modelUsage | keys'
```

## Development

The tests run against a stand-in `claude`, so none of them reaches the API. CI
runs them in bash, zsh, fish and PowerShell. To run them yourself, install
[ShellCheck](https://www.shellcheck.net) and
[Bats](https://bats-core.readthedocs.io):

```sh
shellcheck --shell=bash fableplan.sh
shellcheck tests/bin/claude tests/run.sh tests/fableplan.bats
FABLEPLAN_SHELL=bash bats tests   # also zsh, or fish where it is installed
```
