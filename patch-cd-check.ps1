<#
.SYNOPSIS
    Applies the SimCopter Classics CD-check bypass for HDD-only play.

.DESCRIPTION
    Patches two sites in SimCopter.exe (EA Classics, MD5 6bc646d1...):
      1) Skip the "Please insert the SimCopter CD-ROM" dialog
      2) Default the CD-check success flag to 1 (HDD media fallback)

    Creates SimCopter.exe.bak on first run. Safe to re-run (idempotent if already patched).

.PARAMETER ExePath
    Full or relative path to the installed SimCopter.exe to patch.

.PARAMETER Force
    Apply even if MD5 is not the known Classics hash (patterns must still match).

.EXAMPLE
    .\patch-cd-check.ps1 -ExePath "C:\Program Files\Maxis\SimCopter\SimCopter.exe"

.EXAMPLE
    .\patch-cd-check.ps1 -ExePath ".\SimCopter.exe"
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string] $ExePath,

    [switch] $Force
)

$ErrorActionPreference = "Stop"

function Get-FileMd5([string] $Path) {
    return (Get-FileHash -LiteralPath $Path -Algorithm MD5).Hash.ToLowerInvariant()
}

# Resolve path relative to this script if needed
if (-not [System.IO.Path]::IsPathRooted($ExePath)) {
    $ExePath = Join-Path $PSScriptRoot $ExePath
}
$ExePath = [System.IO.Path]::GetFullPath($ExePath)

if (-not (Test-Path -LiteralPath $ExePath)) {
    throw "File not found: $ExePath"
}

$expectedUnpatched = "6bc646d182ab8625a0d2394112334005"
$expectedPatched   = "3faf31c70485b7f380ace63af1a8226d"

# File offsets (PE raw) for Classics SimCopter.exe
$patch1Offset = 0x34DAF
$patch1Find   = [byte[]](0x85, 0xC0, 0x0F, 0x85, 0xC4, 0x00, 0x00, 0x00)
$patch1Repl   = [byte[]](0xE9, 0xC7, 0x00, 0x00, 0x00, 0x90, 0x90, 0x90)

$patch2Offset = 0x35328
$patch2Find   = [byte[]](0xC7, 0x44, 0x24, 0x10, 0x00, 0x00, 0x00, 0x00)
$patch2Repl   = [byte[]](0xC7, 0x44, 0x24, 0x10, 0x01, 0x00, 0x00, 0x00)

function Test-BytesEqual([byte[]] $a, [byte[]] $b) {
    if ($a.Length -ne $b.Length) { return $false }
    for ($i = 0; $i -lt $a.Length; $i++) {
        if ($a[$i] -ne $b[$i]) { return $false }
    }
    return $true
}

Write-Host "Target: $ExePath"
$md5 = Get-FileMd5 $ExePath
Write-Host "MD5:    $md5"

if ($md5 -eq $expectedPatched) {
    Write-Host "Already patched (expected MD5). Nothing to do."
    exit 0
}

if ($md5 -ne $expectedUnpatched -and -not $Force) {
    Write-Warning @"
MD5 is not the known unpatched Classics executable.
  Expected: $expectedUnpatched
  Actual:   $md5
Re-run with -Force only if you have verified the find-patterns still match.
"@
    throw "Refusing to patch unknown binary (use -Force to override)."
}

$bytes = [System.IO.File]::ReadAllBytes($ExePath)

function Get-Slice([byte[]] $data, [int] $offset, [int] $len) {
    $slice = New-Object byte[] $len
    [Array]::Copy($data, $offset, $slice, 0, $len)
    return $slice
}

$cur1 = Get-Slice $bytes $patch1Offset $patch1Find.Length
$cur2 = Get-Slice $bytes $patch2Offset $patch2Find.Length

$p1Done = Test-BytesEqual $cur1 $patch1Repl
$p2Done = Test-BytesEqual $cur2 $patch2Repl
$p1Ready = (Test-BytesEqual $cur1 $patch1Find) -or $p1Done
$p2Ready = (Test-BytesEqual $cur2 $patch2Find) -or $p2Done

Write-Host ("Patch1 @ 0x{0:X}: {1}" -f $patch1Offset, (($cur1 | ForEach-Object { '{0:X2}' -f $_ }) -join ' '))
Write-Host ("Patch2 @ 0x{0:X}: {1}" -f $patch2Offset, (($cur2 | ForEach-Object { '{0:X2}' -f $_ }) -join ' '))

if (-not $p1Ready) {
    throw ("Patch1 pattern mismatch at 0x{0:X}. Wrong exe version?" -f $patch1Offset)
}
if (-not $p2Ready) {
    throw ("Patch2 pattern mismatch at 0x{0:X}. Wrong exe version?" -f $patch2Offset)
}

if ($p1Done -and $p2Done) {
    Write-Host "Both sites already contain patched bytes. Nothing to do."
    exit 0
}

$bakPath = $ExePath + ".bak"
if (-not (Test-Path -LiteralPath $bakPath)) {
    Copy-Item -LiteralPath $ExePath -Destination $bakPath
    Write-Host "Backup: $bakPath"
} else {
    Write-Host "Backup already exists: $bakPath"
}

if (-not $p1Done) {
    [Array]::Copy($patch1Repl, 0, $bytes, $patch1Offset, $patch1Repl.Length)
    Write-Host "Applied Patch1 (skip insert-CD dialog)"
}
if (-not $p2Done) {
    [Array]::Copy($patch2Repl, 0, $bytes, $patch2Offset, $patch2Repl.Length)
    Write-Host "Applied Patch2 (success flag default = 1)"
}

[System.IO.File]::WriteAllBytes($ExePath, $bytes)
$newMd5 = Get-FileMd5 $ExePath
Write-Host "Wrote:  $ExePath"
Write-Host "New MD5: $newMd5"

if ($newMd5 -eq $expectedPatched) {
    Write-Host "OK - matches known patched Classics hash."
} else {
    Write-Warning "Patched, but MD5 differs from recorded expected value ($expectedPatched). Verify in-game."
}

Write-Host ""
Write-Host "Next: merge CD media into the install folder (see README.md Part 2),"
Write-Host "then copy this exe onto the Win95 SimCopter directory."
