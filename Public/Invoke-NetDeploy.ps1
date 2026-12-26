function Invoke-NetDeploy {
    <#
    .SYNOPSIS
        Valideert, deployt, configureert en test een netwerktopologie en maakt een HTML-rapport.
    .DESCRIPTION
        Het centrale commando van NetDeploy. Doorloopt automatisch:
        inlezen, validatie, preflight, deployment, routing, connectiviteitstesten en rapport.
        Bij een fout tijdens de deployment of routing wordt het lab automatisch opgeruimd
        (rollback), tenzij -NoRollback gebruikt wordt. Er komt altijd een rapport.
    .PARAMETER ConfigPath
        Pad naar het JSON-configuratiebestand.
    .PARAMETER ValidateOnly
        Enkel valideren, niets deployen.
    .PARAMETER Cleanup
        Het lab na de testen meteen weer opruimen.
    .PARAMETER Force
        Een bestaand lab met dezelfde naam eerst opruimen.
    .EXAMPLE
        Invoke-NetDeploy -ConfigPath ./examples/basic-two-routers.json
    .EXAMPLE
        Invoke-NetDeploy -ConfigPath ./examples/invalid-config.json -ValidateOnly
    .EXAMPLE
        Invoke-NetDeploy -ConfigPath ./examples/basic-two-routers.json -Force -Cleanup
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string] $ConfigPath,

        [string] $ReportPath,
        [string] $LogDirectory = 'logs',

        [switch] $ValidateOnly,
        [switch] $SkipTests,
        [switch] $Cleanup,
        [switch] $Force,
        [switch] $NoRollback,
        [switch] $NoPull
    )

    # Alles over deze run, ook voor het rapport
    $run = [pscustomobject]@{
        Success      = $false
        Stage        = 'Inlezen'
        Start        = Get-Date
        End          = $null
        ConfigPath   = $ConfigPath
        LogPath      = Initialize-Log -Directory $LogDirectory
        ReportPath   = $null
        Config       = $null
        Validation   = @()
        Preflight    = @()
        State        = New-DeploymentState
        Tests        = @()
        ErrorMessage = $null
    }

    Write-Log "NetDeploy gestart met configuratie '$ConfigPath'"

    try {
        # --- 1. Inlezen -------------------------------------------------------
        $run.Config = Import-NetDeployConfig -Path $ConfigPath
        Write-Log "Configuratie ingelezen: lab '$($run.Config.name)'" -Level Success

        # --- 2. Validatie -----------------------------------------------------
        $run.Stage = 'Validatie'
        $run.Validation = @(Test-NetDeployConfig -Config $run.Config)
        $validationErrors = @($run.Validation | Where-Object { -not $_.Passed })
        foreach ($e in $validationErrors) {
            Write-Log "Validatie [$($e.Check)]: $($e.Message)" -Level Error
        }
        if ($validationErrors.Count -gt 0) {
            throw "Validatie mislukt: $($validationErrors.Count) fout(en). Er werd niets gedeployed."
        }
        Write-Log "Validatie geslaagd ($($run.Validation.Count) controles)" -Level Success

        if ($ValidateOnly) {
            Write-Log 'Enkel validatie gevraagd (-ValidateOnly): geen deployment'
            $run.Success = $true
            $run.Stage = 'Klaar'
        }
        else {
            # --- 3. Preflight -------------------------------------------------
            $run.Stage = 'Preflight'
            if ($Force) {
                Write-Log "Bestaand lab '$($run.Config.name)' wordt eerst opgeruimd (-Force)"
                $null = Remove-NetDeployLab -Name $run.Config.name
            }
            $run.Preflight = @(Test-Prerequisite -Config $run.Config -NoPull:$NoPull)
            $preflightErrors = @($run.Preflight | Where-Object { -not $_.Passed })
            foreach ($e in $preflightErrors) {
                Write-Log "Preflight [$($e.Check)]: $($e.Message)" -Level Error
            }
            if ($preflightErrors.Count -gt 0) {
                throw "Preflight mislukt: $($preflightErrors[0].Message)"
            }
            Write-Log 'Preflight geslaagd (Docker, images, NET_ADMIN)' -Level Success

            # --- 4 + 5. Deployment en routing, met rollback --------------------
            try {
                $run.Stage = 'Deployment'
                Invoke-LabDeployment -Config $run.Config -State $run.State

                $run.Stage = 'Configuratie'
                Set-LabRouting -Config $run.Config -State $run.State
            }
            catch {
                if (-not $NoRollback) {
                    Write-Log 'Fout tijdens deployment of routing: het lab wordt teruggedraaid (rollback)' -Level Warning
                    $null = Remove-NetDeployLab -Name $run.Config.name
                }
                throw
            }

            # --- 6. Connectiviteitstesten ------------------------------------
            $run.Stage = 'Testen'
            if ($SkipTests) {
                Write-Log 'Connectiviteitstesten overgeslagen (-SkipTests)' -Level Warning
            }
            else {
                $run.Tests = @(Invoke-ConnectivityTest -Config $run.Config)
            }

            $failedTests = @($run.Tests | Where-Object { -not $_.Passed })
            $run.Success = ($failedTests.Count -eq 0)
            if ($run.Tests.Count -gt 0) {
                $level = if ($run.Success) { 'Success' } else { 'Error' }
                Write-Log "Connectiviteit: $($run.Tests.Count - $failedTests.Count)/$($run.Tests.Count) testen geslaagd" -Level $level
            }
            $run.Stage = 'Klaar'
        }
    }
    catch {
        $run.Success = $false
        $run.ErrorMessage = "[$($run.Stage)] $($_.Exception.Message)"
        Write-Log $run.ErrorMessage -Level Error
    }
    finally {
        # --- Opruimen (optioneel) ---------------------------------------------
        $created = $run.State.Networks.Count + $run.State.Containers.Count
        if ($Cleanup -and $run.Config -and $created -gt 0) {
            Write-Log 'Lab wordt opgeruimd (-Cleanup)'
            $null = Remove-NetDeployLab -Name $run.Config.name
        }

        # --- 7. Rapport: altijd ---------------------------------------------
        $run.End = Get-Date
        if (-not $ReportPath) {
            $labName = if ($run.Config -and $run.Config.name) { $run.Config.name } else { 'onbekend' }
            $ReportPath = Join-Path 'reports' ('netdeploy-{0}-{1}.html' -f $labName, $run.Start.ToString('yyyyMMdd-HHmmss'))
        }
        try {
            $run.ReportPath = New-HtmlReport -Path $ReportPath -Run $run
            Write-Log "Rapport: $($run.ReportPath)"
        }
        catch {
            Write-Log "Rapport kon niet gemaakt worden: $($_.Exception.Message)" -Level Error
        }
        Write-Log "Log: $($run.LogPath)"

        if ($run.Success) { Write-Log 'NetDeploy GESLAAGD' -Level Success }
        else { Write-Log 'NetDeploy MISLUKT' -Level Error }
    }

    # Samenvatting teruggeven (handig voor scripts en tests)
    [pscustomobject]@{
        Success      = $run.Success
        Lab          = if ($run.Config) { $run.Config.name } else { $null }
        Stage        = $run.Stage
        ErrorMessage = $run.ErrorMessage
        ReportPath   = $run.ReportPath
        LogPath      = $run.LogPath
        Tests        = $run.Tests
    }
}