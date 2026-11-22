// Copyright (c) Matthias Wolf, Mawosoft.

using System;
using System.IO;
using Xunit;

[assembly: AssemblyFixture(typeof(CoverageDemo.CopyAssemblyFixture))]

namespace CoverageDemo;

/// <summary>
/// Xunit assembly fixture to copy statically instrumented assemblies before or
/// after test run. Intended for scenarios where automatic restore of instrumented
/// assemblies cannot be disabled.
/// </summary>
public sealed class CopyAssemblyFixture : IDisposable
{
    private const string BackupExtension = ".livebackup";
    public CopyAssemblyFixture()
    {
        CopyAssembly(typeof(MyBool).Assembly.Location);
        CopyAssembly(typeof(CopyAssemblyFixture).Assembly.Location);
    }

    public void Dispose()
    {
    }

    private void CopyAssembly(string assemblyPath)
    {
        if (!File.Exists(assemblyPath)) return;
        File.Copy(assemblyPath, assemblyPath + BackupExtension, overwrite: true);
        string pdbPath = Path.ChangeExtension(assemblyPath, ".pdb");
        if (File.Exists(pdbPath))
        {
            File.Copy(pdbPath, pdbPath + BackupExtension, overwrite: true);
        }
    }
}
