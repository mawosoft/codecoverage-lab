# Copyright (c) Matthias Wolf, Mawosoft.

using namespace System
using namespace System.Collections.Generic
using namespace System.IO
using namespace System.Linq

class PackageMetaData {
    [string]$PackageId
    [string]$Moniker
    [string]$Family
    [string]$Platform
    [string]$CoreDllName
    [string]$ToolName
    [bool]$NoDownload
}

class PackageInfo {
    [PackageMetaData]$Meta
    [Object]$Version
    [string]$PackageId
    [string]$PackageDirectory
    [string]$PropsPath
    [string]$TargetsPath
    [string]$CoreDllPath
    [string]$ToolDllPath
    [bool]$Required

    PackageInfo([PackageMetaData]$meta, [Object]$version, [string]$packageDirectory) {
        $this.Meta = $meta
        $this.Version = $version
        $this.PackageDirectory = $packageDirectory
        $this.PackageId = '{0}@{1}' -f $this.Meta.PackageId, $this.Version
    }

    [string]ToString() { return $this.PackageId }
}

class PackageManager {
    # TODO what do we actually need here?
    [Dictionary[string, HashSet[string]]]$PlatformsByFamily
    [Dictionary[string, List[PackageInfo]]]$VersionsByPackageId
    [Dictionary[string, List[PackageInfo]]]$VersionsByMoniker
    [string]$GlobalPackagesPath

    PackageManager() {
        $this.GlobalPackagesPath = $this.GetGlobalPackagesPath()
        $this.PlatformsByFamily = [Dictionary[string, HashSet[string]]]::new([StringComparer]::OrdinalIgnoreCase)
        $this.VersionsByPackageId = [Dictionary[string, List[PackageInfo]]]::new([StringComparer]::OrdinalIgnoreCase)
        $this.VersionsByMoniker = [Dictionary[string, List[PackageInfo]]]::new([StringComparer]::OrdinalIgnoreCase)
        $data = Import-PowerShellDataFile -LiteralPath "$PSScriptRoot/../data/PackageMetaData.psd1"
        $nuget = $script:Context.GetNuGetHelper()
        foreach ($kvp in $data.GetEnumerator()) {
            $versions = $kvp.Value['Versions']
            $kvp.Value.Remove('Versions')
            $meta = [PackageMetaData]$kvp.Value
            $meta.PackageId = $kvp.Key
            if (-not $meta.Moniker) {
                $meta.Moniker = $meta.Family + '-' + $meta.Platform
            }
            $infos = [List[PackageInfo]]::new()
            # Moniker is required and Family/Platform must either both exist or not exist.
            $isValid = $meta.Moniker -and [bool]$meta.Family -eq [bool]$meta.Platform
            if ($isValid) {
                if ($versions) {
                    $versions = [array][Enumerable]::OrderDescending($versions.PSForEach({ $nuget.ParseVersion($_) }))
                    if ([Enumerable]::Count([Enumerable]::Distinct[Object]($versions)) -eq $versions.Length) {
                        # TODO Should we mark MTP platform as NoDownload?
                        foreach ($version in $versions) {
                            $path = [Path]::GetFullPath($this.GlobalPackagesPath + "/$($meta.PackageId)/$version".ToLowerInvariant())
                            $info = [PackageInfo]::new($meta, $version, $path)
                            $infos.Add($info)
                        }
                    }
                    else {
                        $isValid = $false
                    }
                }
                elseif ($meta.Moniker -eq 'vstest-netsdk') {
                    $meta.NoDownload = $true
                    $tuple = $this.GetLatestNetSdk()
                    $info = [PackageInfo]::new($meta, $nuget.ParseVersion($tuple.Item2), $tuple.Item1)
                    $infos.Add($info)
                }
                elseif ($meta.Moniker -eq 'mscc-vstudio') {
                    $meta.NoDownload = $true
                    $tuple = $this.GetLatestVStudio()
                    if ($tuple) {
                        $path = [Path]::GetFullPath($tuple.Item1 + '/Common7/IDE/Extensions/Microsoft/CodeCoverage.Console')
                        $info = [PackageInfo]::new($meta, $nuget.ParseVersion($tuple.Item2), $path)
                        $infos.Add($info)
                    }
                }
                else {
                    $isValid = $false
                }
            }
            if ($isValid -and $infos) {
                $this.VersionsByPackageId.Add($meta.PackageId, $infos)
                $this.VersionsByMoniker.Add($meta.Moniker, $infos)
                if ($meta.Family) {
                    $platforms = $this.PlatformsByFamily[$meta.Family]
                    if ($null -eq $platforms) {
                        $platforms = [HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
                        $this.PlatformsByFamily[$meta.Family] = $platforms
                    }
                    $platforms.Add($meta.Platform)
                }
            }
            if (-not $isValid) {
                throw 'Invalid package meta data for ' + $meta.PackageId
            }
        }
    }

    hidden [string]GetGlobalPackagesPath() {
        $path = InvokeCli dotnet nuget locals global-packages --list --force-english-output -PassThru
        if ($path -like 'global-packages:*') {
            return $path.Substring(16).Trim()
        }
        else {
            throw 'Could not find nuget package root.'
        }
    }

    hidden [Tuple[string, string]]GetLatestNetSdk() {
        $path = InvokeCli dotnet --list-sdks -PassThru
        if ($path -is [array]) { $path = $path[-1] }
        $m = [regex]::Match($path, '(.+?)\s+\[(.+?)\]')
        if ($m.Success) {
            $path = [Path]::Combine($m.Groups[2].Value, $m.Groups[1].Value)
            return [Tuple]::Create($path, $m.Groups[1].Value)
        }
        else {
            throw 'Could not find dotnet SDK.'
        }
    }

    hidden [Tuple[string, string]]GetLatestVStudio() {
        $vswherePath = [Path]::Combine([string]${env:ProgramFiles(x86)}, 'Microsoft Visual Studio/Installer/vswhere.exe')
        if ([File]::Exists($vswherePath)) {
            $info = InvokeCli $vswherePath -latest -format json -utf8 -PassThru | ConvertFrom-Json -AsHashtable
            if ($info -is [hashtable]) {
                return [Tuple]::Create($info.installationPath, $info.catalog.productSemanticVersion)
            }
        }
        return $null
    }
}
