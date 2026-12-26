# Rapport: maakt een HTML-rapport met validatie-, deployment- en connectiviteitsresultaten.

function ConvertTo-HtmlText {
    # Maakt tekst veilig voor HTML (< wordt &lt; enz.)
    param($Value)
    if ($null -eq $Value) { return '' }
    return [System.Net.WebUtility]::HtmlEncode([string]$Value)
}

function ConvertTo-HtmlTable {
    # Bouwt een HTML-tabel. Rijen met Passed = $false krijgen een rode achtergrond.
    param(
        [object[]] $Rows,
        [string[]] $Columns,
        [hashtable] $Headers = @{},
        [string] $EmptyText = 'Niet uitgevoerd.'
    )

    $Rows = @($Rows | Where-Object { $null -ne $_ })
    if ($Rows.Count -eq 0) {
        return "<p class='muted'>$(ConvertTo-HtmlText $EmptyText)</p>"
    }

    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.Append('<table><thead><tr>')
    foreach ($col in $Columns) {
        $label = if ($Headers.ContainsKey($col)) { $Headers[$col] } else { $col }
        [void]$sb.Append("<th>$(ConvertTo-HtmlText $label)</th>")
    }
    [void]$sb.Append('</tr></thead><tbody>')

    foreach ($row in $Rows) {
        $class = if ($row.PSObject.Properties['Passed'] -and -not $row.Passed) { " class='fail'" } else { '' }
        [void]$sb.Append("<tr$class>")
        foreach ($col in $Columns) {
            if ($col -eq 'Passed') {
                $cell = if ($row.Passed) { "<span class='badge ok'>Geslaagd</span>" } else { "<span class='badge nok'>Mislukt</span>" }
            }
            else {
                $cell = ConvertTo-HtmlText $row.$col
            }
            [void]$sb.Append("<td>$cell</td>")
        }
        [void]$sb.Append('</tr>')
    }
    [void]$sb.Append('</tbody></table>')
    return $sb.ToString()
}

function Get-SectionStatus {
    # Samenvatting voor een kaart bovenaan: niet uitgevoerd / x geslaagd / x fout(en).
    param([object[]] $Rows)

    $Rows = @($Rows | Where-Object { $null -ne $_ })
    if ($Rows.Count -eq 0) { return @{ Class = 'skip'; Text = 'Niet uitgevoerd' } }

    $failed = @($Rows | Where-Object { -not $_.Passed }).Count
    if ($failed -gt 0) { return @{ Class = 'nok'; Text = "$failed fout(en)" } }
    return @{ Class = 'ok'; Text = "$($Rows.Count) geslaagd" }
}

