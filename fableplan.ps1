function fableplan {
    $ErrorActionPreference = 'Stop'

    function Merge-Settings($target, $source) {
        foreach ($property in $source.PSObject.Properties) {
            $name = $property.Name
            if ($target.$name -is [pscustomobject] -and $property.Value -is [pscustomobject]) {
                Merge-Settings $target.$name $property.Value
            } else {
                Add-Member -InputObject $target -NotePropertyName $name -NotePropertyValue $property.Value -Force
            }
        }
    }

    function Invoke-Claude($request) {
        if ($PSVersionTable.PSVersion -ge [version]'7.3') {
            $PSNativeCommandArgumentPassing = 'Standard'
            if ($request) { $request | & $claude @args } else { & $claude @args }
            return
        }

        $start = [Diagnostics.ProcessStartInfo]::new()
        $start.FileName = $claude.Source
        $start.WorkingDirectory = $PWD.ProviderPath
        $start.UseShellExecute = $false
        $start.Arguments = ($args | ForEach-Object {
            '"' + ($_ -replace '(\\*)"', '$1$1\"' -replace '(\\+)$', '$1$1') + '"'
        }) -join ' '
        $start.RedirectStandardInput = [bool]$request
        $start.RedirectStandardOutput = $request -or $args -ccontains '-p' -or $args -ccontains '--print'
        if ($start.RedirectStandardOutput) { $start.StandardOutputEncoding = [Text.Encoding]::UTF8 }

        $process = [Diagnostics.Process]::Start($start)
        try {
            if ($request) {
                $process.StandardInput.WriteLine($request)
                $process.StandardInput.Close()
            }
            if ($start.RedirectStandardOutput) {
                while ($null -ne ($line = $process.StandardOutput.ReadLine())) { $line }
            }
            $process.WaitForExit()
            $global:LASTEXITCODE = $process.ExitCode
        } finally {
            $process.Dispose()
        }
    }

    $settings = [pscustomobject]@{env = [pscustomobject]@{}}
    $forward = @()
    for ($i = 0; $i -lt $args.Count; $i++) {
        $arg = $args[$i]
        if ($arg -cmatch '^--model(=|$)') {
            throw 'fableplan: --model would replace opusplan and drop the Fable/Opus split'
        }
        if ($arg -eq '--') {
            $forward += $args[$i..($args.Count - 1)]
            break
        }
        if ($arg -ceq '--settings') {
            $i++
            if ($i -eq $args.Count) { throw 'fableplan: --settings needs a value' }
            $value = $args[$i]
        } elseif ($arg -clike '--settings=*') {
            $value = $arg.Substring(11)
        } else {
            $forward += $arg
            continue
        }

        if (!$value.TrimStart().StartsWith('{')) {
            $value = Get-Content -LiteralPath $value -Raw -Encoding UTF8
        }
        $user = ConvertFrom-Json -InputObject $value
        if ($user -isnot [pscustomobject] -or ($user.PSObject.Properties['env'] -and $user.env -isnot [pscustomobject])) {
            throw 'fableplan: --settings and its env must be JSON objects'
        }
        Merge-Settings $settings $user
    }

    $pins = @{}
    $environment = $settings.env
    if ($environment.ANTHROPIC_DEFAULT_SONNET_MODEL) {
        throw 'fableplan: execution runs in the sonnet slot. Pin Opus with ANTHROPIC_DEFAULT_OPUS_MODEL'
    }
    foreach ($family in 'Fable', 'Opus') {
        $key = "ANTHROPIC_DEFAULT_$($family.ToUpperInvariant())_MODEL"
        $pins[$key] = $environment.$key
        if ($pins[$key] -and $pins[$key] -notlike "*$family*") {
            throw "fableplan: $key is outside the $family family"
        }
        Add-Member -InputObject $environment -NotePropertyName $key -NotePropertyValue '' -Force
    }

    $claude = (Get-Command claude -CommandType Application)[0]
    $windowsPowerShell = $PSVersionTable.PSEdition -eq 'Desktop'
    $request = '{"type":"control_request","request_id":"fableplan","request":{"subtype":"get_settings"}}'
    if ($windowsPowerShell) { $inputEncoding = [Console]::InputEncoding }
    try {
        if ($windowsPowerShell) { [Console]::InputEncoding = [Text.UTF8Encoding]::new($false) }
        $response = Invoke-Claude $request -p --bare --model opus --advisor fable --no-session-persistence `
            --settings (ConvertTo-Json $settings -Depth 100 -Compress) --input-format stream-json --output-format stream-json --verbose |
            ForEach-Object { ConvertFrom-Json $_ } | Where-Object { $_.response.request_id -eq 'fableplan' }
    } finally {
        if ($windowsPowerShell) { [Console]::InputEncoding = $inputEncoding }
    }
    if ($LASTEXITCODE -ne 0) { throw "fableplan: Claude Code settings lookup exited with $LASTEXITCODE" }
    $result = $response.response.response
    $models = @{Fable = $result.applied.advisor; Opus = $result.applied.model}
    foreach ($family in @($models.Keys)) {
        $latest = $models[$family]
        if (!$latest -or $latest -eq $family -or $latest -notlike "*$family*") {
            throw "fableplan: Claude Code did not resolve the $family model alias"
        }
        $key = "ANTHROPIC_DEFAULT_$($family.ToUpperInvariant())_MODEL"
        $pin = [Environment]::GetEnvironmentVariable($key)
        foreach ($source in $result.sources) {
            $candidate = if ($source.source -eq 'flagSettings') { $pins[$key] } else { $source.settings.env.$key }
            if ($candidate) { $pin = $candidate }
        }
        if ($pin -like "*$family*" -and ($pin -replace '\[1m\]$') -ne $latest) {
            Write-Warning "fableplan: using $pin from $key instead of the latest $latest"
            $models[$family] = $pin
        }
    }

    $environment.PSObject.Properties.Remove('ANTHROPIC_DEFAULT_FABLE_MODEL')
    if ($pins.ANTHROPIC_DEFAULT_FABLE_MODEL) {
        $environment | Add-Member ANTHROPIC_DEFAULT_FABLE_MODEL $pins.ANTHROPIC_DEFAULT_FABLE_MODEL
    }
    $environment.ANTHROPIC_DEFAULT_OPUS_MODEL = $models.Fable
    $environment | Add-Member ANTHROPIC_DEFAULT_SONNET_MODEL $models.Opus -Force
    if (!$environment.PSObject.Properties['CLAUDE_CODE_SUBAGENT_MODEL']) {
        $environment | Add-Member CLAUDE_CODE_SUBAGENT_MODEL inherit
    }
    if (!($environment.PSObject.Properties.Name -like 'ANTHROPIC_CUSTOM_MODEL_OPTION*')) {
        $environment | Add-Member ANTHROPIC_CUSTOM_MODEL_OPTION opusplan
        $environment | Add-Member ANTHROPIC_CUSTOM_MODEL_OPTION_NAME 'Fable Plan'
        $environment | Add-Member ANTHROPIC_CUSTOM_MODEL_OPTION_DESCRIPTION "$($models.Fable) in plan mode, $($models.Opus) otherwise"
    }

    Invoke-Claude $null --model opusplan --permission-mode plan `
        --settings (ConvertTo-Json $settings -Depth 100 -Compress) @forward
}
