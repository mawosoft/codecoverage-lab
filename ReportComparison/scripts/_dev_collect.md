# Cmdlines for running collect

Parameters

- CommandPath (dotnet)
- ArgumentList
- SettingsFilePath
- SettingsFileContent
- TargetDir
- BackupFilter
- InstrumentedFilter
- ResultDir (also in args, thus must be pre-created)
- DiagDir (also in args, thus must be pre-created)
- BackupDir
- DestinationReportFile
- DestinationDiagDir
- DestinationInstrumentedDir
- DiagPrefix
- InstrumentedPrefix

Before

- Empty ResultDir, DiagDir, BackupDir
- Backup assemblies
- Write settings file

After

- Move report to destination
- Move diags to destination
- Move `.livebackup` to instrumented destination
- Restore backups
- Delete `.livebackup` files
- Delete `.orig` files (only for instrument)
- Delete settings file

## coverlet-vstest / mscc-vstest

```
dotnet test projectfile --no-build '-p:CoverageProps=propsfile' '-p:CoverageProps=targetsfile' --configuration Debug --collect friendlyname --diag diagfile --results-directory resultdir --settings settingsfile
```

## coverlet-msbuild

```
dotnet test projectfile --no-build '-p:CoverageProps=propsfile' '-p:CoverageProps=targetsfile' '-p:CollectCoverage=true' '-p:settingname=value' '-p:CoverletOutput=file' --configuration Debug --diag diagfile --results-directory resultdir
```
- The `resultdir` is not strictly needed since we specify the output file directly, but we may get an unwanted default otherwise.
- Alternatively, use `'-p:CoverletOutput=resultdir/'` to sync with similar invokes.

## coverlet-dotnet

```
dotnet coverlet.console.dll bindir --target testexe [--targetargs 'arg1 arg2'] --toolsetting --output reportfile [--verbosity detailed]
```
- `testexe` should be the non-MTP version. Less overhead, no implicit TestResults folder, no target args required.
- `--targetargs` must be a single string.
- `--verbosity` only console logging, no diag file. Use either `detailed` if we want some diags, or `minimal` to suppress the coverage summary.

## mscc-dotnet / mscc-vstudio

```
# dynamic
dotnet dotnet-coverage.dll collect testexe [args] --settings settingsfile --output reportfile --log-level Verbose --log-file diagfile
# static
dotnet dotnet-coverage.dll collect testexe [args] --include-files bindir/ --settings settingsfile --output reportfile --log-level Verbose --log-file diagfile
# instrument
dotnet dotnet-coverage.dll instrument dllfile --settings settingsfile --log-level Verbose --log-file diagfile
# vstudio
# Microsoft.CodeCoverage.Console.exe instead of dotnet dotnet-coverage.dll
```
- Static instrumentation creates original backup in same dir with `.orig` extension, e.g. `Some.Thing.dll.orig`.
- `instrument`/`uninstrument` always exits with 0, no failure indication.

## coverlet-mtp / mscc-mtp

```
testexe --coverlet|--coverage --results-directory resultdir --diagnostic-output-directory diagdir --diagnostic --config-file tesconfigjson

#    --diagnostic-file-prefix
#        Replace '[log]_.' with the specified log file name prefix.
```
- Not all versions of `coverlet.MTP` support `--config-file`
