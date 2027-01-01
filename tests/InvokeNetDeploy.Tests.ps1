# Tests voor het hoofdcommando Invoke-NetDeploy.
# De fases zelf worden gemockt: we testen de volgorde, het stoppen bij fouten en de rollback.

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..' 'NetDeploy.psd1') -Force
    $script:Example = Join-Path $PSScriptRoot '..' 'examples' 'basic-two-routers.json'
    $script:Invalid = Join-Path $PSScriptRoot '..' 'examples' 'invalid-config.json'
}

Describe 'Invoke-NetDeploy (met gemockte fases)' {

    BeforeEach {
        # Standaard: elke fase lukt
        Mock -ModuleName NetDeploy Write-Log { }
        Mock -ModuleName NetDeploy Test-Prerequisite { [pscustomobject]@{ Check = 'Docker daemon'; Passed = $true; Message = 'OK' } }
        Mock -ModuleName NetDeploy Invoke-LabDeployment { }
        Mock -ModuleName NetDeploy Set-LabRouting { }
        Mock -ModuleName NetDeploy Invoke-ConnectivityTest {
            [pscustomobject]@{ Source = 'PC1'; Target = 'PC2'; TargetIp = '10.10.2.10'; Expected = 'reachable'; Actual = 'reachable'; Passed = $true; Output = '' }
        }
        Mock -ModuleName NetDeploy Remove-NetDeployLab { }

        # Logs en rapport in de tijdelijke map van Pester, niet in het project
        $script:Params = @{
            LogDirectory = (Join-Path $TestDrive 'logs')
            ReportPath   = (Join-Path $TestDrive 'rapport.html')
        }
    }

    Context 'Geslaagde run' {
        It 'doorloopt alle fases en maakt een rapport' {
            $r = Invoke-NetDeploy -ConfigPath $script:Example @script:Params
            $r.Success | Should -BeTrue
            $r.Stage   | Should -Be 'Klaar'
            Test-Path $r.ReportPath | Should -BeTrue
            Should -Invoke -ModuleName NetDeploy Invoke-LabDeployment -Times 1 -Exactly
            Should -Invoke -ModuleName NetDeploy Set-LabRouting -Times 1 -Exactly
            Should -Invoke -ModuleName NetDeploy Invoke-ConnectivityTest -Times 1 -Exactly
        }

        It 'valideert enkel met -ValidateOnly, zonder Docker' {
            $r = Invoke-NetDeploy -ConfigPath $script:Example -ValidateOnly @script:Params
            $r.Success | Should -BeTrue
            Should -Invoke -ModuleName NetDeploy Test-Prerequisite -Times 0 -Exactly
            Should -Invoke -ModuleName NetDeploy Invoke-LabDeployment -Times 0 -Exactly
        }
    }

    Context 'Stoppen bij fouten' {
        It 'stopt bij een onbestaand bestand, met toch een rapport' {
            $r = Invoke-NetDeploy -ConfigPath (Join-Path $TestDrive 'bestaat-niet.json') @script:Params
            $r.Success | Should -BeFalse
            $r.Stage   | Should -Be 'Inlezen'
            Test-Path $r.ReportPath | Should -BeTrue
        }

        It 'stopt bij validatiefouten en deployt niets' {
            $r = Invoke-NetDeploy -ConfigPath $script:Invalid @script:Params
            $r.Success      | Should -BeFalse
            $r.Stage        | Should -Be 'Validatie'
            $r.ErrorMessage | Should -BeLike '*niets gedeployed*'
            Should -Invoke -ModuleName NetDeploy Test-Prerequisite -Times 0 -Exactly
            Should -Invoke -ModuleName NetDeploy Invoke-LabDeployment -Times 0 -Exactly
        }

        It 'stopt als de preflight faalt en deployt niets' {
            Mock -ModuleName NetDeploy Test-Prerequisite {
                [pscustomobject]@{ Check = 'Docker daemon'; Passed = $false; Message = 'Docker draait niet' }
            }
            $r = Invoke-NetDeploy -ConfigPath $script:Example @script:Params
            $r.Success      | Should -BeFalse
            $r.Stage        | Should -Be 'Preflight'
            $r.ErrorMessage | Should -BeLike '*Docker draait niet*'
            Should -Invoke -ModuleName NetDeploy Invoke-LabDeployment -Times 0 -Exactly
        }

        It 'markeert de run als mislukt als een connectiviteitstest niet klopt' {
            Mock -ModuleName NetDeploy Invoke-ConnectivityTest {
                [pscustomobject]@{ Source = 'PC1'; Target = 'Server1'; TargetIp = '10.10.3.10'; Expected = 'reachable'; Actual = 'unreachable'; Passed = $false; Output = '' }
            }
            $r = Invoke-NetDeploy -ConfigPath $script:Example @script:Params
            $r.Success | Should -BeFalse
            $r.Stage   | Should -Be 'Klaar'
        }
    }

    Context 'Rollback' {
        It 'ruimt het lab op als de deployment faalt' {
            Mock -ModuleName NetDeploy Invoke-LabDeployment { throw 'Pool overlaps' }
            $r = Invoke-NetDeploy -ConfigPath $script:Example @script:Params
            $r.Success      | Should -BeFalse
            $r.Stage        | Should -Be 'Deployment'
            $r.ErrorMessage | Should -BeLike '*Pool overlaps*'
            Should -Invoke -ModuleName NetDeploy Remove-NetDeployLab -Times 1 -Exactly
        }

        It 'ruimt het lab op als de routing faalt' {
            Mock -ModuleName NetDeploy Set-LabRouting { throw 'Operation not permitted' }
            $r = Invoke-NetDeploy -ConfigPath $script:Example @script:Params
            $r.Stage | Should -Be 'Configuratie'
            Should -Invoke -ModuleName NetDeploy Remove-NetDeployLab -Times 1 -Exactly
        }

        It 'laat het lab staan met -NoRollback' {
            Mock -ModuleName NetDeploy Invoke-LabDeployment { throw 'Pool overlaps' }
            $r = Invoke-NetDeploy -ConfigPath $script:Example -NoRollback @script:Params
            $r.Success | Should -BeFalse
            Should -Invoke -ModuleName NetDeploy Remove-NetDeployLab -Times 0 -Exactly
        }
    }

    Context 'Opties -Force en -SkipTests' {
        It 'ruimt met -Force eerst een bestaand lab op' {
            $null = Invoke-NetDeploy -ConfigPath $script:Example -Force @script:Params
            Should -Invoke -ModuleName NetDeploy Remove-NetDeployLab -Times 1 -Exactly
        }

        It 'voert met -SkipTests geen connectiviteitstesten uit' {
            $r = Invoke-NetDeploy -ConfigPath $script:Example -SkipTests @script:Params
            $r.Success | Should -BeTrue
            Should -Invoke -ModuleName NetDeploy Invoke-ConnectivityTest -Times 0 -Exactly
        }
    }
}