param(
    [string]$ToolsRoot = "C:\sog03-tools"
)
# Downloads the current EFS (policyman, IMS NV, modem config, data profiles) to a backup folder.
# Requires: EfsTools-0.14 + dotnet5 under $ToolsRoot, and Sony USB eng/diag mode.
$ErrorActionPreference = "Continue"
$dn = Join-Path $ToolsRoot "dotnet5\dotnet.exe"
$efsDir = Join-Path $ToolsRoot "EfsTools\EfsTools-0.14"
$efs = Join-Path $efsDir "EfsTools.dll"
$out = Join-Path $ToolsRoot "efs_backup_original"
New-Item -ItemType Directory -Force -Path $out | Out-Null

$ports = Get-PnpDevice -PresentOnly -Class Ports -ErrorAction SilentlyContinue | Select-Object Status,FriendlyName,InstanceId
$diagDev = $ports | Where-Object { $_.InstanceId -match "VID_05C6&PID_9110&MI_00" } | Select-Object -First 1
if (-not $diagDev) { $diagDev = $ports | Where-Object { $_.InstanceId -match "VID_05C6&PID_90F7&MI_01" } | Select-Object -First 1 }
if ($diagDev -and $diagDev.FriendlyName -match "(COM\d+)") {
    $comPort = $Matches[1]
    Write-Output "DETECTED_DIAG_PORT=$comPort ($($diagDev.FriendlyName))"
} else {
    Write-Output "ERROR: No Qualcomm diag port found. Enable eng/diag USB mode first (see module/enable-diag.sh)."
    exit 1
}

$cfg = Join-Path $efsDir "EfsTools.dll.config"
$xml = (Get-Content $cfg -Raw) -replace 'port="[^"]*"', "port=`"$comPort`""
Set-Content -Path $cfg -Value $xml -NoNewline

Set-Location $efsDir
$dirs = @(
    @("/policyman", "policyman"),
    @("/nv/item_files/ims", "ims"),
    @("/nv/item_files/mcfg", "mcfg"),
    @("/nv/item_files/modem/mmode", "mmode"),
    @("/nv/item_files/modem/lte/rrc", "lte_rrc"),
    @("/nv/item_files/modem/nas", "nas"),
    @("/Data_Profiles", "Data_Profiles"),
    @("/efsprofiles", "efsprofiles"),
    @("/ims", "ims_root")
)
foreach ($d in $dirs) {
    $dest = Join-Path $out $d[1]
    New-Item -ItemType Directory -Force -Path $dest | Out-Null
    Write-Output "=== downloadDirectory $($d[0]) ==="
    & $dn $efs downloadDirectory -i $d[0] -o $dest 2>&1
}
Write-Output "Backup saved to $out"
