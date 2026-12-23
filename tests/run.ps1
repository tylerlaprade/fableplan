$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
$env:PATH = $env:RUNNER_TEMP
$env:FAKE_CLAUDE_LAUNCH = Join-Path $env:RUNNER_TEMP 'launch.json'
$env:FAKE_USER_SETTINGS = '{}'
$env:ANTHROPIC_DEFAULT_OPUS_MODEL = 'claude-fable-5'
$env:ANTHROPIC_DEFAULT_FABLE_MODEL = $null
$env:ANTHROPIC_DEFAULT_SONNET_MODEL = $null

function Check($actual, $expected) {
    if ($actual -cne $expected) { throw "Expected <$expected>, got <$actual>" }
}

function Read-Launch {
    Get-Content -LiteralPath $env:FAKE_CLAUDE_LAUNCH -Raw -Encoding UTF8 | ConvertFrom-Json
}

function Refused {
    if (Test-Path $env:FAKE_CLAUDE_LAUNCH) { Remove-Item $env:FAKE_CLAUDE_LAUNCH }
    try { fableplan @args } catch {
        Check (Test-Path $env:FAKE_CLAUDE_LAUNCH) $false
        return
    }
    throw "Expected fableplan to refuse $args"
}

$PROFILE = Join-Path $env:RUNNER_TEMP 'fresh profile/Microsoft.PowerShell_profile.ps1'
$readme = Get-Content "$root/README.md" -Raw -Encoding UTF8
$install = [regex]::Match($readme, '(?s)```powershell\r?\n[^\n]+\n(.*?)```').Groups[1].Value
. ([scriptblock]::Create($install.Replace('$HOME\.fableplan', $root)))
Remove-Item Function:fableplan
. $PROFILE

$prompt = 'say "hello world" in C:\a path\'
$encoding = [Console]::InputEncoding
fableplan -p $prompt '"two words"' fail
$launchExit = $LASTEXITCODE
Check ([Console]::InputEncoding) $encoding
$launch = Read-Launch
Check ($launch[0..4] -join ' ') '--model opusplan --permission-mode plan --settings'
if ($launch.Count -ne 10) { throw "Wrong argument list: $($launch | ConvertTo-Json -Compress)" }
Check $launch[6] '-p'
Check $launch[7] $prompt
Check $launch[8] '"two words"'
Check $launch[9] 'fail'
Check $launchExit 37
$settings = $launch[5] | ConvertFrom-Json
Check $settings.env.ANTHROPIC_DEFAULT_OPUS_MODEL 'claude-fable-5-1'
Check $settings.env.ANTHROPIC_DEFAULT_SONNET_MODEL 'claude-opus-5-5'
Check $settings.env.CLAUDE_CODE_SUBAGENT_MODEL 'inherit'
Check $settings.env.ANTHROPIC_CUSTOM_MODEL_OPTION_NAME 'Fable Plan'

fableplan interrupt
if ($LASTEXITCODE -eq 0) { throw 'claude was not interrupted' }
Check (Read-Launch)[6] 'interrupt'
Check $env:ANTHROPIC_DEFAULT_OPUS_MODEL 'claude-fable-5'
Check $env:ANTHROPIC_DEFAULT_SONNET_MODEL $null

$file = Join-Path $env:RUNNER_TEMP 'user settings.json'
'{"env":{"FROM":"file"},"permissions":{"allow":["Bash(ls)"]}}' | Set-Content $file -Encoding UTF8
$flags = @('--settings', $file, '--settings={"env":{"FROM":"flag","ANTHROPIC_DEFAULT_FABLE_MODEL":"claude-fable-5","ANTHROPIC_CUSTOM_MODEL_OPTION":"mine"},"permissions":{"deny":["Bash(rm)"]}}', '--', '--model', 'sonnet')
$env:FAKE_USER_SETTINGS = '{"env":{"ANTHROPIC_DEFAULT_OPUS_MODEL":"claude-opus-4-6[1m]"}}'
$warnings = fableplan @flags 3>&1
Check $warnings.Count 2
$launch = Read-Launch
Check ($launch[6..8] -join ' ') '-- --model sonnet'
$settings = $launch[5] | ConvertFrom-Json
Check $settings.env.FROM 'flag'
Check $settings.permissions.allow[0] 'Bash(ls)'
Check $settings.permissions.deny[0] 'Bash(rm)'
Check $settings.env.ANTHROPIC_DEFAULT_OPUS_MODEL 'claude-fable-5'
Check $settings.env.ANTHROPIC_DEFAULT_SONNET_MODEL 'claude-opus-4-6[1m]'
Check $settings.env.ANTHROPIC_CUSTOM_MODEL_OPTION 'mine'
Check $settings.env.ANTHROPIC_CUSTOM_MODEL_OPTION_NAME $null

Refused --model opus
Refused --model=sonnet
Refused --settings '{bad'
Refused --settings
Refused --settings '{"env":{"ANTHROPIC_DEFAULT_OPUS_MODEL":"claude-fable-5"}}'
Refused --settings '{"env":{"ANTHROPIC_DEFAULT_SONNET_MODEL":"claude-opus-5"}}'
$env:FAKE_CLAUDE_UNRESOLVED = 'fable'
Refused
$env:FAKE_CLAUDE_UNRESOLVED = $null
$env:FAKE_USER_SETTINGS = '{}'
$env:ANTHROPIC_DEFAULT_OPUS_MODEL = 'claude-opus-4-8'
fableplan -c
Check $LASTEXITCODE 0
Check ((Read-Launch)[5] | ConvertFrom-Json).env.ANTHROPIC_DEFAULT_SONNET_MODEL 'claude-opus-4-8'
Write-Output "PowerShell $($PSVersionTable.PSVersion) passed"
