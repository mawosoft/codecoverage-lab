# Copyright (c) Matthias Wolf, Mawosoft.

using namespace System
using namespace System.Collections.Generic
using namespace System.IO
using namespace System.Linq
using namespace System.Xml.Linq

class ProjectInfo {
    [string]$Moniker
    [string]$Config
    [string]$ProjectPath
    [string]$TargetPath
    [string]$PackageId
    [bool]$Required
}

class ProjectManager {

    hidden [hashtable]$_testProjects = @{}
    hidden [hashtable]$_projectPaths = @{
        comparer = '../ReportComparer/ReportComparer.csproj'
        source   = 'CoverageDemo/CoverageDemo.csproj'
        test     = 'CoverageDemo.Tests/CoverageDemo.Tests.csproj'
        mtp      = 'CoverageDemo.Tests.MTP/CoverageDemo.Tests.MTP.csproj'
        download = 'HelperProjects/PackageDownload.proj'
        crossgen = 'HelperProjects/ResolveCrossgen.csproj'
        build    = 'HelperProjects/build.proj'
        restore  = 'HelperProjects/restore.slnx'
    }

    ProjectManager() {
        $root = $script:Context.ProjectDirectory
        $absolute = @{}
        foreach ($kvp in $this._projectPaths.GetEnumerator()) {
            $absolute.Add($kvp.Key, [Path]::GetFullPath([Path]::Combine($root, $kvp.Value)))
        }
        $this._projectPaths = $absolute
    }

    [string]GetCrossgenProjectPath() {
        return $this._projectPaths['crossgen']
    }

    [ProjectInfo]GetComparerProject([string]$config) {
        if (-not $config) { $config = 'Debug' }
        $project = [ProjectInfo]@{
            Moniker     = 'comparer'
            Config      = $config
            ProjectPath = $this._projectPaths['comparer']
        }
        $projectName = [Path]::GetFileNameWithoutExtension($project.ProjectPath)
        $project.TargetPath = [Path]::GetFullPath([Path]::Combine(
                $script:Context.BuildArtifactDirectory,
                'bin',
                $projectName,
                $config.ToLowerInvariant(),
                $projectName + '.dll'))
        return $project
    }

    [ProjectInfo]GetTestProject([PackageInfo]$package, [string]$config) {
        if (-not $config) { $config = 'Debug' }
        if ($package.Meta.Platform -eq 'mtp') {
            $moniker = 'mtp'
            $suffix = '_{0}_{1}' -f $package.Meta.Family, $package.Version
        }
        else {
            $moniker = 'test'
            $suffix = ''
        }
        $key = '{0}{1}/{2}' -f $moniker, $suffix, $config
        $project = $this._testProjects[$key]
        if ($project) { return $project }
        $project = [ProjectInfo]@{
            Moniker     = $moniker
            Config      = $config
            ProjectPath = $this._projectPaths[$moniker]
            PackageId   = $package.PackageId
        }
        # TODO ChangeExtension is not suitable for suffix
        $this._testProjects[$key] = $project
        if ($suffix) {
            $project.ProjectPath = [Path]::ChangeExtension(
                $project.ProjectPath,
                $suffix + [Path]::GetExtension($project.ProjectPath))
        }
        $projectName = [Path]::GetFileNameWithoutExtension($project.ProjectPath)
        $assemblyName = $suffix ? [Path]::GetFileNameWithoutExtension($this._projectPaths['test']) : $projectName
        $project.TargetPath = [Path]::GetFullPath([Path]::Combine(
                $script:Context.BuildArtifactDirectory,
                'bin',
                $projectName,
                $config.ToLowerInvariant(),
                $assemblyName + '.dll'))
        return $project
    }

