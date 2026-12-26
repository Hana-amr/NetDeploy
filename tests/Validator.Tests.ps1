BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..' 'NetDeploy.psd1') -Force
    $script:examplesDir = Join-Path $PSScriptRoot '..' 'examples'

    function Get-ValidTopology {
        # Telkens een NIEUWE geldige topologie, zodat elke test ze vrij kan aanpassen.
        @{
            name     = 'unit-lab'
            networks = @(
                @{ name = 'lan1';    subnet = '10.0.1.0/24' }
                @{ name = 'lan2';    subnet = '10.0.2.0/24' }
                @{ name = 'transit'; subnet = '10.0.12.0/24' }
            )
            routers  = @(
                @{ name = 'R1'
                   interfaces = @( @{ network = 'lan1'; ip = '10.0.1.254' }, @{ network = 'transit'; ip = '10.0.12.11' } )
                   routes     = @( @{ destination = '10.0.2.0/24'; nextHop = '10.0.12.12' } ) }
                @{ name = 'R2'
                   interfaces = @( @{ network = 'lan2'; ip = '10.0.2.254' }, @{ network = 'transit'; ip = '10.0.12.12' } )
                   routes     = @( @{ destination = '10.0.1.0/24'; nextHop = '10.0.12.11' } ) }
            )
            hosts    = @(
                @{ name = 'PC1'; network = 'lan1'; ip = '10.0.1.10'; gateway = '10.0.1.254' }
                @{ name = 'PC2'; network = 'lan2'; ip = '10.0.2.10'; gateway = '10.0.2.254' }
            )
        }
    }

    function Get-FailedChecks {
        # Schrijft de topologie als JSON en geeft de namen van de mislukte controles terug.
        param([hashtable] $Topology)
        $path = Join-Path $TestDrive 'topologie.json'
        $Topology | ConvertTo-Json -Depth 10 | Set-Content $path
        @(Test-NetDeployConfig -Path $path | Where-Object { -not $_.Passed } | ForEach-Object Check)
    }
}

