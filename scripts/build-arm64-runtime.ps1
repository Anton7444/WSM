# Builds the Windows ARM64 runtime dependencies for WSM on Snapdragon X Plus / Windows 11 ARM64:
#   - reims-ctl.exe, reims-restore.exe, reims-util.exe -> cache\cargo\bin\
#   - qemu-system-aarch64.exe (with reims-vgpu, WHPX, vmapple) -> runtime\reims-ctl\qemu\current\
#   - Ambrosia UEFI firmware & prebuilt kexts -> runtime\reims-ctl\
#
# Run from the WSM root (or staged WSM-0.2.3-win-arm64 folder):
#   powershell -ExecutionPolicy Bypass -File scripts\build-arm64-runtime.ps1
param(
    [string]$Msys2 = "C:\msys64",
    [string]$ReimsRepo = "https://github.com/steelbrain/reims-vgpu.git",
    [string]$Checkout = ""
)

$ErrorActionPreference = "Stop"
$WsmRoot = Split-Path -Parent $PSScriptRoot
if (-not $Checkout) { $Checkout = Join-Path $WsmRoot "third_party\reims-vgpu" }

Write-Host "==> WSM Root: $WsmRoot"
if (-not [Environment]::Is64BitOperatingSystem) { throw "64-bit Windows is required." }
if ($env:PROCESSOR_ARCHITECTURE -ne "ARM64") {
    Write-Warning "Current shell is $env:PROCESSOR_ARCHITECTURE (native ARM64 Snapdragon X Plus recommended)."
}

# 1. Ensure Windows Hypervisor Platform is enabled
$whp = Get-WindowsOptionalFeature -Online -FeatureName HypervisorPlatform -ErrorAction SilentlyContinue
if ($whp -and $whp.State -ne "Enabled") {
    Write-Host "==> Enabling Windows Hypervisor Platform (requires Administrator + reboot)..."
    Enable-WindowsOptionalFeature -Online -FeatureName HypervisorPlatform -NoRestart | Out-Null
    Write-Warning "Windows Hypervisor Platform was enabled. Reboot Windows after this build finishes."
}

# 2. Ensure MSYS2 & Git are installed
$bash = Join-Path $Msys2 "usr\bin\bash.exe"
if (-not (Test-Path $bash)) {
    Write-Host "==> Installing MSYS2 via winget..."
    winget install --id MSYS2.MSYS2 -e --accept-source-agreements --accept-package-agreements
}
if (-not (Get-Command git.exe -ErrorAction SilentlyContinue)) {
    Write-Host "==> Installing Git for Windows via winget..."
    winget install --id Git.Git -e --accept-source-agreements --accept-package-agreements
}

# 3. Clone steelbrain/reims-vgpu
if (-not (Test-Path (Join-Path $Checkout ".git"))) {
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $Checkout) | Out-Null
    git clone --depth 1 $ReimsRepo $Checkout
}

# 4. Patch install-ctl.sh for MSYS2 CLANGARM64 (aarch64-pc-windows-gnullvm)
$installCtl = Join-Path $Checkout "scripts\install-ctl.sh"
$content = Get-Content -Raw $installCtl
if ($content -notmatch "CLANGARM64") {
    Write-Host "==> Patching reims-vgpu scripts/install-ctl.sh for MSYS2 CLANGARM64..."
    $arm64Case = @'
  MINGW*/aarch64|CLANGARM64*/aarch64|MSYS*/aarch64)
    [[ ${MSYSTEM:-} == CLANGARM64 ]] || die "on Windows ARM64, run in MSYS2 CLANGARM64 shell"
    PLATFORM=windows-aarch64
    QEMU_TARGETS=(aarch64-softmmu)
    QEMU_CONFIGURE=(--enable-whpx --disable-sdl --enable-gtk --enable-slirp
      --enable-libusb --enable-usb-redir --enable-gnutls --disable-guest-agent --bindir=bin)
    ;;
'@
    $content = $content -replace '(case "\$OS/\$ARCH" in\r?\n)', "`$1$arm64Case`n"
    $content = $content -replace 'x86_64-pc-windows-gnullvm', 'aarch64-pc-windows-gnullvm'
    $content = $content -replace 'mingw-w64-clang-x86_64-', 'mingw-w64-clang-aarch64-'
    $content = $content -replace '/clang64/', '/clangarm64/'
    $content = $content -replace '\r\n', "`n"
    [IO.File]::WriteAllText($installCtl, $content, [Text.UTF8Encoding]::new($false))
}

# 5. Build reims-vgpu, QEMU (aarch64-softmmu + WHPX + vmapple), reims-ctl, reims-restore in CLANGARM64
$msysCheckout = (& $bash -lc "cygpath -u '$($Checkout -replace '\\','/')'").Trim()
$msysWsmRoot  = (& $bash -lc "cygpath -u '$($WsmRoot -replace '\\','/')'").Trim()
$buildScriptPath = Join-Path $env:TEMP "wsm-build-arm64.sh"
$buildCmd = @"
#!/usr/bin/env bash
set -euo pipefail
export MSYSTEM=CLANGARM64
export MSYS2_PATH_TYPE=inherit
source /etc/profile
pacman -Sy --noconfirm --needed \
  mingw-w64-clang-aarch64-toolchain mingw-w64-clang-aarch64-glib2 \
  mingw-w64-clang-aarch64-pixman mingw-w64-clang-aarch64-gnutls \
  mingw-w64-clang-aarch64-libusb mingw-w64-clang-aarch64-usbredir \
  mingw-w64-clang-aarch64-libslirp mingw-w64-clang-aarch64-gtk3 \
  mingw-w64-clang-aarch64-vulkan-loader mingw-w64-clang-aarch64-meson \
  mingw-w64-clang-aarch64-ninja mingw-w64-clang-aarch64-pkgconf \
  git base-devel
cd '$msysCheckout'
export CARGO_INSTALL_ROOT='$msysWsmRoot/cache/cargo'
export XDG_DATA_HOME='$msysWsmRoot/runtime'
export XDG_CACHE_HOME='$msysWsmRoot/cache'
export REIMS_INSTALL_SKIP_HOST_CHECKS=1
./scripts/install-ctl.sh --yes
"@ -replace "\r\n", "`n"
[IO.File]::WriteAllText($buildScriptPath, $buildCmd, [Text.UTF8Encoding]::new($false))
$msysBuildScript = (& $bash -lc "cygpath -u '$($buildScriptPath -replace '\\','/')'").Trim()

Write-Host "==> Building ARM64 reims-vgpu + QEMU + reims-ctl + reims-restore in MSYS2 CLANGARM64..."
& $bash -l $msysBuildScript
if ($LASTEXITCODE -ne 0) { throw "CLANGARM64 build failed with exit code $LASTEXITCODE" }

Write-Host "==> Done! ARM64 runtime installed under $WsmRoot\cache\cargo\bin and $WsmRoot\runtime\reims-ctl"
