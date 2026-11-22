# Copyright (c) Matthias Wolf, Mawosoft.

using namespace System
using namespace System.IO

class ArtifactManager {
    hidden [string]$_artifactDirectory
    hidden [hashtable]$_subDirectories
    hidden [string]$_diagMainLogFile

    ArtifactManager([string] $artifactDir) {
        $this._artifactDirectory = [Directory]::CreateDirectory($artifactDir).FullName
        $this._subDirectories = @{}
    }

    [string]GetArtifactDirectory() { return $this._artifactDirectory }
    [string]GetHtmlReportDirectory([string]$config) { return $this.GetDirectory('html-reports', $config) }
    [string]GetComparisonDirectory([string]$config) { return $this.GetDirectory('comparisons', $config) }
    [string]GetInstrumententationDirectory([string]$config) { return $this.GetDirectory('instrumentations', $config) }

    [string]GetReportDirectory([string]$config, [ArtifactKind]$reportKind) {
        $folder = ''
        if ($config) {
            if ($reportKind -eq [ArtifactKind]::CollectedReport) {
                $folder = $config + '/c'
            }
            elseif ($reportKind -band [ArtifactKind]::MergedReport) {
                $folder = $config + '/m'
            }
        }
        return $this.GetDirectory('reports', $folder)
    }

    [string]GetDiagDirectory([string]$config) {
        if ($null -eq $this._subDirectories['diag']) {
            $stamp = [datetime]::Now
            do {
                $path = $this._artifactDirectory + '/diag/' + $stamp.ToString('yyyy-MM-dd_hh-mm-ss_fff')
                $stamp += [timespan]::FromMilliseconds(1)
            } while ([Directory]::Exists($path))
            $path = [Directory]::CreateDirectory($path).FullName
            $this._subDirectories['diag'] = @{ '' = $path }

        }
        return $this.GetDirectory('diag', $config)
    }

    [string]GetMainLogFile() {
        if (-not $this._diagMainLogFile) {
            $this._diagMainLogFile = [Path]::Combine($this.GetDiagDirectory(''), 'ReportComparison.log')
            [File]::Create($this._diagMainLogFile).Dispose()
        }
        return $this._diagMainLogFile
    }

    hidden [string] GetDirectory([string]$topFolder, [string]$subFolder) {
        $dirs = $this._subDirectories[$topFolder]
        if ($null -eq $dirs) {
            $this._subDirectories[$topFolder] = $dirs = @{}
            $dirs[''] = [Directory]::CreateDirectory([Path]::Combine($this._artifactDirectory, $topFolder)).FullName
        }
        $dir = $dirs[$subFolder]
        if ($null -eq $dir) {
            $subFolder = $subFolder.ToLowerInvariant()
            $dirs[$subFolder] = $dir = [Directory]::CreateDirectory([Path]::Combine($dirs[''], $subFolder)).FullName
        }
        return $dir
    }
}
