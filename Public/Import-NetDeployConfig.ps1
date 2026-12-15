function Import-NetDeployConfig {
    <#
    .SYNOPSIS
        Leest een NetDeploy JSON-configuratiebestand in.
    .DESCRIPTION
        Controleert of het bestand bestaat, niet leeg is en geldige JSON bevat.
        Vult standaardwaarden in (lege lijsten en het standaardimage).
        De inhoudelijke controles gebeuren in Test-NetDeployConfig.
    .EXAMPLE
        $config = Import-NetDeployConfig -Path ./examples/basic-two-routers.json
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $Path
    )

    # 1. Bestaat het bestand?
    if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) {
        throw "Configuratiebestand niet gevonden: '$Path'"
    }

    # 2. Is het niet leeg?
    $content = Get-Content -LiteralPath $Path -Raw
    if ([string]::IsNullOrWhiteSpace($content)) {
        throw "Configuratiebestand '$Path' is leeg."
    }

    # 3. Is het geldige JSON?
    try {
        $config = $content | ConvertFrom-Json -ErrorAction Stop
    }
    catch {
        throw "Configuratiebestand '$Path' bevat geen geldige JSON: $($_.Exception.Message)"
    }

    # 4. Is het een object { ... } en geen lijst of losse waarde?
    if ($config -isnot [System.Management.Automation.PSCustomObject]) {
        throw "Configuratiebestand '$Path' moet een JSON-object zijn ({ ... })."
    }

    # 5. Standaardwaarden: ontbrekende lijsten worden lege lijsten
    foreach ($key in 'networks', 'routers', 'hosts', 'tests') {
        if ($null -eq $config.$key) {
            $config | Add-Member -NotePropertyName $key -NotePropertyValue @() -Force
        }
    }

    # 6. Standaardimage: netshoot, tenzij in de JSON een ander image staat
    if (-not $config.image) {
        $config | Add-Member -NotePropertyName 'image' -NotePropertyValue 'nicolaka/netshoot:latest' -Force
    }
    foreach ($node in @($config.routers) + @($config.hosts)) {
        if (-not $node.image) {
            $node | Add-Member -NotePropertyName 'image' -NotePropertyValue $config.image -Force
        }
    }

    return $config
}