# Tests voor het HTML-rapport. Geen Docker nodig: we maken zelf een $run-object.

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..' 'NetDeploy.psd1') -Force
    $script:Config = Import-NetDeployConfig -Path (Join-Path $PSScriptRoot '..' 'examples' 'basic-two-routers.json')

    function New-TestRun {
        # Een nep-run met één geslaagd netwerk, één geslaagde en één mislukte test.
        param([bool] $Success = $true)
        [pscustomobject]@{
            Config       = $script:Config
            Validation   = @([pscustomobject]@{ Check = 'Overlappende subnetten'; Passed = $true; Message = 'OK' })
            Preflight    = @([pscustomobject]@{ Check = 'Docker daemon'; Passed = $true; Message = 'Docker Engine 29.9.2' })
            State        = [pscustomobject]@{
                Networks   = @([pscustomobject]@{ Name = 'lan1'; DockerName = 'nd-basic-lab-lan1'; Subnet = '10.10.1.0/24'; Passed = $true })
                Containers = @()
                Routing    = @()
            }
            Tests        = @(
                [pscustomobject]@{ Source = 'PC1'; Target = 'PC2'; TargetIp = '10.10.2.10'; Expected = 'reachable'; Actual = 'reachable'; Passed = $true; Output = '' }
                [pscustomobject]@{ Source = 'PC1'; Target = 'Server1'; TargetIp = '10.10.3.10'; Expected = 'reachable'; Actual = 'unreachable'; Passed = $false; Output = 'Destination Net Unreachable' }
            )
            Success      = $Success
            Start        = Get-Date '2027-01-01 20:30:00'
            End          = Get-Date '2027-01-01 20:30:15'
            ErrorMessage = $null
            LogPath      = 'logs/test.log'
        }
    }
}

Describe 'HTML-rapport' {

    It 'maakt het HTML-bestand en geeft het pad terug' {
        $path = Join-Path $TestDrive 'rapport.html'
        $result = InModuleScope NetDeploy -Parameters @{ Path = $path; Run = (New-TestRun) } {
            param($Path, $Run)
            New-HtmlReport -Path $Path -Run $Run
        }
        Test-Path $path | Should -BeTrue
        $result | Should -Be (Resolve-Path $path).Path
    }

    It 'maakt de map aan als die nog niet bestaat' {
        $path = Join-Path $TestDrive 'nieuwe-map' 'rapport.html'
        InModuleScope NetDeploy -Parameters @{ Path = $path; Run = (New-TestRun) } {
            param($Path, $Run)
            $null = New-HtmlReport -Path $Path -Run $Run
        }
        Test-Path $path | Should -BeTrue
    }

    It 'toont de labnaam en GESLAAGD bij een geslaagde run' {
        $path = Join-Path $TestDrive 'ok.html'
        InModuleScope NetDeploy -Parameters @{ Path = $path; Run = (New-TestRun -Success $true) } {
            param($Path, $Run)
            $null = New-HtmlReport -Path $Path -Run $Run
        }
        $html = Get-Content $path -Raw
        $html | Should -BeLike '*NetDeploy-rapport: basic-lab*'
        $html | Should -BeLike '*GESLAAGD*'
    }

    It 'toont MISLUKT, een rode rij en de verschillen met de ping-uitvoer' {
        $path = Join-Path $TestDrive 'fout.html'
        InModuleScope NetDeploy -Parameters @{ Path = $path; Run = (New-TestRun -Success $false) } {
            param($Path, $Run)
            $null = New-HtmlReport -Path $Path -Run $Run
        }
        $html = Get-Content $path -Raw
        $html | Should -BeLike '*MISLUKT*'
        $html | Should -BeLike "*class='fail'*"
        $html | Should -BeLike '*Ping-uitvoer*'
        $html | Should -BeLike '*Destination Net Unreachable*'
    }

    It 'toont "Niet uitgevoerd" als er geen resultaten zijn, zonder te crashen' {
        $path = Join-Path $TestDrive 'leeg.html'
        $run = [pscustomobject]@{ Config = $null; Success = $false; Start = (Get-Date); End = (Get-Date); LogPath = '' }
        InModuleScope NetDeploy -Parameters @{ Path = $path; Run = $run } {
            param($Path, $Run)
            $null = New-HtmlReport -Path $Path -Run $Run
        }
        $html = Get-Content $path -Raw
        $html | Should -BeLike '*Niet uitgevoerd*'
        $html | Should -BeLike '*(onbekend)*'
    }

    It 'maakt HTML-tekens in een foutmelding veilig' {
        $path = Join-Path $TestDrive 'veilig.html'
        $run = New-TestRun -Success $false
        $run.ErrorMessage = '<b>fout</b>'
        InModuleScope NetDeploy -Parameters @{ Path = $path; Run = $run } {
            param($Path, $Run)
            $null = New-HtmlReport -Path $Path -Run $Run
        }
        $html = Get-Content $path -Raw
        $html | Should -BeLike '*&lt;b&gt;fout&lt;/b&gt;*'
        $html | Should -Not -BeLike '*<b>fout</b>*'
    }

    It 'toont de startdatum als dag/maand/jaar' {
        $path = Join-Path $TestDrive 'datum.html'
        InModuleScope NetDeploy -Parameters @{ Path = $path; Run = (New-TestRun) } {
            param($Path, $Run)
            $null = New-HtmlReport -Path $Path -Run $Run
        }
        Get-Content $path -Raw | Should -BeLike '*Gestart: 01?01?2027 20:30:00*'
    }
}