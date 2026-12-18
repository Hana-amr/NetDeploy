# Logger: schrijft berichten naar de console (met kleur) en naar een logbestand.

function Initialize-Log {
    # Maakt een nieuw logbestand aan, bv. logs/netdeploy-20261218-204500.log
    param([string] $Directory = 'logs')

    if (-not (Test-Path -LiteralPath $Directory)) {
        New-Item -ItemType Directory -Path $Directory -Force | Out-Null
    }

    $fileName = 'netdeploy-{0}.log' -f (Get-Date -Format 'yyyyMMdd-HHmmss')
    $script:LogFile = Join-Path (Resolve-Path -LiteralPath $Directory).Path $fileName
    New-Item -ItemType File -Path $script:LogFile -Force | Out-Null

    return $script:LogFile
}

function Write-Log {
    # Schrijft een bericht naar de console en (als er een logbestand is) naar het logbestand.
    param(
        [Parameter(Mandatory)]
        [string] $Message,

        [ValidateSet('Info', 'Success', 'Warning', 'Error')]
        [string] $Level = 'Info'
    )

    $time = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'
    $line = '{0} [{1}] {2}' -f $time, $Level.ToUpper(), $Message

    if ($script:LogFile) {
        Add-Content -LiteralPath $script:LogFile -Value $line -Encoding utf8
    }

    switch ($Level) {
        'Success' { Write-Host "[OK]   $Message" -ForegroundColor Green }
        'Warning' { Write-Host "[WARN] $Message" -ForegroundColor Yellow }
        'Error'   { Write-Host "[FOUT] $Message" -ForegroundColor Red }
        default   { Write-Host "[INFO] $Message" }
    }
}