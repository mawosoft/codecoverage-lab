# Copyright (c) Matthias Wolf, Mawosoft.

using namespace System
using namespace System.Management.Automation

<#
.SYNOPSIS
    Invokes a native command and logs to the Information stream via Write-Host.
.NOTES
    - All stderr is logged after stdout. Ideally, we would use 2>&1, but PowerShell does not
      preserve the order and arbitrarily mixes output from both streams.
    - If -PassThru is specified, stdout is returned and not logged. stderr is still logged.
    - If a non-zero exit code is not ignored, an ErrorRecord is written to the Error stream
      after stderr has been logged.
#>
function InvokeNativeCommand {
    [CmdletBinding()]
    param(
        # Path or name of the native command.
        [Parameter(Mandatory)]
        [ValidateNotNullOrEmpty()]
        [string]$Path,

        # Command arguments.
        [Parameter(ValueFromRemainingArguments)]
        [Alias('Args')]
        $ArgumentList,

        # Returns stdout instead of logging it. stderr is still logged.
        [switch]$PassThru,

        # Ignores non-zero exit code.
        [switch]$IgnoreExitCode,

        # Buffers stdout and stderr and returns/logs them as single string.
        [switch]$NoStream
    )

    # This flattens only one level, just like using a splatted array.
    $ArgumentList = $ArgumentList.PSForEach({ $_ })
    # Setting this to true prevents 2>variable:stderr from being populated.
    $PSNativeCommandUseErrorActionPreference = $false
    $stdout = $null
    $stderr = $null
    $failure = $null
    $header = "NativeCommand: $Path $ArgumentList"
    try {
        if ($NoStream) {
            & $Path $ArgumentList 1>variable:stdout 2>variable:stderr
            if ($PassThru -and $null -ne $stdout) {
                [string]::Join([Environment]::NewLine, $stdout)
                $stdout = $null
            }
        }
        elseif ($PassThru) {
            & $Path $ArgumentList 2>variable:stderr
        }
        else {
            Write-Host $header
            $header = $null
            & $Path $ArgumentList 2>variable:stderr | Write-Host
        }
        if (-not $IgnoreExitCode -and $LASTEXITCODE -ne 0) {
            $failure = [ErrorRecord]::new(
                [RuntimeException]::new('Non-zero exit code: {0} (0x{0:x})' -f $LASTEXITCODE),
                'ProgramExitedWithNonZeroCode',
                [ErrorCategory]::InvalidResult,
                $Path)
        }
    }
    catch {
        $failure = $_
    }
    if ($stdout -or $stderr -or $failure) {
        $header, $stdout, $stderr | Out-String | Write-Host -NoNewline
        if ($failure) {
            $PSCmdlet.ThrowTerminatingError($failure)
        }
    }
}
