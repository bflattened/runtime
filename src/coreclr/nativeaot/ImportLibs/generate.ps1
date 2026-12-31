# Regenerates the .def files in this directory from the import libraries in a Windows SDK.
#
# Run from a Visual Studio developer prompt (dumpbin.exe must be on PATH), e.g.:
#
#   ./generate.ps1 -SdkLibPath "C:\Program Files (x86)\Windows Kits\10\Lib\10.0.26100.0\um"

param(
    [Parameter(Mandatory = $true)]
    [string]$SdkLibPath
)

$ErrorActionPreference = 'Stop'

# Keep in sync with IMPORT_LIBS in CMakeLists.txt.
$libs = @(
    'advapi32', 'bcrypt', 'crypt32', 'd3d11', 'dxgi', 'gdi32', 'iphlpapi', 'kernel32',
    'mswsock', 'ncrypt', 'normaliz', 'ntdll', 'ole32', 'oleaut32', 'secur32', 'shell32',
    'synchronization', 'user32', 'version', 'ws2_32'
)

foreach ($arch in 'x64', 'arm64', 'x86') {
    $machine = @{ x64 = '8664'; arm64 = 'AA64'; x86 = '14C' }[$arch]
    $outDir = Join-Path $PSScriptRoot $arch
    New-Item -ItemType Directory -Force -Path $outDir | Out-Null

    foreach ($lib in $libs) {
        $headers = & dumpbin.exe /nologo /headers (Join-Path $SdkLibPath "$arch\$lib.lib")
        if ($LASTEXITCODE -ne 0) { throw "dumpbin failed for $arch\$lib.lib" }

        $dllNames = [System.Collections.Generic.HashSet[string]]::new()
        $exports = [System.Collections.Generic.SortedSet[string]]::new([StringComparer]::Ordinal)
        $stubs = [System.Collections.Generic.SortedSet[string]]::new([StringComparer]::Ordinal)
        $current = @{}

        # Each short import object in the dumpbin output looks like:
        #   Machine      : 8664 (x64)
        #   DLL name     : KERNEL32.dll
        #   Symbol name  : GetLastError
        #   Type         : code
        #   Name type    : name
        #   Hint         : 123        (or "Ordinal : 123" for imports by ordinal)
        #   Name         : GetLastError
        foreach ($line in $headers) {
            if ($line -match '^\s+Machine\s+:\s+(\S+)') {
                $current = @{ Machine = $Matches[1] }
            }
            elseif ($line -match '^\s+DLL name\s+:\s+(\S+)') { $current.Dll = $Matches[1] }
            elseif ($line -match '^\s+Symbol name\s+:\s+(\S+)') { $current.Symbol = $Matches[1] }
            elseif ($line -match '^\s+Type\s+:\s+(\S+)') { $current.Type = $Matches[1] }
            elseif ($line -match '^\s+Name type\s+:\s+(.+?)\s*$') { $current.NameType = $Matches[1] }
            elseif ($line -match '^\s+Ordinal\s+:\s+(\d+)') { $current.Ordinal = $Matches[1] }
            elseif ($line -match '^\s+Name\s+:\s+(\S+)') { $current.Name = $Matches[1] }

            if ($current.Symbol -and $current.Type -and $current.NameType -and ($current.Name -or $current.Ordinal)) {
                if ($current.Machine -ne $machine) {
                    # ARM64EC entries in ARM64X import libraries; not needed for plain ARM64.
                    $current = @{}
                    continue
                }

                [void]$dllNames.Add($current.Dll)

                if ($arch -eq 'x86') {
                    # x86 symbols are decorated (_cdecl, _stdcall@8, @fastcall@8, C++ names), but the DLL
                    # usually exports the undecorated name. lib.exe only produces such imports when an object
                    # file defines the decorated symbol for each .def entry, so x86 also gets a stub .asm.
                    [void]$stubs.Add($current.Symbol)

                    switch ($current.NameType) {
                        'ordinal' {
                            $base = $current.Symbol -replace '^(?:_(?<n>[^?@][^@]*)(?:@\d+)?|@(?<n>[^@]+)@\d+)$', '${n}'
                            $entry = "$base @$($current.Ordinal) NONAME"
                        }
                        'undecorate' { $entry = $current.Name }
                        'no prefix' {
                            if ($current.Symbol -cne "_$($current.Name)") {
                                throw "$arch\$lib.lib: unexpected 'no prefix' import '$($current.Symbol)' -> '$($current.Name)'"
                            }
                            $entry = $current.Name
                        }
                        'name' {
                            # The DLL exports the decorated name itself. entryname=internalname keeps it, and
                            # lib.exe adds the leading underscore back to the internal name.
                            if ($current.Symbol -cne $current.Name -or -not $current.Name.StartsWith('_')) {
                                throw "$arch\$lib.lib: unexpected 'name' import '$($current.Symbol)' -> '$($current.Name)'"
                            }
                            $entry = "$($current.Name)=$($current.Name.Substring(1))"
                        }
                        default { throw "$arch\$lib.lib: '$($current.Symbol)' has unsupported name type '$($current.NameType)'" }
                    }
                }
                elseif ($current.NameType -eq 'ordinal') {
                    $entry = "$($current.Symbol) @$($current.Ordinal) NONAME"
                }
                elseif ($current.NameType -eq 'undecorate') {
                    # C++ mangled symbols imported by their undecorated name; the DLL exports the
                    # undecorated name, which is also what P/Invoke binds to.
                    $entry = $current.Name
                }
                elseif ($current.Symbol -ceq $current.Name) {
                    $entry = $current.Symbol
                }
                else {
                    throw "$arch\$lib.lib: '$($current.Symbol)' is imported as '$($current.Name)', which a .def file can't express"
                }

                if ($current.Type -in 'data', 'const') {
                    # CONSTANT is obsolete in .def files; DATA is its replacement.
                    $entry += ' DATA'
                }
                elseif ($current.Type -ne 'code') {
                    throw "$arch\$lib.lib: '$($current.Symbol)' has unsupported import type '$($current.Type)'"
                }

                [void]$exports.Add($entry)
                $current = @{}
            }
        }

        if ($dllNames.Count -ne 1) {
            throw "$arch\$lib.lib imports from $($dllNames.Count) DLLs; expected exactly one"
        }

        $content = @("LIBRARY $(@($dllNames)[0])", 'EXPORTS') + ($exports | ForEach-Object { "        $_" })
        Set-Content -Path (Join-Path $outDir "$lib.def") -Value $content

        if ($stubs.Count -ne 0) {
            # Only the symbol names matter; lib.exe doesn't copy the stub code into the import library.
            $content = @('.386', '.model flat', '.code') + ($stubs | ForEach-Object { "PUBLIC $_", "$_`:" }) + @('END')
            Set-Content -Path (Join-Path $outDir "$lib.asm") -Value $content
        }
    }
}
