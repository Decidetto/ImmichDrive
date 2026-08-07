<#
.SYNOPSIS
    Trusts and installs the locally signed ImmichDrive Windows 10 MSIX.
.DESCRIPTION
    Run from an elevated Windows PowerShell session. The public development
    certificate is temporarily added to LocalMachine\TrustedPeople for AppX
    deployment and then removed. The private key stays in the ignored PFX used
    by the build script.
#>
[CmdletBinding()]
param(
    [string]$PackagePath = (Join-Path $PSScriptRoot 'bin\msix-output\ImmichDrive-x64.msix'),
    [string]$CertificatePath = (Join-Path $PSScriptRoot 'ImmichDrive.cer')
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
$principal = New-Object Security.Principal.WindowsPrincipal($identity)
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    throw 'Run this script from an elevated Windows PowerShell session.'
}

$resolvedPackage = (Resolve-Path -LiteralPath $PackagePath).Path
$resolvedCertificate = (Resolve-Path -LiteralPath $CertificatePath).Path
$certificate = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($resolvedCertificate)

$machineTrustEntry = Join-Path 'Cert:\LocalMachine\TrustedPeople' $certificate.Thumbprint
try {
    Import-Certificate -FilePath $resolvedCertificate `
        -CertStoreLocation 'Cert:\LocalMachine\TrustedPeople' | Out-Null

    $signature = Get-AuthenticodeSignature -LiteralPath $resolvedPackage
    if ($signature.SignerCertificate.Thumbprint -ne $certificate.Thumbprint) {
        throw 'The MSIX signer does not match ImmichDrive.cer.'
    }

    Add-AppxPackage -Path $resolvedPackage -ForceUpdateFromAnyVersion
}
finally {
    if (Test-Path -LiteralPath $machineTrustEntry) {
        Remove-Item -LiteralPath $machineTrustEntry -Force -Confirm:$false
    }
}

# Also clean up redundant per-user trust entries if an earlier manual
# installation imported this exact certificate there.
foreach ($store in @('Cert:\CurrentUser\Root', 'Cert:\CurrentUser\TrustedPeople')) {
    $entry = Join-Path $store $certificate.Thumbprint
    if (Test-Path -LiteralPath $entry) { Remove-Item -LiteralPath $entry -Force }
}

$package = Get-AppxPackage -Name 'ImmichDrive.Win10'
if ($null -eq $package) { throw 'Package installation did not register ImmichDrive.Win10.' }
Write-Host "Installed $($package.PackageFullName)" -ForegroundColor Green
