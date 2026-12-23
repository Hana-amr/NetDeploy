# Tests voor deployment, routing en opruimen, met een nep-Docker (mock).
# Er wordt GEEN echte container of echt netwerk aangemaakt.

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..' 'NetDeploy.psd1') -Force
    $script:Config = Import-NetDeployConfig -Path (Join-Path $PSScriptRoot '..' 'examples' 'basic-two-routers.json')
}

Describe 'Deployment, routing en opruimen (met mock-Docker)' {

    BeforeEach {
        # Elke test begint met een lege lijst van docker-commando's
        $global:DockerCalls = [System.Collections.Generic.List[string]]::new()

        Mock -ModuleName NetDeploy Write-Log { }

        # Standaard nep-Docker: alles lukt
        Mock -ModuleName NetDeploy Invoke-Docker {
            $global:DockerCalls.Add($Arguments -join ' ')
            [pscustomobject]@{ ExitCode = 0; Success = $true; Output = '' }
        }
    }

    AfterAll {
        Remove-Variable -Name DockerCalls -Scope Global -ErrorAction SilentlyContinue
    }

    Context 'Netwerken aanmaken' {
        It 'maakt voor elk netwerk een Docker-netwerk aan' {
            InModuleScope NetDeploy -Parameters @{ Config = $script:Config } {
                param($Config)
                New-LabNetwork -Config $Config -State (New-DeploymentState)
            }
            @($global:DockerCalls | Where-Object { $_ -like 'network create*' }).Count | Should -Be 4
        }

        It 'geeft subnet, gateway, label en naam mee' {
            InModuleScope NetDeploy -Parameters @{ Config = $script:Config } {
                param($Config)
                New-LabNetwork -Config $Config -State (New-DeploymentState)
            }
            $first = $global:DockerCalls[0]
            $first | Should -BeLike '*--subnet 10.10.1.0/24*'
            $first | Should -BeLike '*--gateway 10.10.1.1*'
            $first | Should -BeLike '*--label netdeploy.lab=basic-lab*'
            $first | Should -BeLike '*nd-basic-lab-lan1'
        }

        It 'zet een mislukt netwerk in de state en stopt meteen' {
            Mock -ModuleName NetDeploy Invoke-Docker {
                $global:DockerCalls.Add($Arguments -join ' ')
                [pscustomobject]@{ ExitCode = 1; Success = $false; Output = 'network already exists' }
            }
            InModuleScope NetDeploy -Parameters @{ Config = $script:Config } {
                param($Config)
                $state = New-DeploymentState
                { New-LabNetwork -Config $Config -State $state } | Should -Throw '*already exists*'
                $state.Networks[0].Passed | Should -BeFalse
            }
            $global:DockerCalls.Count | Should -Be 1
        }
    }

    Context 'Containers deployen' {
        It 'maakt een router met NET_ADMIN en IP-forwarding, verbindt extra netwerken en start hem' {
            InModuleScope NetDeploy -Parameters @{ Config = $script:Config } {
                param($Config)
                New-LabNode -Config $Config -State (New-DeploymentState) -Node $Config.routers[0] -Role 'router'
            }
            $create = $global:DockerCalls[0]
            $create | Should -BeLike 'create*--name nd-basic-lab-r1*'
            $create | Should -BeLike '*--cap-add NET_ADMIN*'
            $create | Should -BeLike '*--sysctl net.ipv4.ip_forward=1*'
            $create | Should -BeLike '*--network nd-basic-lab-lan1 --ip 10.10.1.254*'
            $global:DockerCalls | Should -Contain 'network connect --ip 10.10.12.11 nd-basic-lab-transit nd-basic-lab-r1'
            $global:DockerCalls[-1] | Should -Be 'start nd-basic-lab-r1'
        }

        It 'maakt een host met NET_ADMIN maar zonder IP-forwarding en zonder extra netwerken' {
            InModuleScope NetDeploy -Parameters @{ Config = $script:Config } {
                param($Config)
                New-LabNode -Config $Config -State (New-DeploymentState) -Node $Config.hosts[0] -Role 'host'
            }
            $create = $global:DockerCalls[0]
            $create | Should -BeLike '*--cap-add NET_ADMIN*'
            $create | Should -Not -BeLike '*ip_forward*'
            $create | Should -BeLike '*--ip 10.10.1.10*'
            @($global:DockerCalls | Where-Object { $_ -like 'network connect*' }).Count | Should -Be 0
        }
    }

    Context 'Routing' {
        It 'zet routes op de routers en gateways op de hosts' {
            # ip_forward geeft '1' terug, de rest lukt gewoon
            Mock -ModuleName NetDeploy Invoke-Docker {
                $joined = $Arguments -join ' '
                $global:DockerCalls.Add($joined)
                $out = if ($joined -like '*ip_forward') { '1' } else { '' }
                [pscustomobject]@{ ExitCode = 0; Success = $true; Output = $out }
            }
            InModuleScope NetDeploy -Parameters @{ Config = $script:Config } {
                param($Config)
                Set-LabRouting -Config $Config -State (New-DeploymentState)
            }
            $global:DockerCalls | Should -Contain 'exec nd-basic-lab-r1 ip route del default'
            $global:DockerCalls | Should -Contain 'exec nd-basic-lab-r1 ip route replace 10.10.2.0/24 via 10.10.12.12'
            $global:DockerCalls | Should -Contain 'exec nd-basic-lab-r2 ip route replace 10.10.1.0/24 via 10.10.12.11'
            $global:DockerCalls | Should -Contain 'exec nd-basic-lab-pc1 ip route replace default via 10.10.1.254'
        }

        It 'stopt als IP-forwarding niet aan staat' {
            Mock -ModuleName NetDeploy Invoke-Docker {
                [pscustomobject]@{ ExitCode = 0; Success = $true; Output = '0' }
            }
            InModuleScope NetDeploy -Parameters @{ Config = $script:Config } {
                param($Config)
                { Set-LabRouting -Config $Config -State (New-DeploymentState) } | Should -Throw '*IP-forwarding*'
            }
        }

        It 'stopt als een route niet gezet kan worden (bv. zonder NET_ADMIN)' {
            Mock -ModuleName NetDeploy Invoke-Docker {
                $joined = $Arguments -join ' '
                if ($joined -like '*ip_forward') {
                    return [pscustomobject]@{ ExitCode = 0; Success = $true; Output = '1' }
                }
                if ($joined -like '*route replace*') {
                    return [pscustomobject]@{ ExitCode = 2; Success = $false; Output = 'RTNETLINK answers: Operation not permitted' }
                }
                [pscustomobject]@{ ExitCode = 0; Success = $true; Output = '' }
            }
            InModuleScope NetDeploy -Parameters @{ Config = $script:Config } {
                param($Config)
                { Set-LabRouting -Config $Config -State (New-DeploymentState) } | Should -Throw '*Operation not permitted*'
            }
        }
    }

    Context 'Opruimen' {
        BeforeEach {
            # Nep-Docker die zegt dat er 2 containers en 1 netwerk bestaan
            Mock -ModuleName NetDeploy Invoke-Docker {
                $joined = $Arguments -join ' '
                $global:DockerCalls.Add($joined)
                $out = if ($joined -like 'ps -a*') { "nd-basic-lab-pc1`nnd-basic-lab-r1" }
                       elseif ($joined -like 'network ls*') { 'nd-basic-lab-lan1' }
                       else { '' }
                [pscustomobject]@{ ExitCode = 0; Success = $true; Output = $out }
            }
        }

        It 'verwijdert enkel resources met het label van het lab, eerst de containers' {
            $result = Remove-NetDeployLab -Name 'basic-lab'
            $result.Containers.Count | Should -Be 2
            $result.Networks         | Should -Be 'nd-basic-lab-lan1'
            $global:DockerCalls[0]   | Should -BeLike '*--filter label=netdeploy.lab=basic-lab*'
            $global:DockerCalls      | Should -Contain 'rm -f nd-basic-lab-pc1'
            $global:DockerCalls[-1]  | Should -Be 'network rm nd-basic-lab-lan1'
        }

        It 'verwijdert niets met -WhatIf' {
            $null = Remove-NetDeployLab -Name 'basic-lab' -WhatIf
            @($global:DockerCalls | Where-Object { $_ -like 'rm *' -or $_ -like 'network rm*' }).Count | Should -Be 0
        }
    }
}