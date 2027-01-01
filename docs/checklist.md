# NetDeploy – Checklist

Overzicht van wat af is en wat nog moet.

## Fase 1 – Fundament (tegen vr 4/12)

- [x] GitHub-repo aangemaakt en gecloned
- [x] Mappenstructuur (`Public/`, `Private/`, `tests/`, `examples/`, `docs/`)
- [x] README (probleem, oplossing, planning)
- [x] checklist.md en development_log.md
- [x] JSON-formaat vastgelegd + `examples/basic-two-routers.json`
- [x] Handmatig experiment: container met en zonder `NET_ADMIN` → `ip route add` testen (tip docent)
- [x] Module-skelet: `NetDeploy.psd1` + `NetDeploy.psm1` laden zonder fouten 

## Fase 2 – Inlezen en valideren (tegen do 17/12)

- [x] Configuratieparser (`Import-NetDeployConfig`): bestand bestaat, geldige JSON, standaardwaarden
- [x] IP-hulpfuncties (IP ↔ getal, CIDR, binnen subnet, overlap)
- [x] Logger (logbestand + console)
- [x] Validator (`Test-NetDeployConfig`):
  - [x] Dubbele IP-adressen
  - [x] Overlappende subnetten
  - [x] Hosts buiten hun subnet
  - [x] Verwijzingen naar niet-bestaande netwerken
  - [x] Router verwijst naar niet-bestaand netwerk
  - [x] Dubbele IP-adressen op routerinterfaces
  - [x] Routerinterface buiten toegewezen subnet
  - [x] Ontbrekende interfaceconfiguratie
  - [x] Routes naar onbestaande next hops
  - [x] Geldige subnetnotatie
  - [x] Unieke namen voor netwerken, routers en hosts
  - [x] Netwerk-, broadcast- en Docker-gatewayadres geweigerd
  - [x] Host-gateway is een routerinterface in het eigen subnet
  - [x] Connectiviteitstesten geldig: bron, doel en verwachting (aanvulling) 
- [x] `examples/invalid-config.json` met bewuste fouten
- [x] Pester-tests voor parser, IP-hulpfuncties en validator

## Fase 3 – Deployen en routing (kerstvakantie)

- [x] Docker-wrapper (alle docker-commando's via één functie → mockbaar)
- [x] Preflight: Docker draait, image aanwezig, NET_ADMIN werkt, lab bestaat nog niet
- [x] Docker-netwerken aanmaken (subnet, gateway, label)
- [x] Router- en host-containers deployen en verbinden met de juiste netwerken
- [x] IP-adressen configureren (vaste IP's)
- [x] IP-forwarding activeren op routers
- [x] Statische routing via `docker exec`
- [x] Opruimen (`Remove-NetDeployLab`)
- [x] Pester-tests met gemockte Docker

## Fase 4 – Testen en rapporteren (kerstvakantie)

- [x] Connectiviteitstesten (ping) vergelijken met verwachte resultaten
- [x] HTML-rapport: validatie, deployment, connectiviteit, verschillen
- [x] `Invoke-NetDeploy`: één commando voor alle fases
- [x] Stoppen bij validatiefouten + rollback bij deploymentfouten
- [ ] Integratietest op een echte topologie
- [x] Pester-tests voor connectiviteitstesten, rapport en `Invoke-NetDeploy` (feedback docent)
- [x] Alle Pester-tests groen

## Fase 5 – Afwerking (tot vr 8/1, 23u59 deadline)

- [ ] Feedback van coaching 7/1 verwerkt
- [ ] README volledig (installatie, gebruik, JSON-formaat, ontwerpkeuzes)
- [ ] Release/tag `v1.0`
- [ ] Demo-scenario voor de verdediging uitgeschreven
- [ ] Verdediging voorbereid: elk onderdeel kunnen uitleggen (zie development_log)

## Extra's (enkel als het MVP af is)

- [ ] GitHub Actions: Pester-unittests automatisch bij elke push
- [ ] Geautomatiseerde controle van routingtabellen
- [ ] Complexere voorbeeldtopologie (3+ routers)
- [ ] Uitgebreidere rapportering met statistieken
- [ ] Netwerkdiagram genereren
- [ ] DNS-services binnen de topologie
- [ ] Dynamische routing (bv. FRR/OSPF)
