# Runs the E1/E2 experiments on Windows: both policies at four auxiliary index
# sizes. Every final index is checked against a naive reference index.
#
#   powershell -ExecutionPolicy Bypass -File scripts\run_experiments.ps1 [-Corpus file] [-Results dir]
param(
    [string]$Corpus = 'data\corpus_50k.txt',
    [string]$Results = 'results'
)
$ErrorActionPreference = 'Stop'
Push-Location (Split-Path -Parent $PSScriptRoot)
$work = Join-Path ([IO.Path]::GetTempPath()) ('logmerge-' + [guid]::NewGuid().ToString('N'))

try {
    $bin = if (Test-Path 'build\Release') { 'build\Release' } else { 'build' }
    foreach ($tool in 'build_dynamic', 'verify', 'gen_corpus') {
        if (-not (Test-Path "$bin\$tool.exe")) { throw "Missing $bin\$tool.exe - build the project first." }
    }
    if (-not (Test-Path -LiteralPath $Corpus)) {
        & "$bin\gen_corpus.exe" $Corpus 50000
        if ($LASTEXITCODE -ne 0) { throw 'Corpus generation failed.' }
    }
    foreach ($dir in $work, "$Results\traces", "$Results\logs") {
        New-Item -ItemType Directory -Force -Path $dir | Out-Null
    }

    $rows = foreach ($mode in 'aux', 'log') {
        foreach ($n in 50000, 100000, 200000, 400000) {
            $label = "${mode}_$n"
            Write-Host "running $label"

            $lines = & "$bin\build_dynamic.exe" $mode $Corpus "$work\dyn" $n "$work\final" --trace "$Results\traces\trace_$label.csv"
            if ($LASTEXITCODE -ne 0) { throw "Indexing failed: $label" }
            $lines | Set-Content -LiteralPath "$Results\logs\build_$label.txt" -Encoding ASCII

            $check = & "$bin\verify.exe" $Corpus "$work\final"
            if ($LASTEXITCODE -ne 0) { throw "Verification failed: $label ($check)" }
            $check | Set-Content -LiteralPath "$Results\logs\verify_$label.txt" -Encoding ASCII
            Write-Host $check

            # "name   value" pairs; postings_* carry a second "(incl. finalize N)" value
            $m = @{}
            foreach ($line in $lines) {
                if ($line -match '^(\w+).*?\s{2,}(\S+)(?:\s+\(incl\. finalize (\d+)\))?$') {
                    $m[$Matches[1]] = $Matches[2]
                    if ($Matches[3]) { $m[$Matches[1] + '_final'] = $Matches[3] }
                }
            }
            ($mode, $n, $m.flushes, $m.merges, $m.max_disk_indexes, $m.postings_written,
                $m.postings_written_final, $m.write_amplification, $m.seconds) -join ','
        }
    }
    $header = 'mode,n,flushes,merges,max_disk_indexes,postings_written,postings_written_with_finalize,write_amplification,seconds'
    @($header) + $rows | Set-Content -LiteralPath "$Results\dynamic.csv" -Encoding ASCII
    Import-Csv -LiteralPath "$Results\dynamic.csv" | Format-Table -AutoSize
}
finally {
    if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work -Recurse -Force }
    Pop-Location
}
