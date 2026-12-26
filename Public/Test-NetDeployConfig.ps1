function Test-NetDeployConfig {
    <#
    .SYNOPSIS
        Valideert een NetDeploy-configuratie zonder iets te deployen.
    .DESCRIPTION
        Geeft per controle een resultaat terug (Check, Passed, Message).
        Met -Quiet krijg je enkel $true (alles geldig) of $false.
    .EXAMPLE
        Test-NetDeployConfig -Path ./examples/basic-two-routers.json
    .EXAMPLE
        Test-NetDeployConfig -Path ./examples/invalid-config.json | Where-Object { -not $_.Passed }
    #>
    [CmdletBinding(DefaultParameterSetName = 'Path')]
    param(
        [Parameter(Mandatory, ParameterSetName = 'Path')]
        [string] $Path,

        [Parameter(Mandatory, ParameterSetName = 'Config')]
        $Config,

        [switch] $Quiet
    )

    if ($PSCmdlet.ParameterSetName -eq 'Path') {
        $Config = Import-NetDeployConfig -Path $Path
    }

    # Alle controles, in de volgorde waarin ze in het rapport verschijnen
           $allChecks = @(
        'Netwerken gedefinieerd'
        'Unieke namen'
        'Geldige subnetnotatie'
        'Overlappende subnetten'
        'Verwijzingen naar niet-bestaande netwerken'
        'Hosts binnen hun subnet'
        'Host-gateway geldig'
        'Ontbrekende interfaceconfiguratie'
        'Router verwijst naar niet-bestaand netwerk'
        'Routerinterface binnen toegewezen subnet'
        'Dubbele IP-adressen'
        'Dubbele IP-adressen op routerinterfaces'
        'Routes naar onbestaande next hops'
        'Connectiviteitstesten geldig'
    )

    $errors = @(Test-NetworkDefinitions -Config $Config) +
              @(Test-NodeNames          -Config $Config) +
              @(Test-HostDefinitions    -Config $Config) +
              @(Test-HostGateways       -Config $Config) +
              @(Test-RouterDefinitions  -Config $Config) +
              @(Test-DuplicateIps       -Config $Config) +
              @(Test-TestDefinitions    -Config $Config)

    if ($Quiet) {
        return ($errors.Count -eq 0)
    }

    foreach ($check in $allChecks) {
        $found = @($errors | Where-Object Check -eq $check)
        if ($found.Count -eq 0) {
            [pscustomobject]@{ Check = $check; Passed = $true; Message = 'OK' }
        }
        else {
            foreach ($e in $found) {
                [pscustomobject]@{ Check = $check; Passed = $false; Message = $e.Message }
            }
        }
    }
}