function New-HtmlReport {
    # Schrijft het rapport naar $Path. $Run bevat alle resultaten van een run.
    param(
        [Parameter(Mandatory)] [string] $Path,
        [Parameter(Mandatory)] $Run
    )

    $config  = $Run.Config
    $labName = if ($config -and $config.name) { $config.name } else { '(onbekend)' }

    # --- Gegevens per sectie --------------------------------------------------
    $validationRows = @($Run.Validation) + @($Run.Preflight)
    $deployRows     = @($Run.State.Networks) + @($Run.State.Containers) + @($Run.State.Routing)

    $valStatus  = Get-SectionStatus -Rows $validationRows
    $depStatus  = Get-SectionStatus -Rows $deployRows
    $testStatus = Get-SectionStatus -Rows $Run.Tests
    $overall    = if ($Run.Success) { @{ Class = 'ok'; Text = 'GESLAAGD' } } else { @{ Class = 'nok'; Text = 'MISLUKT' } }

    # --- Topologie-overzicht --------------------------------------------------
    $topology = @()
    if ($config) {
        foreach ($n in $config.networks) {
            $topology += [pscustomobject]@{ Type = 'Netwerk'; Name = $n.name; Details = $n.subnet }
        }
        foreach ($r in $config.routers) {
            $ifaces = ($r.interfaces | ForEach-Object { "$($_.network): $($_.ip)" }) -join ' | '
            $topology += [pscustomobject]@{ Type = 'Router'; Name = $r.name; Details = $ifaces }
        }
        foreach ($h in $config.hosts) {
            $topology += [pscustomobject]@{ Type = 'Host'; Name = $h.name; Details = "$($h.network): $($h.ip), gateway $($h.gateway)" }
        }
    }

    # --- Verschillen tussen verwacht en werkelijk -----------------------------
    $failedTests = @($Run.Tests | Where-Object { $_ -and -not $_.Passed })
    if ($failedTests.Count -gt 0) {
        $diffHtml = ConvertTo-HtmlTable -Rows $failedTests -Columns @('Source', 'Target', 'TargetIp', 'Expected', 'Actual', 'Output') `
            -Headers @{ Source = 'Bron'; Target = 'Doel'; TargetIp = 'Doel-IP'; Expected = 'Verwacht'; Actual = 'Werkelijk'; Output = 'Ping-uitvoer' }
    }
    elseif (@($Run.Tests).Count -gt 0) {
        $diffHtml = "<p class='muted'>Geen verschillen: alle resultaten komen overeen met de verwachtingen.</p>"
    }
    else {
        $diffHtml = "<p class='muted'>Niet uitgevoerd.</p>"
    }

    $errorHtml = if ($Run.ErrorMessage) { "<div class='error'><strong>Fout:</strong> $(ConvertTo-HtmlText $Run.ErrorMessage)</div>" } else { '' }
    $duration  = if ($Run.End -and $Run.Start) { '{0:N1} s' -f ($Run.End - $Run.Start).TotalSeconds } else { '-' }

    # --- De pagina ------------------------------------------------------------
    $html = @"
<!DOCTYPE html>
<html lang="nl">
<head>
<meta charset="utf-8">
<title>NetDeploy-rapport – $(ConvertTo-HtmlText $labName)</title>
<style>
  body { font-family: "Segoe UI", system-ui, sans-serif; margin: 0; background: #f6f7f9; color: #1f2328; }
  header { background: #1f2a44; color: #fff; padding: 24px 40px; }
  header h1 { margin: 0 0 6px; font-size: 24px; }
  header .meta { opacity: .8; font-size: 14px; }
  main { padding: 24px 40px 48px; max-width: 1200px; }
  .cards { display: grid; grid-template-columns: repeat(4, 1fr); gap: 16px; margin-bottom: 24px; }
  .card { background: #fff; border: 1px solid #e3e5e8; border-radius: 8px; padding: 16px; }
  .card h3 { margin: 0 0 8px; font-size: 13px; text-transform: uppercase; color: #57606a; }
  .card .value { font-size: 20px; font-weight: 600; }
  .ok .value { color: #1a7f37; } .nok .value { color: #c62828; } .skip .value { color: #6b7280; }
  section { background: #fff; border: 1px solid #e3e5e8; border-radius: 8px; padding: 20px; margin-bottom: 20px; }
  section h2 { margin: 0 0 12px; font-size: 18px; }
  section h3 { font-size: 15px; margin: 18px 0 8px; }
  table { border-collapse: collapse; width: 100%; font-size: 14px; }
  th, td { text-align: left; padding: 8px 10px; border-bottom: 1px solid #e3e5e8; vertical-align: top; }
  th { background: #f3f4f6; }
  tr.fail td { background: #fdecea; }
  .badge { padding: 2px 8px; border-radius: 10px; font-size: 12px; font-weight: 600; }
  .badge.ok { background: #e6f4ea; color: #1a7f37; } .badge.nok { background: #fdecea; color: #c62828; }
  .muted { color: #6b7280; }
  .error { background: #fdecea; color: #c62828; padding: 12px 16px; border-radius: 6px; margin-bottom: 20px; white-space: pre-wrap; }
</style>
</head>
<body>
<header>
  <h1>NetDeploy-rapport: $(ConvertTo-HtmlText $labName)</h1>
  <div class="meta">Gestart: $(if ($Run.Start) { $Run.Start.ToString('dd/MM/yyyy HH:mm:ss') }) · Duur: $duration · Log: $(ConvertTo-HtmlText $Run.LogPath)</div>
</header>
<main>
  <div class="cards">
    <div class="card $($overall.Class)"><h3>Resultaat</h3><div class="value">$($overall.Text)</div></div>
    <div class="card $($valStatus.Class)"><h3>Validatie</h3><div class="value">$($valStatus.Text)</div></div>
    <div class="card $($depStatus.Class)"><h3>Deployment</h3><div class="value">$($depStatus.Text)</div></div>
    <div class="card $($testStatus.Class)"><h3>Connectiviteit</h3><div class="value">$($testStatus.Text)</div></div>
  </div>
  $errorHtml
  <section>
    <h2>Topologie</h2>
    $(ConvertTo-HtmlTable -Rows $topology -Columns @('Type', 'Name', 'Details') -Headers @{ Name = 'Naam' })
  </section>
  <section>
    <h2>Validatieresultaten</h2>
    $(ConvertTo-HtmlTable -Rows $validationRows -Columns @('Check', 'Passed', 'Message') -Headers @{ Check = 'Controle'; Passed = 'Status'; Message = 'Details' })
  </section>
  <section>
    <h2>Deploymentresultaten</h2>
    <h3>Netwerken</h3>
    $(ConvertTo-HtmlTable -Rows $Run.State.Networks -Columns @('Name', 'DockerName', 'Subnet', 'Passed') -Headers @{ Name = 'Netwerk'; DockerName = 'Docker-naam'; Passed = 'Status' })
    <h3>Containers</h3>
    $(ConvertTo-HtmlTable -Rows $Run.State.Containers -Columns @('Name', 'Role', 'Interfaces', 'Passed') -Headers @{ Name = 'Node'; Role = 'Rol'; Passed = 'Status' })
    <h3>Routing</h3>
    $(ConvertTo-HtmlTable -Rows $Run.State.Routing -Columns @('Node', 'Action', 'Passed') -Headers @{ Action = 'Actie'; Passed = 'Status' })
  </section>
  <section>
    <h2>Connectiviteit</h2>
    $(ConvertTo-HtmlTable -Rows $Run.Tests -Columns @('Source', 'Target', 'TargetIp', 'Expected', 'Actual', 'Passed') -Headers @{ Source = 'Bron'; Target = 'Doel'; TargetIp = 'Doel-IP'; Expected = 'Verwacht'; Actual = 'Werkelijk'; Passed = 'Status' })
    <h3>Verschillen tussen verwachte en werkelijke resultaten</h3>
    $diffHtml
  </section>
</main>
</body>
</html>
"@

    # --- Wegschrijven ---------------------------------------------------------
    $dir = Split-Path -Parent $Path
    if ($dir -and -not (Test-Path -LiteralPath $dir)) {
        New-Item -ItemType Directory -Path $dir -Force | Out-Null
    }
    Set-Content -LiteralPath $Path -Value $html -Encoding utf8
    return (Resolve-Path -LiteralPath $Path).Path
}