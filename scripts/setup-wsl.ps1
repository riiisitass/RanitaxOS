# RanitaxOS: instala Arch Linux en WSL2 para construir la ISO.
# Ejecutar en PowerShell COMO ADMINISTRADOR. Puede pedir reiniciar el PC.
$ErrorActionPreference = 'Stop'

$principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "Abre PowerShell como administrador y vuelve a ejecutar este script." -ForegroundColor Red
    exit 1
}

Write-Host "==> Instalando WSL y Arch Linux (puede tardar unos minutos)..." -ForegroundColor Green
wsl --install --no-distribution
wsl --install -d archlinux --no-launch
$code = $LASTEXITCODE

Write-Host ""
if ($code -eq 0) {
    Write-Host "Listo. Si Windows pide reiniciar, reinicia y vuelve a ejecutar este script." -ForegroundColor Green
    Write-Host "Si no lo pide, vuelve al chat y escribe: listo" -ForegroundColor Green
} else {
    Write-Host "wsl --install terminó con código $code. Copia lo que salió arriba y pégalo en el chat." -ForegroundColor Yellow
}
