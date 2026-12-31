param(
    [string]$ToolsRoot = "C:\sog03-tools",
    [string]$InputFile = "",
    [int]$GlobalMbnIndex = 232
)
# Patches the EFS Qualcomm MCFG selection database (/nv/item_files/mcfg/mcfg_sel_db.xml)
# and regenerates its digest (/nv/item_files/mcfg/mcfg_sw_sel_db_dig).
#
# Why: the stock au/KDDI database has four carrier rules that match on the device
# static customid alone (13 = docomo, 7 = KDDI, 239 = KDDI_SA, 28 = SoftBank) and are
# evaluated first. A SOG03 always carries customid 7, so every non-Japanese SIM was
# routed to the KDDI Commercial MBN (au IMS config) instead of the ROW fallback.
# The stock ROW fallback also points to ROW_Commercial (index 8, GPS-only MBN with no
# IMS support), not to the global VoLTE MBN that is present in the SOG03 modem
# firmware (GLOBAL/Default_Global/VL/Global/mcfg_sw.mbn, carrier index 0xE8 = 232).
#
# This patch:
#   1. gates the four customid-only rules with Japanese IMSI PLMNs (all_of), so a
#      non-Japanese SIM falls through to the ROW fallback;
#   2. points the ROW fallback at the Default_Global/VL MBN (carrier index 232) with
#      volte="true" vowifi="true", giving any non-matched carrier a global VoLTE MBN;
#   3. repoints every other non-Japanese SelRecord (the stock foreign-carrier rules for
#      Vodafone, Telenor, DT, Orange, Verizon, ...) at the same Default_Global/VL MBN.
#      Those stock rules wrap IIN and PLMN conditions in "<any_of evaluate_all="true">",
#      which the modem evaluates as OR, so a shared IIN prefix matches the wrong carrier.
#      Real example on SOG03: an Airtel/Cirkle Bangladesh SIM (ICCID IIN 894700) matched
#      the Telenor Norway rule (iin_in 894700 OR imsi_3gpp_plmn_in 242-01) and loaded
#      Telenor_Norway_C (index 67), whose IMS payload does not work on a BD network.
#      Mapping every non-Japanese rule to the global MBN makes selection collision-proof:
#      whatever rule matches, a non-Japanese SIM always loads Default_Global/VL.
# Only the four Japanese rules (indices 13 = DCM, 7 = KDDI, 239 = KDDI_SA, 28 = SBM) are
# left untouched, and they are already gated to Japanese IMSI PLMNs by step 1.
#
# Input:  $ToolsRoot\efs_backup_original\mcfg\mcfg_sel_db.xml__81FF_0 (from backup-efs.ps1)
# Output: $ToolsRoot\efs_mcfg_stage\mcfg_sel_db.xml__81FF_0
#         $ToolsRoot\efs_mcfg_stage\mcfg_sw_sel_db_dig__E1FF_F
$ErrorActionPreference = "Stop"
if (-not $InputFile) { $InputFile = Join-Path $ToolsRoot "efs_backup_original\mcfg\mcfg_sel_db.xml__81FF_0" }
$stage = Join-Path $ToolsRoot "efs_mcfg_stage"

if (-not (Test-Path $InputFile)) {
    Write-Output "ERROR: stock mcfg_sel_db.xml dump not found at $InputFile"
    Write-Output "Run backup-efs.ps1 first (it downloads /nv/item_files/mcfg to efs_backup_original\mcfg)."
    exit 1
}

$blob = [IO.File]::ReadAllBytes($InputFile)
if ($blob.Length -lt 8 -or [Text.Encoding]::ASCII.GetString($blob, 0, 4) -ne "MCFG") {
    Write-Output "ERROR: $InputFile is not an MCFG container."
    exit 1
}
$rawLen = [BitConverter]::ToUInt32($blob, 4)
# layout: "MCFG" | u32 LE raw length | 2-byte zlib header (78 9C) | raw deflate | 4-byte Adler-32
if ($blob[8] -ne 0x78 -or ((($blob[8] * 256) + $blob[9]) % 31) -ne 0 -or ($blob[9] -band 0x20) -ne 0) { Write-Output "ERROR: unexpected zlib header in mcfg_sel_db.xml"; exit 1 }
$zlen = $blob.Length - 8 - 2 - 4
$zdata = New-Object byte[] $zlen
[Array]::Copy($blob, 10, $zdata, 0, $zlen)
$ms = New-Object System.IO.MemoryStream(,$zdata)
$zs = New-Object System.IO.Compression.DeflateStream($ms, [System.IO.Compression.CompressionMode]::Decompress)
$out = New-Object System.IO.MemoryStream
$zs.CopyTo($out)
$zs.Close()
$raw = $out.ToArray()
if ($raw.Length -ne $rawLen) { Write-Output ("WARN: uncompressed length " + $raw.Length + " != header " + $rawLen) }

