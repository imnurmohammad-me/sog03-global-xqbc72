# SOG03 Global XQ-BC72: KernelSU module + EFS payload for Sony Xperia 1 III (SOG03)

Convert a Japanese carrier **Xperia 1 III (SOG03 / pdx215, docomo)** into a **Global XQ-BC72** style device, with VoLTE, 5G, full-band radio policy, camera shutter silence and SD888 thermal tuning.

> **AVB-safe / systemless.** Everything on the Android side runs through KernelSU `resetprop` and settings; nothing touches `system`/`vendor` partitions. Bootloader stays locked.

Author: **windydaz3**

---

## What this repo contains

| Path | Purpose |
|---|---|
| `module/` | KernelSU module `sog03-global-xqbc72` (props, service.sh, helper scripts) |
| `efs/efs_unlock_payload/policyman/` | Global-unlocked Qualcomm policyman XMLs (all hardware bands, VoLTE on, CA unlocked) |
| `efs/apply-efs.ps1` | Pushes the policyman XMLs + your extracted global MBN NV payload to EFS over Qualcomm diag (COM port) |
| `efs/backup-efs.ps1` | Backs up the current EFS (policyman, IMS NV, mcfg, mmode, data profiles) before any change |
| `efs/restore-efs-original.ps1` | Restores the backup |
| `efs/efs-sync.ps1` | Sends `EFS2_DIAG_SYNC_NO_WAIT` so the modem flushes EFS RAM to `modemst1/modemst2` |

Firmware-derived NV binaries are **not** redistributed here. `apply-efs.ps1` reads them from a folder you create yourself by extracting the modem config (`mcfg_sw.mbn`) from your own global XQ-BC72 firmware with EfsTools `extractMbn`.

---

## Features

### Android side (module)
- **Global XQ-BC72 identity** (systemless `resetprop`): brand/model/device/`ro.semc.product.model`/`ro.odm.build.SomcCntrl.*` → `XQ-BC72`, `pdx215`, `GLOBAL-A2`, `ro.tel.variant=global`, Google client IDs → `android-sony`. `ro.build.fingerprint` is preserved for Play Integrity / banking apps.
- **Camera shutter silence** (Japanese forced shutter off).
- **VoLTE / VoWiFi / VoNR / 5G SA+NSA** radio props (`persist.dbg.*`, `persist.vendor.radio.*`, `rat_on=combine`, full-band, 5G mode prefs, `vdp_on_ims_cap`).
- **Optional 120Hz lock** (see below).
- **5GHz Wi-Fi hotspot country unlock** (`US` force-country-code).
- **SD888 thermal tame**: caps Cortex-X1 (cpu7) at 2.496 GHz by default; `perf-max.sh max` restores 2.84 GHz, `perf-max.sh cool` re-applies the cap.
- **RAM tuning**: swappiness 60, vfs_cache_pressure 70.
- **Helper scripts** in the module folder:
  - `120hz-on.sh` / `120hz-off.sh` (optional fixed 120Hz lock)
  - `4k-on.sh` / `4k-off.sh` (4K display mode 1644×3840 @ 630dpi)
  - `bypass-charge.sh on|off|status` (battery bypass while plugged in)
  - `enable-diag.sh on|off` (Sony eng_mode,adb USB composition for EFS work)
  - `perf-max.sh max|cool`
  - `restore-debloat.sh` (re-enables debloated Sony packages)

### EFS side (policyman)
The stock docomo `carrier_policy.xml` has **no `<volte enabled="true"/>`** (voice domain falls back to CS_ONLY, so calls drop to 2G/3G) and restricts non-Japan MCCs to `G W L` without 5G, plus narrow band lists and MCC/PLMN CA whitelists.

