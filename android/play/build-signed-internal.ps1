param(
    [string]$SigningDirectory = (Join-Path $HOME '.chaseingreen\play-signing')
)
$ErrorActionPreference = 'Stop'
$keystore = Join-Path $SigningDirectory 'chaseingreen-upload.p12'
$passwordFile = Join-Path $SigningDirectory 'upload-password.dpapi'
if (-not (Test-Path -LiteralPath $keystore) -or -not (Test-Path -LiteralPath $passwordFile)) {
    throw 'Local upload key and encrypted password are required.'
}
$secure = Get-Content -LiteralPath $passwordFile -Raw | ConvertTo-SecureString
$pointer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
try {
    $password = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($pointer)
    $env:CHASE_PLAY_UPLOAD_KEYSTORE = $keystore
    $env:CHASE_PLAY_UPLOAD_STORE_PASSWORD = $password
    $env:CHASE_PLAY_UPLOAD_KEY_PASSWORD = $password
    $env:CHASE_PLAY_UPLOAD_KEY_ALIAS = 'chaseingreen-upload'
    Push-Location (Join-Path $PSScriptRoot '..')
    try {
        & .\gradlew.bat :app:bundleRelease :app:testDebugUnitTest --offline --no-daemon
        if ($LASTEXITCODE -ne 0) { throw "Gradle failed: $LASTEXITCODE" }
    } finally { Pop-Location }
} finally {
    [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($pointer)
    Remove-Item Env:CHASE_PLAY_UPLOAD_KEYSTORE, Env:CHASE_PLAY_UPLOAD_STORE_PASSWORD, Env:CHASE_PLAY_UPLOAD_KEY_PASSWORD, Env:CHASE_PLAY_UPLOAD_KEY_ALIAS -ErrorAction SilentlyContinue
    $password = $null
}