$xml = [Text.Encoding]::UTF8.GetString($raw)

$jpLists = @{
    "13"  = "440-10"
    "7"   = "440-50 440-51 440-52 440-53 440-54 440-55 440-56 440-70 440-71 440-72 440-73 440-74 440-75 440-76 440-77 440-78 440-79 440-88 440-89 440-07 440-08 441-70"
    "239" = "440-50 440-51 440-52 440-53 440-54 440-55 440-56 440-70 440-71 440-72 440-73 440-74 440-75 440-76 440-77 440-78 440-79 440-88 440-89 440-07 440-08 441-70"
    "28"  = "440-15 440-16 440-17 440-18 440-19 440-20 440-21 440-99"
}

$rulePattern = '(?s)<any_of evaluate_all="true">\s*<tristate_reset_all return="false" />\s*<customid_in not_present="false" store_in="customid">(\d+)</customid_in>\s*</any_of>'
$ruleMatches = [regex]::Matches($xml, $rulePattern)
$gated = 0
foreach ($m in $ruleMatches) {
    $id = $m.Groups[1].Value
    if (-not $jpLists.ContainsKey($id)) { continue }
    $replacement = "<all_of>`n      <tristate_reset_all return=`"true`" />`n      <customid_in not_present=`"false`" store_in=`"customid`">$id</customid_in>`n      <imsi_3gpp_plmn_in not_present=`"false`" store_in=`"3gpp_imsi`">$($jpLists[$id])</imsi_3gpp_plmn_in>`n    </all_of>"
    $xml = $xml.Replace($m.Value, $replacement)
    $gated++
}
if ($gated -ne 4) {
    Write-Output "ERROR: expected 4 customid-only rules to gate, found $gated. Database layout differs; aborting."
    exit 1
}

$rowPattern = '<SelRecord carrier_name="ROW" iin="iin" imsi_3gpp="3gpp_imsi" mcfg_carrier_index="\d+"[^>]*/>'
$rowMatches = [regex]::Matches($xml, $rowPattern)
if ($rowMatches.Count -ne 1) {
    Write-Output "ERROR: expected exactly one ROW fallback SelRecord, found $($rowMatches.Count). Aborting."
    exit 1
}
$newRow = '<SelRecord carrier_name="ROW" iin="iin" imsi_3gpp="3gpp_imsi" mcfg_carrier_index="' + $GlobalMbnIndex + '" volte="true" vowifi="true" />'
$xml = $xml.Replace($rowMatches[0].Value, $newRow)

