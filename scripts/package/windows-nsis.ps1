# Package a staged Windows SDK release as an unsigned NSIS installer.
param(
    [Parameter(Mandatory = $true)][string]$ReleaseDir,
    [string]$ArtifactLabel = ""
)
$ErrorActionPreference = "Stop"
$Root = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$ReleaseDir = (Resolve-Path $ReleaseDir).Path
$Tree = Join-Path $ReleaseDir "tree"
$Artifacts = Join-Path $ReleaseDir "artifacts"
$Version = (Get-Content (Join-Path $Root "VERSION") -Raw).Trim()
$BuildVersion = $Version
if ($env:AVELRA_BUILD_ID) {
    $BuildVersion = (python scripts/release/version.py --base $Version --build-id $env:AVELRA_BUILD_ID --kind nsis).Trim()
    if ($LASTEXITCODE -ne 0) { throw "build version generation failed" }
    $CanonicalVersion = (python scripts/release/version.py --base $Version --build-id $env:AVELRA_BUILD_ID --kind display).Trim()
    if ($LASTEXITCODE -ne 0) { throw "canonical version generation failed" }
} else {
    $CanonicalVersion = $Version
}
if (-not $ArtifactLabel) { $ArtifactLabel = $Version }
$Output = Join-Path $Artifacts "avelra-$ArtifactLabel-windows-x64-setup.exe"
$Nsi = Join-Path $env:TEMP "avelra-$ArtifactLabel.nsi"

if (-not (Test-Path (Join-Path $Tree "bin/avelra.exe"))) {
    throw "release tree is missing bin/avelra.exe: $Tree"
}
if (-not (Get-Command makensis -ErrorAction SilentlyContinue)) {
    throw "makensis is required (choco install nsis)"
}
New-Item -ItemType Directory -Force -Path $Artifacts | Out-Null
$TreeForNsis = $Tree.Replace('/', '\')
$PrereqScript = (Join-Path $PSScriptRoot "windows-prereq.ps1").Replace('/', '\')

$Script = @"
!include "MUI2.nsh"
Name "Avelra"
OutFile "$($Output.Replace('/', '\'))"
InstallDir "`$LOCALAPPDATA\Avelra"
RequestExecutionLevel user
SetCompressor /SOLID lzma

!define MUI_ABORTWARNING
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

Section "Prerequisites" SecPrereq
  SetOutPath "`$TEMP"
  File /oname=avelra-prereq.ps1 "$PrereqScript"
  nsExec::ExecToStack 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File "`$TEMP\avelra-prereq.ps1" -Mode Check'
  Pop `$0
  StrCmp `$0 "0" prereq_done
  IfSilent prereq_silent_missing
  MessageBox MB_YESNO|MB_ICONQUESTION "Avelra requires WebView2 Evergreen and the Microsoft Visual C++ 2015-2022 x64 runtime. Install missing prerequisites now? Administrator approval will be requested." IDYES prereq_install IDNO prereq_decline
prereq_install:
  nsExec::ExecToStack 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File "`$TEMP\avelra-prereq.ps1" -Mode Install'
  Pop `$0
  StrCmp `$0 "0" prereq_done
  StrCmp `$0 "3010" prereq_reboot
  MessageBox MB_ICONSTOP "Avelra prerequisites could not be installed. Avelra was not installed. See %TEMP%\avelra-prereq.log."
  SetErrorLevel 2
  Abort
prereq_reboot:
  MessageBox MB_OK "Avelra prerequisites were installed. Restart Windows before first use."
  Goto prereq_done
prereq_decline:
  MessageBox MB_ICONSTOP "Avelra requires WebView2 and the Visual C++ 2015-2022 x64 runtime. Avelra was not installed."
  SetErrorLevel 2
  Abort
prereq_silent_missing:
  SetErrorLevel 2
  Abort
prereq_done:
  Delete "`$TEMP\avelra-prereq.ps1"
SectionEnd

Section "Avelra" SecMain
  SetOutPath "`$INSTDIR"
  File /r "$TreeForNsis\*"
  WriteUninstaller "`$INSTDIR\uninstall.exe"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Avelra" "DisplayName" "Avelra"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Avelra" "DisplayVersion" "$CanonicalVersion"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Avelra" "Publisher" "Avelra"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Avelra" "InstallLocation" "`$INSTDIR"
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Avelra" "UninstallString" '"`$INSTDIR\uninstall.exe"'
  WriteRegStr HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Avelra" "DisplayIcon" "`$INSTDIR\bin\avelra.exe"
  WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Avelra" "NoModify" 1
  WriteRegDWORD HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Avelra" "NoRepair" 1
SectionEnd

Section "Uninstall"
  DeleteRegKey HKCU "Software\Microsoft\Windows\CurrentVersion\Uninstall\Avelra"
  SetOutPath "`$TEMP"
  RMDir /r "`$INSTDIR"
  Delete "`$INSTDIR\uninstall.exe"
  RMDir "`$INSTDIR"
  Delete "`$SMPROGRAMS\Avelra\Avelra CLI.lnk"
  RMDir "`$SMPROGRAMS\Avelra"
SectionEnd
"@
Set-Content -Path $Nsi -Value $Script -Encoding UTF8
& makensis $Nsi
if ($LASTEXITCODE -ne 0) { throw "makensis failed" }

$ManifestDir = Join-Path $ReleaseDir "install-manifests"
New-Item -ItemType Directory -Force -Path $ManifestDir | Out-Null
python scripts/release/install_manifest.py --source nsis --artifact $Output `
  --root $Tree --version $CanonicalVersion --package-version $BuildVersion --target windows-x64 `
  --build-id $env:AVELRA_BUILD_ID --base-version $Version --channel pre-release `
  --commit (git rev-parse HEAD) --install-root-kind env `
  --install-root-value LOCALAPPDATA --install-root-subdir Avelra `
  --package-manager nsis --package-arch windows-x64 `
  --output (Join-Path $ManifestDir "nsis.json")
if ($LASTEXITCODE -ne 0) { throw "install manifest generation failed" }

$hash = (Get-FileHash $Output -Algorithm SHA256).Hash.ToLower()
Add-Content -Path (Join-Path $ReleaseDir "SHA256SUMS") -Value "$hash  $(Split-Path -Leaf $Output)"
Write-Host "installer: $Output"
