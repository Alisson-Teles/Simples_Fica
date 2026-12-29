# Use a disposable staging account. Never print or persist the password.
$ErrorActionPreference = 'Stop'
Push-Location (Split-Path -Parent $PSScriptRoot)
try {
    $env:SF_API_URL = Read-Host 'Origem HTTPS da API ou HTTP em 127.0.0.1 (sem /api)'
    $env:SF_TEST_EMAIL = Read-Host 'E-mail da conta de homologacao'
    $secret = Read-Host 'Senha temporaria' -AsSecureString
    $env:SF_TEST_PASSWORD = [System.Net.NetworkCredential]::new('', $secret).Password
    flutter test --no-pub tool/api_smoke_test.dart
    if ($LASTEXITCODE -ne 0) { throw 'Falha na validacao da API.' }
} finally {
    Remove-Item Env:SF_TEST_PASSWORD, Env:SF_TEST_EMAIL, Env:SF_API_URL -ErrorAction SilentlyContinue
    if ($secret) { $secret.Dispose() }
    Pop-Location
}
