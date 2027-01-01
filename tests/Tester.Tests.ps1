# Tests voor de connectiviteitstesten, met een mock van Docker (geen echte ping).

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..' 'NetDeploy.psd1') -Force
    $script:Config = Import-NetDeployConfig -Path (Join-Path $PSScriptRoot '..' 'examples' 'basic-two-routers.json')
}

Describe 'Connectiviteitstesten (met mock-Docker)' {

    BeforeEach {
        $global:DockerCalls = [System.Collections.Generic.List[string]]::new()
        Mock -ModuleName NetDeploy Write-Log { }
    }

    AfterAll {
        Remove-Variable -Name DockerCalls -Scope Global -ErrorAction SilentlyContinue
    }

    Context 'Resolve-TestTarget: van naam naar IP' {
        It 'geeft het IP van een host' {
            InModuleScope NetDeploy -Parameters @{ Config = $script:Config } {
                param($Config)
                $test = [pscustomobject]@{ target = 'PC2'; targetIp = $null }
                Resolve-TestTarget -Config $Config -Test $test | Should -Be '10.10.2.10'
            }
        }
        It 'geeft de eerste interface van een router' {
            InModuleScope NetDeploy -Parameters @{ Config = $script:Config } {
                param($Config)
                $test = [pscustomobject]@{ target = 'R2'; targetIp = $null }
                Resolve-TestTarget -Config $Config -Test $test | Should -Be '10.10.2.254'
            }
        }
        It 'geeft voorrang aan targetIp' {
            InModuleScope NetDeploy -Parameters @{ Config = $script:Config } {
                param($Config)
                $test = [pscustomobject]@{ target = 'R2'; targetIp = '10.10.12.12' }
                Resolve-TestTarget -Config $Config -Test $test | Should -Be '10.10.12.12'
            }
        }
    }

    Context 'Invoke-ConnectivityTest: ping en vergelijking' {
        It 'voert ping uit vanuit de broncontainer naar het doel-IP' {
            Mock -ModuleName NetDeploy Invoke-Docker {
                $global:DockerCalls.Add($Arguments -join ' ')
                [pscustomobject]@{ ExitCode = 0; Success = $true; Output = '' }
            }
            InModuleScope NetDeploy -Parameters @{ Config = $script:Config } {
                param($Config)
                $null = Invoke-ConnectivityTest -Config $Config
            }
            $global:DockerCalls.Count | Should -Be 3
            $global:DockerCalls[0] | Should -Be 'exec nd-basic-lab-pc1 ping -c 2 -W 1 10.10.2.10'
        }

        It 'gebruikt de opgegeven PingCount en TimeoutSeconds' {
            Mock -ModuleName NetDeploy Invoke-Docker {
                $global:DockerCalls.Add($Arguments -join ' ')
                [pscustomobject]@{ ExitCode = 0; Success = $true; Output = '' }
            }
            InModuleScope NetDeploy -Parameters @{ Config = $script:Config } {
                param($Config)
                $null = Invoke-ConnectivityTest -Config $Config -PingCount 3 -TimeoutSeconds 2
            }
            $global:DockerCalls[0] | Should -BeLike '*ping -c 3 -W 2*'
        }

        It 'als elke ping lukt: reachable-testen slagen, de unreachable-test faalt' {
            Mock -ModuleName NetDeploy Invoke-Docker {
                [pscustomobject]@{ ExitCode = 0; Success = $true; Output = '2 received' }
            }
            InModuleScope NetDeploy -Parameters @{ Config = $script:Config } {
                param($Config)
                $results = @(Invoke-ConnectivityTest -Config $Config)
                $results[0].Actual | Should -Be 'reachable'
                $results[0].Passed | Should -BeTrue
                $results[2].Expected | Should -Be 'unreachable'
                $results[2].Actual   | Should -Be 'reachable'
                $results[2].Passed   | Should -BeFalse
            }
        }

        It 'als elke ping mislukt: de unreachable-test slaagt, reachable-testen falen' {
            Mock -ModuleName NetDeploy Invoke-Docker {
                [pscustomobject]@{ ExitCode = 1; Success = $false; Output = 'Destination Net Unreachable' }
            }
            InModuleScope NetDeploy -Parameters @{ Config = $script:Config } {
                param($Config)
                $results = @(Invoke-ConnectivityTest -Config $Config)
                $results[0].Actual | Should -Be 'unreachable'
                $results[0].Passed | Should -BeFalse
                $results[2].Passed | Should -BeTrue
            }
        }

        It 'bewaart de ping-uitvoer voor het rapport' {
            Mock -ModuleName NetDeploy Invoke-Docker {
                [pscustomobject]@{ ExitCode = 1; Success = $false; Output = 'Destination Net Unreachable' }
            }
            InModuleScope NetDeploy -Parameters @{ Config = $script:Config } {
                param($Config)
                $results = @(Invoke-ConnectivityTest -Config $Config)
                $results[2].Output | Should -BeLike '*Net Unreachable*'
            }
        }
    }
}