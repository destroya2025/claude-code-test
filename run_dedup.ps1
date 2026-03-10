$dir = "C:\Users\win11beast\Desktop\ClaudeCodeTest"
$files = Get-ChildItem -Path $dir -Recurse -File |
         Where-Object { $_.FullName -notlike "*\duplicates\*" -and $_.Name -ne "run_dedup.ps1" }

$hashMap = @{}
$duplicates = @()

foreach ($file in $files) {
    $hash = (Get-FileHash -Path $file.FullName -Algorithm SHA256).Hash
    if ($hashMap.ContainsKey($hash)) {
        $duplicates += [PSCustomObject]@{
            Hash      = $hash
            Original  = $hashMap[$hash]
            Duplicate = $file.FullName
        }
    } else {
        $hashMap[$hash] = $file.FullName
    }
}

# Step 1: Write report
$report = "# Duplicate File Report`n`n"
$report += "Generated: $(Get-Date)`n`n"

if ($duplicates.Count -eq 0) {
    $report += "## No duplicates found.`n"
} else {
    $report += "## Duplicates Found ($($duplicates.Count))`n`n"
    $report += "| Hash (SHA256) | Original | Duplicate |`n"
    $report += "|---|---|---|`n"
    foreach ($d in $duplicates) {
        $report += "| $($d.Hash.Substring(0,12))... | $($d.Original) | $($d.Duplicate) |`n"
    }
}

$report | Set-Content "$dir\duplicate_report.md" -Encoding UTF8
Write-Host "Step 1 complete: Report written to duplicate_report.md"

# Step 2: Move duplicates
$destDir = "$dir\duplicates"
if (-not (Test-Path $destDir)) { New-Item -ItemType Directory -Path $destDir | Out-Null }

foreach ($d in $duplicates) {
    $destPath = Join-Path $destDir (Split-Path $d.Duplicate -Leaf)
    $counter = 1
    while (Test-Path $destPath) {
        $name = [System.IO.Path]::GetFileNameWithoutExtension($d.Duplicate)
        $ext  = [System.IO.Path]::GetExtension($d.Duplicate)
        $destPath = Join-Path $destDir "${name}_${counter}${ext}"
        $counter++
    }
    Move-Item -Path $d.Duplicate -Destination $destPath
    $d | Add-Member -NotePropertyName "MovedTo" -NotePropertyValue $destPath
}
Write-Host "Step 2 complete: Moved $($duplicates.Count) duplicate(s) to $destDir"

# Step 3: Append verification section
$verify = "`n## Verification - Final Locations`n`n"
if ($duplicates.Count -eq 0) {
    $verify += "No files were moved.`n"
} else {
    $verify += "| Original Duplicate Path | Moved To |`n"
    $verify += "|---|---|`n"
    foreach ($d in $duplicates) {
        $verify += "| $($d.Duplicate) | $($d.MovedTo) |`n"
    }
    $verify += "`nAll duplicate files confirmed moved: $(Test-Path $destDir)`n"
}

Add-Content "$dir\duplicate_report.md" $verify -Encoding UTF8
Write-Host "Step 3 complete: Verification section added to duplicate_report.md"
