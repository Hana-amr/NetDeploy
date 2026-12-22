# Deployer: maakt Docker-netwerken en (later) containers aan.

function New-DeploymentState {
    # Houdt bij wat er tijdens een run aangemaakt en geconfigureerd werd.
    [pscustomobject]@{
        Networks   = [System.Collections.Generic.List[object]]::new()
        Containers = [System.Collections.Generic.List[object]]::new()
        Routing    = [System.Collections.Generic.List[object]]::new()
    }
}

function New-LabNetwork {
    # Maakt per netwerk uit de configuratie een Docker bridge-netwerk aan.
    param(
        [Parameter(Mandatory)] $Config,
        [Parameter(Mandatory)] $State
    )

    foreach ($net in $Config.networks) {
        $dockerName = Get-ResourceName -Lab $Config.name -Name $net.name
        $gateway    = Get-DockerGateway $net.subnet

        $arguments = @(
            'network', 'create',
            '--driver', 'bridge',
            '--subnet', $net.subnet,
            '--gateway', $gateway,
            '--label', "netdeploy.lab=$($Config.name)",
            $dockerName
        )

        try {
            $null = Invoke-DockerChecked -Arguments $arguments
            $State.Networks.Add([pscustomobject]@{
                Name = $net.name; DockerName = $dockerName; Subnet = $net.subnet; Passed = $true; Message = 'Aangemaakt'
            })
            Write-Log "Netwerk '$($net.name)' aangemaakt ($($net.subnet))" -Level Success
        }
        catch {
            $State.Networks.Add([pscustomobject]@{
                Name = $net.name; DockerName = $dockerName; Subnet = $net.subnet; Passed = $false; Message = $_.Exception.Message
            })
            Write-Log "Netwerk '$($net.name)' kon niet aangemaakt worden" -Level Error
            throw
        }
    }
}