Describe 'Test-NetDeployConfig (validator)' {

    Context 'Geldige configuraties' {
        It 'keurt de voorbeeldtopologie goed' {
            Test-NetDeployConfig -Path (Join-Path $examplesDir 'basic-two-routers.json') -Quiet | Should -BeTrue
        }
        It 'keurt de testtopologie goed' {
            Get-FailedChecks (Get-ValidTopology) | Should -BeNullOrEmpty
        }
        It 'geeft voor elke controle een resultaat' {
            (Test-NetDeployConfig -Path (Join-Path $examplesDir 'basic-two-routers.json')).Count | Should -Be 14
        }
    }

    Context 'Netwerken' {
        It 'detecteert overlappende subnetten' {
            $t = Get-ValidTopology
            $t.networks += @{ name = 'lan1b'; subnet = '10.0.1.128/25' }
            Get-FailedChecks $t | Should -Contain 'Overlappende subnetten'
        }
        It 'detecteert een ongeldig subnet' {
            $t = Get-ValidTopology
            $t.networks[0].subnet = '10.0.1.5/24'
            Get-FailedChecks $t | Should -Contain 'Geldige subnetnotatie'
        }
        It 'detecteert een dubbele netwerknaam' {
            $t = Get-ValidTopology
            $t.networks += @{ name = 'lan1'; subnet = '10.0.99.0/24' }
            Get-FailedChecks $t | Should -Contain 'Unieke namen'
        }
    }

    Context 'Hosts' {
        It 'detecteert een host buiten zijn subnet' {
            $t = Get-ValidTopology
            $t.hosts[0].ip = '10.0.9.10'
            Get-FailedChecks $t | Should -Contain 'Hosts binnen hun subnet'
        }
        It 'weigert het adres van de Docker-gateway' {
            $t = Get-ValidTopology
            $t.hosts[0].ip = '10.0.1.1'
            Get-FailedChecks $t | Should -Contain 'Hosts binnen hun subnet'
        }
        It 'detecteert een verwijzing naar een niet-bestaand netwerk' {
            $t = Get-ValidTopology
            $t.hosts[0].network = 'lan99'
            Get-FailedChecks $t | Should -Contain 'Verwijzingen naar niet-bestaande netwerken'
        }
        It 'detecteert dubbele IP-adressen' {
            $t = Get-ValidTopology
            $t.hosts[1].network = 'lan1'
            $t.hosts[1].ip = '10.0.1.10'
            $t.hosts[1].gateway = '10.0.1.254'
            Get-FailedChecks $t | Should -Contain 'Dubbele IP-adressen'
        }
        It 'detecteert een gateway die geen router is' {
            $t = Get-ValidTopology
            $t.hosts[0].gateway = '10.0.1.200'
            Get-FailedChecks $t | Should -Contain 'Host-gateway geldig'
        }
        It 'detecteert een host met dezelfde naam als een router' {
            $t = Get-ValidTopology
            $t.hosts[0].name = 'R1'
            Get-FailedChecks $t | Should -Contain 'Unieke namen'
        }
    }

    Context 'Routers' {
        It 'detecteert een router zonder interfaces' {
            $t = Get-ValidTopology
            $t.routers += @{ name = 'R3'; interfaces = @() }
            Get-FailedChecks $t | Should -Contain 'Ontbrekende interfaceconfiguratie'
        }
        It 'detecteert een router die naar een niet-bestaand netwerk verwijst' {
            $t = Get-ValidTopology
            $t.routers[0].interfaces += @{ network = 'dmz'; ip = '10.0.50.1' }
            Get-FailedChecks $t | Should -Contain 'Router verwijst naar niet-bestaand netwerk'
        }
        It 'detecteert een routerinterface buiten het subnet' {
            $t = Get-ValidTopology
            $t.routers[0].interfaces[1].ip = '10.0.13.1'
            Get-FailedChecks $t | Should -Contain 'Routerinterface binnen toegewezen subnet'
        }
        It 'detecteert dubbele IP-adressen op routerinterfaces' {
            $t = Get-ValidTopology
            $t.routers[1].interfaces[1].ip = '10.0.12.11'
            Get-FailedChecks $t | Should -Contain 'Dubbele IP-adressen op routerinterfaces'
        }
        It 'detecteert een next hop die niet bestaat' {
            $t = Get-ValidTopology
            $t.routers[0].routes[0].nextHop = '10.0.12.99'
            Get-FailedChecks $t | Should -Contain 'Routes naar onbestaande next hops'
        }
        It 'detecteert een next hop die niet rechtstreeks bereikbaar is' {
            $t = Get-ValidTopology
            $t.routers[0].routes[0].nextHop = '10.0.2.10'   # PC2 bestaat, maar R1 zit niet op lan2
            Get-FailedChecks $t | Should -Contain 'Routes naar onbestaande next hops'
        }
    }

        Context 'Connectiviteitstesten' {
        It 'detecteert een test naar een onbestaande node' {
            $t = Get-ValidTopology
            $t.tests = @( @{ source = 'PC1'; target = 'PC9'; expect = 'reachable' } )
            Get-FailedChecks $t | Should -Contain 'Connectiviteitstesten geldig'
        }
        It 'detecteert een ongeldige verwachting' {
            $t = Get-ValidTopology
            $t.tests = @( @{ source = 'PC1'; target = 'PC2'; expect = 'misschien' } )
            Get-FailedChecks $t | Should -Contain 'Connectiviteitstesten geldig'
        }
    }

    Context 'Voorbeeld met bewuste fouten' {
        It 'vindt precies 9 fouten in invalid-config.json' {
            $fouten = @(Test-NetDeployConfig -Path (Join-Path $examplesDir 'invalid-config.json') |
                        Where-Object { -not $_.Passed })
            $fouten.Count | Should -Be 9
        }
    }
}