    # TODO gather downloads directly from PackageManager?
    [void]BuildRequiredProjects([PackageInfo[]]$packageDownloads, [bool]$force) {
        $mtpFile = $null
        $skipDownloads = [HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        $configs = [HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        $inputs = [List[XElement]]::new()
        $restoreProjectPaths = [HashSet[string]]::new($global:IsWindows ? [StringComparer]::OrdinalIgnoreCase : [StringComparer]::Ordinal)
        foreach ($project in $this._testProjects.Values) {
            if (-not $project.Required) { continue }
            if ($force -or -not [File]::Exists($project.TargetPath)) {
                if ($project.Moniker -eq 'MTP') {
                    $mtpFile ??= @{
                        Document = [XDocument]::Load($this._projectPaths['mtp'])
                        Modified = [File]::GetLastWriteTimeUtc($this._projectPaths['mtp'])
                    }
                    $idver = $project.PackageId -csplit '@'
                    $xdoc = [XDocument]::new($mtpFile.Document)
                    $xdoc.Root.Add([XElement]::new([XName]'ItemGroup',
                            [XElement]::new([XName]'PackageReference',
                                [XAttribute]::new('Include', $idver[0]),
                                [XAttribute]::new('VersionOverride', $idver[1]))))
                    $xdoc.Save($project.ProjectPath)
                    [File]::SetLastWriteTimeUtc($project.ProjectPath, $mtpFile.Modified)
                    $skipDownloads.Add($project.PackageId)
                }
                $configs.Add($project.Config)
                $restoreProjectPaths.Add($project.ProjectPath)
                $inputs.Add([XElement]::new(
                        [XName]'BuildInput',
                        [XAttribute]::new('Include', $project.ProjectPath),
                        [XAttribute]::new('AdditionalProperties', 'Configuration=' + $project.Config)))
            }
        }
        $path = $this._projectPaths['source']
        foreach ($config in $configs) {
            $restoreProjectPaths.Add($path)
            $inputs.Add([XElement]::new(
                    [XName]'BuildFirstInput',
                    [XAttribute]::new('Include', $path),
                    [XAttribute]::new('AdditionalProperties', 'Configuration=' + $config)))
        }
        $downloads = [List[PackageInfo]]::new()
        foreach ($download in $packageDownloads) {
            if ($skipDownloads.Contains($download.PackageId)) { continue }
            if ($force -or -not [Directory]::Exists($download.PackageDirectory)) {
                $downloads.Add($download)
            }
        }
        if ($downloads.Count -ne 0) {
            $path = $this._projectPaths['download']
            $xdoc = [XDocument]::Load($path)
            $path = [Path]::ChangeExtension($path, '_temp' + [Path]::GetExtension($path))
            $restoreProjectPaths.Add($path)
            $xelem = [XElement]::new([XName]'ItemGroup')
            $xdoc.Root.Add($xelem)
            foreach ($download in [Enumerable]::GroupBy[PackageInfo, string](
                    $downloads,
                    { param($p) $p.Meta.PackageId },
                    [StringComparer]::OrdinalIgnoreCase)) {
                $xelem.Add([XElement]::new(
                        [XName]'PackageDownload',
                        [XAttribute]::new('Include', $download.Key),
                        [XAttribute]::new('Version', '[' + [string]::Join('];[', $download.Version) + ']')))
            }
            $xdoc.Save($path)
        }
        if ($restoreProjectPaths.Count -ne 0) {
            $xdoc = [XDocument]::new([XElement]::new([XName]'Solution'))
            foreach ($path in $restoreProjectPaths) {
                $xdoc.Root.Add([XElement]::new(
                        [XName]'Project',
                        [XAttribute]::new('Path', $path),
                        [XAttribute]::new('Type', '00000000-0000-0000-0000-000000000000')))
            }
            $path = $this._projectPaths['restore']
            $xdoc.Save($path)
            $inputs.Add([XElement]::new([XName]'RestoreInput', [XAttribute]::new('Include', $path)))
        }
        if ($inputs.Count -ne 0) {
            $path = $this._projectPaths['build']
            $xdoc = [XDocument]::Load($path)
            $path = [Path]::ChangeExtension($path, '_temp' + [Path]::GetExtension($path))
            $xdoc.Root.Add([XElement]::new([XName]'ItemGroup', $inputs))
            $xdoc.Save($path)
            $cli = [CliRunner]::new('dotnet', @('msbuild', $path))
            $cli.Run()
        }
    }
}
