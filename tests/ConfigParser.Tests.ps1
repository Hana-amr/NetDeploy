BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..' 'NetDeploy.psd1') -Force
    $script:examplePath = Join-Path $PSScriptRoot '..' 'examples' 'basic-two-routers.json'
}

Describe 'Import-NetDeployConfig (configuratieparser)' {

    Context 'Geldig bestand' {
        It 'leest de naam van het lab' {
            (Import-NetDeployConfig -Path $examplePath).name | Should -Be 'basic-lab'
        }
        It 'leest alle onderdelen in' {
            $config = Import-NetDeployConfig -Path $examplePath
            $config.networks.Count | Should -Be 4
            $config.routers.Count  | Should -Be 2
            $config.hosts.Count    | Should -Be 3
            $config.tests.Count    | Should -Be 3
        }
        It 'geeft elke host het standaardimage netshoot' {
            $config = Import-NetDeployConfig -Path $examplePath
            foreach ($h in $config.hosts) {
                $h.image | Should -Be 'nicolaka/netshoot:latest'
            }
        }
    }

    Context 'Standaardwaarden' {
        It 'maakt lege lijsten van ontbrekende onderdelen' {
            $path = Join-Path $TestDrive 'minimaal.json'
            '{ "name": "minimaal" }' | Set-Content $path

            $config = Import-NetDeployConfig -Path $path
            $config.networks.Count | Should -Be 0
            $config.routers.Count  | Should -Be 0
            $config.hosts.Count    | Should -Be 0
            $config.tests.Count    | Should -Be 0
        }
        It 'behoudt een eigen image van een host' {
            $path = Join-Path $TestDrive 'eigen-image.json'
            '{ "name": "x", "hosts": [ { "name": "PC1", "image": "alpine:3.20" } ] }' | Set-Content $path

            (Import-NetDeployConfig -Path $path).hosts[0].image | Should -Be 'alpine:3.20'
        }
    }

    Context 'Foute bestanden' {
        It 'geeft een fout als het bestand niet bestaat' {
            { Import-NetDeployConfig -Path (Join-Path $TestDrive 'bestaat-niet.json') } |
                Should -Throw '*niet gevonden*'
        }
        It 'geeft een fout bij een leeg bestand' {
            $path = Join-Path $TestDrive 'leeg.json'
            '' | Set-Content $path
            { Import-NetDeployConfig -Path $path } | Should -Throw '*is leeg*'
        }
        It 'geeft een fout bij ongeldige JSON' {
            $path = Join-Path $TestDrive 'kapot.json'
            '{ "name": "test", ' | Set-Content $path
            { Import-NetDeployConfig -Path $path } | Should -Throw '*geen geldige JSON*'
        }
        It 'geeft een fout bij een JSON-lijst in plaats van een object' {
            $path = Join-Path $TestDrive 'lijst.json'
            '[1, 2, 3]' | Set-Content $path
            { Import-NetDeployConfig -Path $path } | Should -Throw '*JSON-object*'
        }
    }
}