#Requires -Version 5.1
<#
.SYNOPSIS
    Setzt Dateidaten von c't-Heft-PDFs aus ct-zeitschriften-daten.csv und startet den Split.

.DESCRIPTION
    Liest Erscheinungsdaten aus der CSV, setzt LastWriteTime und CreationTime der
    passenden ctYYYY-NN-PDFs und ruft danach split_ct_articles.py auf den Ordner auf
    (ohne --publication-date). Fehlt die CSV, bleiben die Dateidaten unverändert.
#>
[CmdletBinding(PositionalBinding = $false)]
param(
    [string]$PdfDir = (Get-Location).Path,
    [string]$CsvPath,
    [string]$SplitScript,
    [string]$Output,
    [switch]$Apply,
    [string]$Python = "python",
    [switch]$IncludeProceed,
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$Remaining = @()
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# Windows PowerShell 5.1 treats --apply as a leftover string, not -Apply.
foreach ($arg in $Remaining) {
    switch -Regex ($arg) {
        '^--apply$' { $Apply = $true }
        '^--dry-run$' { $Apply = $false }
        '^--include-proceed$' { $IncludeProceed = $true }
        default {
            throw "Unbekanntes Argument: $arg. Ordner: -PdfDir Pfad. Modus: -Apply oder --apply."
        }
    }
}

$scriptRoot = $PSScriptRoot
if (-not $CsvPath) {
    $csvBesideScript = Join-Path $scriptRoot "ct-zeitschriften-daten.csv"
    $csvInPdfDir = Join-Path $PdfDir "ct-zeitschriften-daten.csv"
    if (Test-Path -LiteralPath $csvBesideScript) {
        $CsvPath = $csvBesideScript
    }
    else {
        $CsvPath = $csvInPdfDir
    }
}
if (-not $SplitScript) {
    $SplitScript = Join-Path $scriptRoot "split_ct_articles.py"
}
if (-not $Output) {
    $Output = Join-Path $PdfDir "artikel"
}

$PdfDir = (Resolve-Path -LiteralPath $PdfDir).Path
if (-not (Test-Path -LiteralPath $SplitScript)) {
    throw "Split-Skript nicht gefunden: $SplitScript"
}

$issueNameRe = [regex]'(?i)ct\s*[-_]?(\d{4})\s*[-_]?(\d{1,2})'
$skipNameRe = [regex]'(?i)to-proceed'

function Get-IssueKeyFromName {
    param([string]$FileName)
    $match = $issueNameRe.Match($FileName)
    if (-not $match.Success) {
        return $null
    }
    $year = $match.Groups[1].Value
    $issue = $match.Groups[2].Value.PadLeft(2, "0")
    return "$year|$issue"
}

function Import-PublicationDates {
    param([string]$Path)
    $map = @{}
    $rows = Import-Csv -LiteralPath $Path -Delimiter ";" -Encoding UTF8
    foreach ($row in $rows) {
        $ausgabe = [string]$row.ausgabe
        $datum = [string]$row.datum
        if ($ausgabe -notmatch '^\d{1,2}$') {
            continue
        }
        if ($datum -eq "FEHLT" -or $datum -notmatch '^\d{4}-\d{2}-\d{2}$') {
            continue
        }
        $year = [string]$row.jahr
        $key = "$year|$($ausgabe.PadLeft(2, '0'))"
        $map[$key] = $datum
    }
    return $map
}

$dateMap = $null
if (Test-Path -LiteralPath $CsvPath) {
    Write-Host "CSV: $CsvPath"
    $dateMap = Import-PublicationDates -Path $CsvPath
}
else {
    Write-Warning "CSV nicht gefunden ($CsvPath). Dateidaten bleiben unverändert."
}

$pdfs = @(Get-ChildItem -LiteralPath $PdfDir -File -Filter "*.pdf")
$stamped = 0
$unchanged = 0
foreach ($pdf in $pdfs) {
    if (-not $IncludeProceed -and $skipNameRe.IsMatch($pdf.Name)) {
        Write-Host "Übersprungen (to-proceed): $($pdf.Name)"
        $unchanged++
        continue
    }
    $key = Get-IssueKeyFromName -FileName $pdf.Name
    $iso = $null
    if ($key -and $null -ne $dateMap -and $dateMap.ContainsKey($key)) {
        $iso = $dateMap[$key]
    }
    if (-not $iso) {
        Write-Host "Kein CSV-Datum: $($pdf.Name) — Dateidatum bleibt $($pdf.LastWriteTime.ToString('yyyy-MM-dd'))"
        $unchanged++
        continue
    }
    $stamp = Get-Date -Year ([int]$iso.Substring(0, 4)) -Month ([int]$iso.Substring(5, 2)) -Day ([int]$iso.Substring(8, 2)) -Hour 0 -Minute 0 -Second 0
    if ($Apply) {
        $item = Get-Item -LiteralPath $pdf.FullName
        $item.CreationTime = $stamp
        $item.LastWriteTime = $stamp
        Write-Host "Dateidatum gesetzt: $($pdf.Name) → $iso"
    }
    else {
        Write-Host "Würde Dateidatum setzen: $($pdf.Name) → $iso"
    }
    $stamped++
}

$mode = "--dry-run"
if ($Apply) {
    $mode = "--apply"
}

$pythonArgs = @(
    $SplitScript,
    "--input", $PdfDir,
    "--output", $Output,
    $mode
)
if ($IncludeProceed) {
    $pythonArgs += "--include-proceed"
}

Write-Host ""
Write-Host "Split: $Python $($pythonArgs -join ' ')"
& $Python @pythonArgs
$splitExit = $LASTEXITCODE

Write-Host ""
Write-Host "Dateidatum geplant/gesetzt: $stamped"
Write-Host "Ohne CSV-Treffer / übersprungen: $unchanged"
if ($splitExit -ne 0) {
    exit $splitExit
}
