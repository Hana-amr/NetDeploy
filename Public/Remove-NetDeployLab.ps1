function Remove-NetDeployLab {
    <#
    .SYNOPSIS
        Ruimt alle containers en netwerken van een NetDeploy-lab op.
    .DESCRIPTION
        Zoekt alles met het label 'netdeploy.lab=<naam>', dus enkel wat NetDeploy zelf
        aangemaakt heeft. Eerst de containers, dan de netwerken.
    .EXAMPLE
        Remove-NetDeployLab -Name basic-lab
    .EXAMPLE
        Remove-NetDeployLab -ConfigPath ./examples/basic-two-routers.json -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Name')]
    param(
        [Parameter(Mandatory, ParameterSetName = 'Name')]
        [string] $Name,

        [Parameter(Mandatory, ParameterSetName = 'Config')]
        [string] $ConfigPath
    )

    if ($PSCmdlet.ParameterSetName -eq 'Config') {
        $Name = (Import-NetDeployConfig -Path $ConfigPath).name
    }

    $filter = "label=netdeploy.lab=$Name"
    $removed = [pscustomobject]@{ Lab = $Name; Containers = @(); Networks = @() }

    # 1. Containers (eerst, anders kunnen de netwerken niet weg)
    $containerList = (Invoke-Docker -Arguments @('ps', '-a', '--filter', $filter, '--format', '{{.Names}}')).Output
    $containers = @($containerList -split "`n" | Where-Object { $_ })

    foreach ($c in $containers) {
        if ($PSCmdlet.ShouldProcess($c, 'Container verwijderen')) {
            $result = Invoke-Docker -Arguments @('rm', '-f', $c)
            if ($result.Success) {
                $removed.Containers += $c
                Write-Log "Container '$c' verwijderd"
            }
            else {
                Write-Log "Container '$c' kon niet verwijderd worden: $($result.Output)" -Level Warning
            }
        }
    }

    # 2. Netwerken
    $networkList = (Invoke-Docker -Arguments @('network', 'ls', '--filter', $filter, '--format', '{{.Name}}')).Output
    $networks = @($networkList -split "`n" | Where-Object { $_ })

    foreach ($n in $networks) {
        if ($PSCmdlet.ShouldProcess($n, 'Netwerk verwijderen')) {
            $result = Invoke-Docker -Arguments @('network', 'rm', $n)
            if ($result.Success) {
                $removed.Networks += $n
                Write-Log "Netwerk '$n' verwijderd"
            }
            else {
                Write-Log "Netwerk '$n' kon niet verwijderd worden: $($result.Output)" -Level Warning
            }
        }
    }

    if ($containers.Count -eq 0 -and $networks.Count -eq 0) {
        Write-Log "Geen resources gevonden voor lab '$Name'."
    }

    return $removed
}