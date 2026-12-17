$ErrorActionPreference = 'Stop'
$hashes = @{}
$records = 0
$historicalMatches = 0
$currentDrift = 0
$drift = 0
$root = Split-Path $PSScriptRoot
foreach ($folder in @('开场动画','前端升级')) {
    $manifest = Get-Content -Raw -Encoding UTF8 -LiteralPath (Join-Path $root "$folder/质检/boundary-before.json") | ConvertFrom-Json
    foreach ($key in @('hash_locked_files','basemaps','world_basemaps_sha256','reference_sha256')) {
        if ($null -eq $manifest.$key) { continue }
        foreach ($entry in $manifest.$key.PSObject.Properties) {
            $records++
            $name = $entry.Name
            $expected = if ($entry.Value -is [string]) { $entry.Value } else { $entry.Value.sha256 }
            $path = Join-Path $root $name
            if (!$hashes.ContainsKey($name)) {
                $hashes[$name] = if (Test-Path -LiteralPath $path -PathType Leaf) { (Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash } else { 'MISSING' }
            }
            if ($key -eq 'hash_locked_files' -and $hashes[$name] -ne $expected) { $currentDrift++ }
            if ($hashes[$name] -ne $expected) {
                $drift++
                # W1 and UI appended top-level sections after the frontend snapshot.
                # Hash the old byte prefix in memory. Never write to the protected manifest.
                if ($name -eq 'assets/ui/atlas_manifest.json' -and $key -eq 'reference_sha256') {
                    $text = [IO.File]::ReadAllText($path)
                    $break = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
                    $cut = $text.IndexOf(',' + $break + '  "world_prompts":')
                    if ($cut -gt 0) {
                        $prefix = $text.Substring(0,$cut) + $break + $text.Substring($text.LastIndexOf('}'))
                        $alg = [Security.Cryptography.SHA256]::Create()
                        try { $sum = [BitConverter]::ToString($alg.ComputeHash([Text.Encoding]::UTF8.GetBytes($prefix))).Replace('-','') }
                        finally { $alg.Dispose() }
                        if ($sum -eq $expected) { $historicalMatches++ }
                        Write-Output "W1 pre-extension SHA256=$sum"
                    }
                }
                Write-Output "$folder $key $name $expected $($hashes[$name])"
            }
        }
    }
}
Write-Output "SHA256 records=$records unique=$($hashes.Count) drift=$drift"
Write-Output "Opening lock drift=$currentDrift historical_matches=$historicalMatches unexplained=$($drift-$historicalMatches)"
if ($drift) { exit 1 }
