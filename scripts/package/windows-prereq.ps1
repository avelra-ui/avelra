param(
    [ValidateSet("Check", "Install")]
    [string]$Mode = "Check"
)

$ErrorActionPreference = "Stop"
$ProgressPreference = "SilentlyContinue"
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$Log = Join-Path $env:TEMP "avelra-prereq.log"

function Write-Log([string]$Message) {
    Add-Content -Path $Log -Value $Message
}

function Get-WebView2Version {
    $roots = @(
        (Join-Path ${env:ProgramFiles(x86)} "Microsoft\EdgeWebView\Application"),
        (Join-Path $env:LOCALAPPDATA "Microsoft\EdgeWebView\Application")
    )
    $versions = @()
    foreach ($root in $roots) {
        if (-not (Test-Path $root)) { continue }
        foreach ($item in Get-ChildItem -Path $root -Directory -ErrorAction SilentlyContinue) {
            if ($item.Name -match '^\d+\.\d+\.\d+\.\d+$') {
                $versions += [version]$item.Name
            }
        }
    }
    if ($versions.Count -eq 0) { return $null }
    return ($versions | Sort-Object -Descending | Select-Object -First 1)
}

function Test-VcRuntime {
    $key = "HKLM:\SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\x64"
    if (-not (Test-Path $key)) { return $false }
    $value = Get-ItemProperty -Path $key -ErrorAction SilentlyContinue
    return (($value.Installed -eq 1) -and ($null -ne $value.Version))
}

function Get-MissingMask {
    $mask = 0
    $webview = Get-WebView2Version
    if ($null -eq $webview -or $webview -lt [version]"100.0.0") {
        $mask = $mask -bor 1
    }
    if (-not (Test-VcRuntime)) {
        $mask = $mask -bor 2
    }
    return $mask
}

function Assert-MicrosoftSignature([string]$Path) {
    $signature = Get-AuthenticodeSignature -FilePath $Path
    if ($signature.Status -ne "Valid") {
        throw "invalid Authenticode signature: $($signature.Status)"
    }
    if ($signature.SignerCertificate.Subject -notmatch "Microsoft") {
        throw "unexpected signer: $($signature.SignerCertificate.Subject)"
    }
}

function Get-Bootstrapper([string]$Url, [string]$Path) {
    if (-not (Test-Path $Path)) {
        Write-Log "download $Url"
        Invoke-WebRequest -Uri $Url -OutFile $Path -UseBasicParsing
    }
    Assert-MicrosoftSignature $Path
}

function Invoke-Elevated([string]$Path, [string[]]$Arguments) {
    $process = Start-Process -FilePath $Path -ArgumentList $Arguments `
        -Verb RunAs -Wait -PassThru
    return $process.ExitCode
}

function Install-Prerequisites {
    $mask = Get-MissingMask
    if ($mask -eq 0) { return 0 }

    $downloads = Join-Path $env:TEMP "avelra-prereq"
    New-Item -ItemType Directory -Force -Path $downloads | Out-Null
    $reboot = $false

    if (($mask -band 1) -ne 0) {
        $webview = Join-Path $downloads "MicrosoftEdgeWebview2Setup.exe"
        Get-Bootstrapper "https://go.microsoft.com/fwlink/p/?LinkId=2124703" $webview
        $code = Invoke-Elevated $webview @("/silent", "/install")
        Write-Log "webview2 bootstrapper exit=$code"
        if ($code -eq 3010) { $reboot = $true }
        elseif ($code -ne 0) { throw "WebView2 bootstrapper failed: $code" }
    }

    if (($mask -band 2) -ne 0) {
        $vc = Join-Path $downloads "vc_redist.x64.exe"
        Get-Bootstrapper "https://aka.ms/vs/17/release/vc_redist.x64.exe" $vc
        $code = Invoke-Elevated $vc @("/install", "/quiet", "/norestart")
        Write-Log "vc_redist exit=$code"
        if ($code -eq 3010) { $reboot = $true }
        elseif ($code -eq 1638) { }
        elseif ($code -ne 0) { throw "VC++ bootstrapper failed: $code" }
    }

    $remaining = Get-MissingMask
    if ($remaining -ne 0) {
        throw "prerequisites still missing after install: $remaining"
    }
    if ($reboot) { return 3010 }
    return 0
}

try {
    if ($Mode -eq "Check") {
        $mask = Get-MissingMask
        Write-Output "missing-mask=$mask"
        exit $mask
    }

    $code = Install-Prerequisites
    Write-Output "install-exit=$code"
    exit $code
} catch {
    Write-Log "ERROR: $($_.Exception.Message)"
    Write-Error $_
    exit 1
}
