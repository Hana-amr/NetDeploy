# Tester: voert ping-testen uit en vergelijkt ze met de verwachtingen uit de JSON.

function Resolve-TestTarget {
    # Bepaalt het IP dat gepingd wordt: targetIp > IP van de host > eerste interface van de router.
    param($Config, $Test)

    if ($Test.targetIp) { return $Test.targetIp }

    $h = $Config.hosts | Where-Object name -eq $Test.target | Select-Object -First 1
    if ($h) { return $h.ip }

    $r = $Config.routers | Where-Object name -eq $Test.target | Select-Object -First 1
    if ($r) { return @($r.interfaces)[0].ip }

    return $null
}

function Invoke-ConnectivityTest {
    # Testfase: ping vanuit de broncontainer en vergelijk met de verwachting.
    param(
        [Parameter(Mandatory)] $Config,
        [ValidateRange(1, 10)] [int] $PingCount = 2,
        [ValidateRange(1, 10)] [int] $TimeoutSeconds = 1
    )

    foreach ($test in $Config.tests) {
        $targetIp    = Resolve-TestTarget -Config $Config -Test $test
        $targetLabel = if ($test.target) { $test.target } else { $test.targetIp }
        $container   = Get-ResourceName -Lab $Config.name -Name $test.source

        $ping   = Invoke-ContainerCommand -Container $container -Command @('ping', '-c', "$PingCount", '-W', "$TimeoutSeconds", $targetIp)
        $actual = if ($ping.Success) { 'reachable' } else { 'unreachable' }
        $passed = ($actual -eq $test.expect)

        $message = "$($test.source) -> $targetLabel ($targetIp): verwacht $($test.expect), werkelijk $actual"
        if ($passed) { Write-Log $message -Level Success } else { Write-Log $message -Level Error }

        [pscustomobject]@{
            Source   = $test.source
            Target   = $targetLabel
            TargetIp = $targetIp
            Expected = $test.expect
            Actual   = $actual
            Passed   = $passed
            Output   = $ping.Output
        }
    }
}