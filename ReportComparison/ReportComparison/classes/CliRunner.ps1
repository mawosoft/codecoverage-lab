# Copyright (c) Matthias Wolf, Mawosoft.

using namespace System
using namespace System.Collections.Generic
using namespace System.Management.Automation

[NoRunspaceAffinity()]
class CliRunner {
    [string]$Path
    [List[string]]$ArgumentList = [List[string]]::new()
    [bool]$Capture
    [bool]$NoStream
    [bool]$IgnoreExitCode
    [Object]$Stdout

    CliRunner([string]$path) {
        $this.Path = $path
    }

    CliRunner([string]$path, [Object]$arguments) {
        $this.Path = $path
        $this.AddArguments($arguments)
    }

    [void]AddArguments([Object]$arguments) {
        if (-not $arguments) { return }
        if (-not [LanguagePrimitives]::IsObjectEnumerable($arguments)) {
            $this.ArgumentList.Add($arguments)
            return
        }
        foreach ($argument in $arguments) {
            $this.AddArguments($argument)
        }
    }

    [void]Run() {
        $ErrorActionPreference = [System.Management.Automation.ActionPreference]::Stop
        $PSNativeCommandUseErrorActionPreference = $false
        $this.Stdout = $null
        $stdout2 = $null
        $stderr = $null
        $failure = $null
        $header = "cli: $($this.Path) $($this.ArgumentList)"
        try {
            if ($this.NoStream) {
                & $this.Path $this.ArgumentList 1>variable:stdout2 2>variable:stderr
                if ($this.Capture -and $null -ne $stdout2) {
                    $this.Stdout = [string]::Join([Environment]::NewLine, $stdout2)
                    $stdout2 = $null
                }
            }
            elseif ($this.Capture) {
                $this.Stdout = & $this.Path $this.ArgumentList 2>variable:stderr
            }
            else {
                Write-Host $header
                $header = $null
                & $this.Path $this.ArgumentList 2>variable:stderr | Write-Host
            }
            $exitcode = $this.IgnoreExitCode ? 0 : $global:LASTEXITCODE
            if ($exitcode -ne 0) {
                $failure = [ErrorRecord]::new(
                    [RuntimeException]::new('Non-zero exit code: {0} (0x{0:x})' -f $exitcode),
                    'ProgramExitedWithNonZeroCode',
                    [ErrorCategory]::InvalidResult,
                    $this.Path)
            }
        }
        catch {
            $failure = $_
        }
        if ($stdout2 -or $stderr -or $failure) {
            $header, $stdout2, $stderr | Out-String | Write-Host -NoNewline
            if ($failure) { throw $failure }
        }
    }
}