The payload replaces:
- `/policyman/carrier_policy.xml` → Global Unlocked policy: `G W L 5G` everywhere, `svc_mode FULL`, `call_mode NORMAL`, `volte enabled="true"`.
- `/policyman/band_set_01.xml` → all `base="hardware"` bands for GW / LTE / NR5G SA / NR5G NSA.
- `/policyman/lte_feature_ca_mcc_01.xml` + `lte_feature_ca_plmn_01.xml` → disabled so native 2CA/3CA/4CA works.
- Clears `/policyman/persisted_items/*` so the modem recomputes policy on next boot.
- With the extracted global MBN: `mcfg_autoselect_by_uim=0`, global IMS NV items (`/nv/item_files/ims/*`), mmode domain prefs, data profiles.

---

## Install (Android module)

1. You need root via **DFRoot (Fracture)** + **Shizuku** + **KernelSU** (LKM late-load). Bootloader stays locked.
2. Copy the contents of `module/` to `/data/adb/modules/sog03-global-xqbc72/` (as root), then:
   ```sh
   chmod 755 /data/adb/modules/sog03-global-xqbc72/*.sh
   chcon -R u:object_r:ksu_file:s0 /data/adb/modules/sog03-global-xqbc72
   ```
3. Reboot, run DFRoot/Fracture to late-load KernelSU. `service.sh` auto-applies the props and settings.

### Optional 120Hz lock (off by default)

By default the module leaves the stock adaptive refresh rate alone. To force a fixed 120Hz:

```sh
su -c sh /data/adb/modules/sog03-global-xqbc72/120hz-on.sh
```

To return to stock adaptive refresh rate:

```sh
su -c sh /data/adb/modules/sog03-global-xqbc72/120hz-off.sh
```

The choice is stored in `/data/adb/modules/sog03-global-xqbc72/120hz_lock` and re-applied by `service.sh` on every boot/late-load.

---

## EFS / policyman install (Windows PC)

1. Enable Sony USB diag mode on the phone (`su -c sh .../enable-diag.sh`). The phone enumerates as Qualcomm `05C6:9110` (or `05C6:90F7` on newer layouts) with a COM port.
2. **Back up first**: `.\backup-efs.ps1 -ToolsRoot C:\sog03-tools`
3. Extract your global XQ-BC72 `mcfg_sw.mbn` to `C:\sog03-tools\mbns\global_extracted` with EfsTools `extractMbn`.
4. Apply: `.\apply-efs.ps1 -ToolsRoot C:\sog03-tools`
5. Reboot the phone so the modem reloads policyman. If VoLTE still does not register, set `ims_operation_mode` to `02` (done by the global MBN NV payload) and reboot again.
6. To revert: `.\restore-efs-original.ps1 -ToolsRoot C:\sog03-tools`, then reboot.

Tools expected under `C:\sog03-tools`:
```
dotnet5\dotnet.exe
EfsTools\EfsTools-0.14\EfsTools.dll
mbns\global_extracted\{Data_Profiles,efsprofiles,ims,nv}
```
EfsTools 0.14 is by JohnBel (https://github.com/JohnBel/EfsTools).

---

## Notes & caveats

- This is for the **SOG03 (pdx215, Xperia 1 III)**. Do not run the module on other models; the EFS scripts are model-specific by payload.
- Bootloader unlock is **not possible** on JP carrier units (verified: `ROOTING_ALLOWED=0`, signed TA without RCK). Root is temporary per boot via DFRoot (Fracture); the KernelSU module only re-applies after each late-load.
- Always keep the `efs_backup_original` folder and the full partition backup (`modemst1/2`, `fsg`, `fsc`) before changing EFS.
- Changing region identity may affect carrier-specific features (e.g., FeliCa/Osaifu-Keitai, docomo services). Use at your own risk.
- Do not redistribute firmware-derived NV binaries; the script expects you to extract them from your own device/firmware.

## Credits / prior art

- EfsTools by JohnBel
- KernelSU, DFRoot/Fracture, Shizuku by their respective authors
- Policyman config XMLs are custom global-unlocked configs written for this project.

No warranty. Use at your own risk.
