# Copyright (c) Matthias Wolf, Mawosoft.

using namespace System
using namespace System.Management.Automation

<#
.SYNOPSIS
    Invokes a CLI command and logs to the Information stream via Write-Host.
#>
function InvokeCli {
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

        # Buffers stdout and stderr and returns/logs them as single string.
        [switch]$NoStream,

        # Ignores non-zero exit code.
        [switch]$IgnoreExitCode
    )

    $cli = [CliRunner]::new($Path, $ArgumentList)
    $cli.Capture = $PassThru
    $cli.NoStream = $NoStream
    $cli.IgnoreExitCode = $IgnoreExitCode
    $cli.Run()
    if ($PassThru) {
        $cli.Stdout
    }
}