# Step 3: repoint every non-Japanese SelRecord at the same global MBN so that an
# IIN/PLMN rule collision can never load another country's MBN (see header notes).
$jpIndexes = @("13", "7", "239", "28")
if ($jpIndexes -contains [string]$GlobalMbnIndex) {
    Write-Output "ERROR: GlobalMbnIndex $GlobalMbnIndex collides with a Japanese carrier index. Aborting."
    exit 1
}
$selPattern = '<SelRecord\s+([^>]*?)/>'
$selMatches = [regex]::Matches($xml, $selPattern)
$seen = @{}
$rewritten = 0
$jpKept = 0
foreach ($m in $selMatches) {
    $old = $m.Value
    if ($seen.ContainsKey($old)) { continue }
    $seen[$old] = $true
    $attrText = $m.Groups[1].Value.Trim()
    $idxMatch = [regex]::Match($attrText, 'mcfg_carrier_index="(\d+)"')
    if (-not $idxMatch.Success) {
        Write-Output "ERROR: SelRecord without mcfg_carrier_index: $old"
        exit 1
    }
    $idx = $idxMatch.Groups[1].Value
    $occurrences = ([regex]::Matches($xml, [regex]::Escape($old))).Count
    if ($jpIndexes -contains $idx) { $jpKept += $occurrences; continue }
    $newAttr = [regex]::Replace($attrText, 'mcfg_carrier_index="\d+"', ('mcfg_carrier_index="' + $GlobalMbnIndex + '"'))
    if ($newAttr -match 'volte="[^"]*"') { $newAttr = [regex]::Replace($newAttr, 'volte="[^"]*"', 'volte="true"') } else { $newAttr = $newAttr + ' volte="true"' }
    if ($newAttr -match 'vowifi="[^"]*"') { $newAttr = [regex]::Replace($newAttr, 'vowifi="[^"]*"', 'vowifi="true"') } else { $newAttr = $newAttr + ' vowifi="true"' }
    $newRec = '<SelRecord ' + $newAttr + ' />'
    $xml = $xml.Replace($old, $newRec)
    $rewritten += $occurrences
}
if ($jpKept -ne 4) {
    Write-Output "ERROR: expected to keep 4 Japanese SelRecords, kept $jpKept. Aborting."
    exit 1
}
if ($rewritten -lt 90) {
    Write-Output "ERROR: only $rewritten non-Japanese SelRecords rewritten. Aborting."
    exit 1
}
$finalCheck = [regex]::Matches($xml, $selPattern)
$bad = 0
foreach ($m in $finalCheck) {
    $idxMatch = [regex]::Match($m.Groups[1].Value, 'mcfg_carrier_index="(\d+)"')
    $idx = $idxMatch.Groups[1].Value
    if ($jpIndexes -contains $idx) { continue }
    if ($idx -ne [string]$GlobalMbnIndex -or $m.Value -notmatch 'volte="true"' -or $m.Value -notmatch 'vowifi="true"') { $bad++ }
}
if ($bad -ne 0) {
    Write-Output "ERROR: $bad SelRecords still not pointed at index $GlobalMbnIndex with volte/vowifi. Aborting."
    exit 1
}
Write-Output ("SelRecords: jp_kept=$jpKept global=$rewritten")

# Re-encode XML as UTF-8 (no BOM), zlib level 6 (0x78 0x9C header + raw deflate + Adler-32)
$rawOut = [Text.Encoding]::UTF8.GetBytes($xml)
$comp = New-Object System.IO.MemoryStream
$deflate = New-Object System.IO.Compression.DeflateStream($comp, [System.IO.Compression.CompressionLevel]::Optimal, $true)
$deflate.Write($rawOut, 0, $rawOut.Length)
$deflate.Close()
$df = $comp.ToArray()

$a = 1; $b = 0
foreach ($x in $rawOut) { $a = ($a + $x) % 65521; $b = ($b + $a) % 65521 }
$adler = [uint32](([uint64]$b * 65536) + [uint64]$a)

$final = New-Object System.Collections.Generic.List[byte]
$final.AddRange([byte[]](0x4D, 0x43, 0x46, 0x47))            # "MCFG"
$final.AddRange([BitConverter]::GetBytes([uint32]$rawOut.Length))
$final.AddRange([byte[]](0x78, 0x9C))
$final.AddRange($df)
$final.Add([byte](($adler -shr 24) -band 0xFF))
$final.Add([byte](($adler -shr 16) -band 0xFF))
$final.Add([byte](($adler -shr 8) -band 0xFF))
$final.Add([byte]($adler -band 0xFF))
$finalBytes = $final.ToArray()

$sha = [Security.Cryptography.SHA256]::Create()
$dig = $sha.ComputeHash($finalBytes)

New-Item -ItemType Directory -Force -Path $stage | Out-Null
[IO.File]::WriteAllBytes((Join-Path $stage "mcfg_sel_db.xml__81FF_0"), $finalBytes)
[IO.File]::WriteAllBytes((Join-Path $stage "mcfg_sw_sel_db_dig__E1FF_F"), $dig)
Write-Output ("Patched mcfg_sel_db.xml: xml=" + $rawOut.Length + " b, blob=" + $finalBytes.Length + " b")
Write-Output ("mcfg_sw_sel_db_dig = " + (($dig | ForEach-Object { $_.ToString("x2") }) -join ""))
Write-Output "Stage ready in $stage"
exit 0
