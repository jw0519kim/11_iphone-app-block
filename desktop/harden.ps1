# MindGate for Desktop - optional hardening (run in an *Administrator* PowerShell).
#
# Closes the easiest bypasses on this PC by setting Chrome / Edge browser policies:
#   1. Incognito / InPrivate windows are disabled (extensions don't run there by default).
#   2. Browser guest mode is disabled.
# Undo with:  .\harden.ps1 -Undo
#
# It does NOT stop you from turning the extension off at chrome://extensions —
# see desktop\README.md section 6 for that.

param([switch]$Undo)

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error "Run this from an Administrator PowerShell."
    exit 1
}

$browsers = @{
    "Chrome" = @{ Key = "HKLM:\SOFTWARE\Policies\Google\Chrome";  Incognito = "IncognitoModeAvailability"; Guest = "BrowserGuestModeEnabled" }
    "Edge"   = @{ Key = "HKLM:\SOFTWARE\Policies\Microsoft\Edge"; Incognito = "InPrivateModeAvailability"; Guest = "BrowserGuestModeEnabled" }
}

foreach ($name in $browsers.Keys) {
    $b = $browsers[$name]
    if ($Undo) {
        if (Test-Path $b.Key) {
            Remove-ItemProperty -Path $b.Key -Name $b.Incognito -ErrorAction SilentlyContinue
            Remove-ItemProperty -Path $b.Key -Name $b.Guest -ErrorAction SilentlyContinue
        }
        Write-Host "$name : policies removed"
    } else {
        New-Item -Path $b.Key -Force | Out-Null
        Set-ItemProperty -Path $b.Key -Name $b.Incognito -Value 1 -Type DWord   # 1 = disabled
        Set-ItemProperty -Path $b.Key -Name $b.Guest -Value 0 -Type DWord       # 0 = disabled
        Write-Host "$name : incognito/InPrivate and guest mode disabled"
    }
}

Write-Host "Restart the browser(s). Check at chrome://policy or edge://policy."
