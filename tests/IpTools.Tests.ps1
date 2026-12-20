BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..' 'NetDeploy.psd1') -Force
}

Describe 'IP-hulpfuncties' {

    Context 'Test-IPv4Address' {
        It 'aanvaardt een geldig adres' {
            InModuleScope NetDeploy { Test-IPv4Address '10.0.0.1' | Should -BeTrue }
        }
        It 'weigert een getal groter dan 255' {
            InModuleScope NetDeploy { Test-IPv4Address '10.0.0.256' | Should -BeFalse }
        }
        It 'weigert een onvolledig adres' {
            InModuleScope NetDeploy { Test-IPv4Address '10.0.0' | Should -BeFalse }
        }
        It 'weigert tekst' {
            InModuleScope NetDeploy { Test-IPv4Address 'abc' | Should -BeFalse }
        }
    }

    Context 'Omzetten tussen IP en getal' {
        It 'zet een IP om naar een getal' {
            InModuleScope NetDeploy { ConvertTo-IPv4Int '192.168.1.10' | Should -Be 3232235786 }
        }
        It 'zet een getal om naar een IP' {
            InModuleScope NetDeploy { ConvertFrom-IPv4Int 3232235786 | Should -Be '192.168.1.10' }
        }
        It 'gooit een fout bij een ongeldig IP' {
            InModuleScope NetDeploy { { ConvertTo-IPv4Int '999.1.1.1' } | Should -Throw '*Ongeldig IPv4-adres*' }
        }
    }

    Context 'ConvertFrom-Cidr' {
        It 'berekent de grootte van een /24' {
            InModuleScope NetDeploy { (ConvertFrom-Cidr '10.10.1.0/24').Size | Should -Be 256 }
        }
        It 'berekent het broadcastadres' {
            InModuleScope NetDeploy {
                $subnet = ConvertFrom-Cidr '10.10.1.0/24'
                ConvertFrom-IPv4Int $subnet.Broadcast | Should -Be '10.10.1.255'
            }
        }
        It 'weigert een subnet dat geen netwerkadres is en stelt het juiste voor' {
            InModuleScope NetDeploy { { ConvertFrom-Cidr '10.10.1.5/24' } | Should -Throw '*Bedoel je 10.10.1.0/24?*' }
        }
        It 'weigert een subnet zonder prefix' {
            InModuleScope NetDeploy { { ConvertFrom-Cidr '10.10.1.0' } | Should -Throw '*Ongeldige CIDR-notatie*' }
        }
        It 'weigert een prefix groter dan /30' {
            InModuleScope NetDeploy { { ConvertFrom-Cidr '10.10.1.0/31' } | Should -Throw '*Ongeldige prefix*' }
        }
    }

    Context 'Subnetten vergelijken' {
        It 'herkent een IP binnen het subnet' {
            InModuleScope NetDeploy { Test-IpInSubnet '10.10.1.50' '10.10.1.0/24' | Should -BeTrue }
        }
        It 'herkent een IP buiten het subnet' {
            InModuleScope NetDeploy { Test-IpInSubnet '10.10.2.50' '10.10.1.0/24' | Should -BeFalse }
        }
        It 'detecteert overlappende subnetten' {
            InModuleScope NetDeploy { Test-SubnetOverlap '10.10.1.0/24' '10.10.1.128/25' | Should -BeTrue }
        }
        It 'detecteert subnetten die niet overlappen' {
            InModuleScope NetDeploy { Test-SubnetOverlap '10.10.1.0/24' '10.10.2.0/24' | Should -BeFalse }
        }
        It 'geeft het .1-adres als Docker-gateway' {
            InModuleScope NetDeploy { Get-DockerGateway '10.10.1.0/24' | Should -Be '10.10.1.1' }
        }
    }
}