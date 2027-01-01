# Integratietest: rolt de voorbeeldtopologie ECHT uit in Docker, test de connectiviteit
# en ruimt alles weer op. Docker Desktop moet draaien.
#
# Enkel deze test:     Invoke-Pester ./tests/Integration.Tests.ps1 -Output Detailed
# Alles behalve deze:  Invoke-Pester ./tests -ExcludeTag Integration

BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..' 'NetDeploy.psd1') -Force

    # Draait Docker? Zo niet, dan wordt de test overgeslagen in plaats van te falen.
    $null = docker version --format '{{.Server.Version}}' 2>&1
    $script:DockerAvailable = ($LASTEXITCODE -eq 0)

    # Kopie van het voorbeeld met een eigen labnaam, zodat de test nooit botst met jouw eigen lab
    $example = Get-Content (Join-Path $PSScriptRoot '..' 'examples' 'basic-two-routers.json') -Raw | ConvertFrom-Json
    $example.name = 'integration'
    $script:ConfigFile = Join-Path $TestDrive 'integration.json'
    $example | ConvertTo-Json -Depth 10 | Set-Content $script:ConfigFile
}

Describe 'Integratie: voorbeeldtopologie in echte Docker' -Tag 'Integration' {

    It 'deployt, test en ruimt de topologie volledig op' {
        if (-not $script:DockerAvailable) {
            Set-ItResult -Skipped -Because 'Docker draait niet'
            return
        }

        $r = Invoke-NetDeploy -ConfigPath $script:ConfigFile -Force -Cleanup `
            -LogDirectory (Join-Path $TestDrive 'logs') `
            -ReportPath (Join-Path $TestDrive 'rapport.html')

        # De run is geslaagd
        $r.ErrorMessage | Should -BeNullOrEmpty
        $r.Success      | Should -BeTrue
        $r.Stage        | Should -Be 'Klaar'

        # Alle drie de connectiviteitstesten kloppen met de verwachting
        @($r.Tests).Count | Should -Be 3
        @($r.Tests | Where-Object { -not $_.Passed }).Count | Should -Be 0

        # Ook de "mag niet bereiken"-test werkte echt
        $blocked = $r.Tests | Where-Object { $_.Source -eq 'PC1' -and $_.Target -eq 'Server1' }
        $blocked.Actual | Should -Be 'unreachable'

        # Er is een rapport
        Test-Path $r.ReportPath | Should -BeTrue

        # Na -Cleanup blijft er niets achter
        @(docker ps -aq --filter 'label=netdeploy.lab=integration').Count       | Should -Be 0
        @(docker network ls -q --filter 'label=netdeploy.lab=integration').Count | Should -Be 0
    }
}