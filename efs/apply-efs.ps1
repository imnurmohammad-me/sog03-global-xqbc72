param(
    [string]$ToolsRoot = "C:\sog03-tools",
    [switch]$SkipMbnNv
)
# Applies the Global Unlocked policyman + global XQ-BC72 MBN NV payload to the EFS over Qualcomm diag.
# Prerequisites:
#   1. Run backup-efs.ps1 first so you can restore with restore-efs-original.ps1.
#   2. Place the global XQ-BC72 firmware mcfg_sw.mbn extraction in $ToolsRoot\mbns\global_extracted
#      (EfsTools extractMbn), providing Data_Profiles, efsprofiles, ims, nv subfolders.
#   3. Enable Sony eng/diag USB mode (module/enable-diag.sh).
$ErrorActionPreference = "Continue"
$dn = Join-Path $ToolsRoot "dotnet5\dotnet.exe"
$efsDir = Join-Path $ToolsRoot "EfsTools\EfsTools-0.14"
$efs = Join-Path $efsDir "EfsTools.dll"
$gDir = Join-Path $ToolsRoot "mbns\global_extracted"
$policySrc = Join-Path $PSScriptRoot "efs_unlock_payload\policyman"
$stage = Join-Path $ToolsRoot "efs_unlock_payload"

$ports = Get-PnpDevice -PresentOnly -Class Ports -ErrorAction SilentlyContinue | Select-Object Status,FriendlyName,InstanceId
$diagDev = $ports | Where-Object { $_.InstanceId -match "VID_05C6&PID_9110&MI_00" } | Select-Object -First 1
if (-not $diagDev) { $diagDev = $ports | Where-Object { $_.InstanceId -match "VID_05C6&PID_90F7&MI_01" } | Select-Object -First 1 }
if ($diagDev -and $diagDev.FriendlyName -match "(COM\d+)") {
    $comPort = $Matches[1]
    Write-Output "DETECTED_DIAG_PORT=$comPort ($($diagDev.FriendlyName))"
} else {
    Write-Output "ERROR: No Qualcomm diag port found."
    exit 1
}
$cfg = Join-Path $efsDir "EfsTools.dll.config"
$xml = (Get-Content $cfg -Raw) -replace 'port="[^"]*"', "port=`"$comPort`""
Set-Content -Path $cfg -Value $xml -NoNewline

if (Test-Path $stage) { Remove-Item $stage -Recurse -Force }
New-Item -ItemType Directory -Force -Path (Join-Path $stage "policyman") | Out-Null

# 1. Stage global MBN EFS files (from your own extracted global firmware)
if (-not $SkipMbnNv) {
    foreach ($sub in @("Data_Profiles","efsprofiles","ims","nv")) {
        $src = Join-Path $gDir $sub
        if (Test-Path $src) { Copy-Item -Path $src -Destination $stage -Recurse -Force }
    }
}

# 2. Stage the policyman XMLs with the 81FF mode suffix so permissions match stock policy files
foreach ($f in @("band_set_01.xml","carrier_policy.xml","lte_feature_ca_mcc_01.xml","lte_feature_ca_plmn_01.xml")) {
    Copy-Item (Join-Path $policySrc $f) (Join-Path $stage "policyman\${f}__81FF_0") -Force
}

Set-Location $efsDir
if (-not $SkipMbnNv) {
    Write-Output "=== UPLOADING GLOBAL MBN EFS ==="
    & $dn $efs uploadDirectory -i (Join-Path $stage "Data_Profiles") -o /Data_Profiles 2>&1
    & $dn $efs uploadDirectory -i (Join-Path $stage "efsprofiles") -o /efsprofiles 2>&1
    & $dn $efs uploadDirectory -i (Join-Path $stage "ims") -o /ims 2>&1
    & $dn $efs uploadDirectory -i (Join-Path $stage "nv") -o /nv 2>&1
}

Write-Output "=== WRITING UNLOCKED POLICYMAN XMLS (81FF) ==="
foreach ($f in @("band_set_01.xml","carrier_policy.xml","lte_feature_ca_mcc_01.xml","lte_feature_ca_plmn_01.xml")) {
    & $dn $efs deleteFile -p "/policyman/$f" 2>&1 | Out-Null
}
& $dn $efs uploadDirectory -i (Join-Path $stage "policyman") -o /policyman 2>&1

Write-Output "=== CLEARING STALE PERSISTED_ITEMS ==="
foreach ($item in @("limited_bands","rat_mask","rat_order","ue_mode","call_mode","svc_mode","current_mcc","current_mcc_Subscription01","device_config","freq_list","lpm_start_time")) {
    & $dn $efs deleteFile -p "/policyman/persisted_items/$item" 2>&1
}

Write-Output "=== VERIFY listDirectory /policyman -r ==="
& $dn $efs listDirectory -p /policyman -r 2>&1
Write-Output "Apply complete. Reboot the phone to reload the modem policyman."
