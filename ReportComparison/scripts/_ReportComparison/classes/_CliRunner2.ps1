# Copyright (c) Matthias Wolf, Mawosoft.

using namespace System
using namespace System.Collections.Generic
using namespace System.Diagnostics
using namespace System.Management.Automation
using namespace System.Reflection.Emit
using namespace System.Text
using namespace System.Threading.Tasks

[NoRunspaceAffinity()]
class CliRunnerResult {
    [string]$Stdout
    [string]$Stderr
    [int]$ExitCode
    [ErrorRecord]$Error
}

[NoRunspaceAffinity()]
class CliRunner {
    [string]$Path
    [List[string]]$ArgumentList = [List[string]]::new()
    [bool]$NoStdoutLog
    [bool]$IgnoreExitCode
    [Task[CliRunner]]$WaitTask
    [CliRunnerResult]$Result

    hidden [JobState]$_state # Only NotStarted/Running/Completed
    hidden [Process]$_process
    hidden [Task[]]$_tasks

    hidden static [Delegate]$s_WhenAllContinuation

    static CliRunner() {
        $dm = [DynamicMethod]::new('', [CliRunner], [Type[]]@([Task], [Object]), $true)
        $il = $dm.GetILGenerator()
        $il.Emit([OpCodes]::Ldarg_0)
        # Observe exception in case task was faulted
        $il.Emit([OpCodes]::Callvirt, [Task].GetProperty('Exception').GetMethod)
        $il.Emit([OpCodes]::Pop)
        $il.Emit([OpCodes]::Ldarg_1)
        $il.Emit([OpCodes]::Castclass, [CliRunner])
        $il.Emit([OpCodes]::Ret)
        [CliRunner]::s_WhenAllContinuation = $dm.CreateDelegate([Func[Task, Object, CliRunner]])
    }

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
        $this.Start()
        $this.Receive()
    }

    [void]Start() {
        if ($this._state -ne [JobState]::NotStarted) { throw [InvalidOperationException]::new() }
        $this._state = [JobState]::Running
        $this._tasks = [Task[]]@([Task]::FromResult(''), [Task]::FromResult(''), [Task]::CompletedTask)
        try {
            $psi = [ProcessStartInfo]::new($this.Path, $this.ArgumentList)
            $psi.WorkingDirectory = $global:ExecutionContext.SessionState.Path.CurrentFileSystemLocation.Path
            $psi.RedirectStandardOutput = $true
            $psi.RedirectStandardError = $true
            $psi.CreateNoWindow = $true
            $this._process = $p = [Process]::new()
            $p.StartInfo = $psi
            $p.Start()
            $this._tasks[0] = $p.StandardOutput.ReadToEndAsync()
            $this._tasks[1] = $p.StandardError.ReadToEndAsync()
            $this._tasks[2] = $p.WaitForExitAsync()
        }
        catch {
            $this._tasks[2] = [Task]::FromException($_.Exception)
            $this._process?.Dispose()
            $this._process = $null
        }
        $this.WaitTask = [Task]::WhenAll($this._tasks).ContinueWith([CliRunner]::s_WhenAllContinuation, $this)
    }

    [void]Receive() {
        if ($this._state -ne [JobState]::Running) { throw [InvalidOperationException]::new() }
        $this._state = [JobState]::Completed
        $this.WaitTask = $null
        $this.Result = [CliRunnerResult]::new()
        try {
            [Task]::WaitAll($this._tasks)
        }
        catch {
            $this.Result.Error = $_
        }
        if ($this._tasks[0].IsCompletedSuccessfully) { $this.Result.Stdout = $this._tasks[0].Result }
        if ($this._tasks[1].IsCompletedSuccessfully) { $this.Result.Stderr = $this._tasks[1].Result }
        if ($this._tasks[2].IsCompletedSuccessfully) { $this.Result.ExitCode = $this._process?.ExitCode }
        $this._process?.Dispose()
        $this._process = $null
        $this._tasks = $null
        if ($null -eq $this.Result.Error -and $this.Result.ExitCode -ne 0 -and -not $this.IgnoreExitCode) {
            $this.Result.Error = [ErrorRecord]::new(
                [RuntimeException]::new('Non-zero exit code: {0} (0x{0:x})' -f $this.Result.ExitCode),
                'ProgramExitedWithNonZeroCode',
                [ErrorCategory]::InvalidResult,
                $this)
        }
        $stdout = $this.NoStdoutLog ? $null : $this.Result.Stdout
        if ($stdout -or $this.Result.Stderr -or $this.Result.Error) {
            $sb = [StringBuilder]::new(512)
            $sb.Append('cli: ').Append($this.Path).Append(' ').AppendJoin(' ', $this.ArgumentList).AppendLine()
            $sb.Append($stdout)
            if ($sb.Chars($sb.Length - 1) -ne [char]"`n") { $sb.AppendLine() }
            $sb.Append($this.Result.Stderr)
            if ($sb.Chars($sb.Length - 1) -ne [char]"`n") { $sb.AppendLine() }
            Write-Host ($sb.ToString()) -NoNewline
            if ($this.Result.Error) { throw $this.Result.Error }
        }
    }
}
