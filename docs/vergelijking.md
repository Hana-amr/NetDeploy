# NetDeploy – Vergelijking met Docker Compose en Containerlab
 
NetDeploy gebruikt dezelfde bouwstenen als Docker Compose (Docker-netwerken en -containers) en heeft
hetzelfde doel als Containerlab (een netwerklab opbouwen uit een beschrijving). Het verschil zit in wat
er **vóór** en **na** de deployment gebeurt: NetDeploy controleert de topologie inhoudelijk, configureert
de routing zelf en test of het netwerk werkt zoals ontworpen.
 
| | Docker Compose | Containerlab | NetDeploy |
|---|---|---|---|
| Bedoeld voor | applicaties met meerdere containers | netwerklabs met (virtuele) netwerkapparaten | netwerklabs met Linux-routers, om routing te leren en te testen |
| Beschrijving | YAML (`compose.yaml`) | YAML (`*.clab.yml`) | JSON |
| Vaste IP-adressen | ja (`ipv4_address`) | ja (`ipv4` per interface, o.a. voor Linux-containers) | ja |
| Controle vóór de deployment | geldigheid van het bestand (`docker compose config`) | JSON-schema voor de editor | 14 inhoudelijke controles: overlappende subnetten, IP's buiten hun subnet, dubbele IP's, gateways, next hops, ... |
| Routing instellen | zelf, met commando's in `post_start`-hooks of scripts | zelf, met `exec`-commando's of een startup-config per node | automatisch, uit `routes` en `gateway` in de JSON |
| Verwachte connectiviteit | niet te beschrijven; enkel een healthcheck per container | niet te beschrijven; enkel een healthcheck per container | `tests` met `reachable` of `unreachable`, automatisch uitgevoerd en vergeleken |
| Netwerkapparaten | elk image | veel netwerkbesturingssystemen (Nokia SR Linux, Arista cEOS, Cisco, Juniper, ...) en Linux-containers | enkel Linux-containers |
| Verbindingen | Docker-netwerken | point-to-point links (veth-paren) | Docker bridge-netwerken |
| Platform | Docker | Linux; Windows via WSL | Windows met Docker Desktop en PowerShell 7 (getest) |
 
### Wat NetDeploy toevoegt
 
1. **Fouten vinden vóór er iets gedeployed wordt.** Compose en Containerlab controleren of het bestand
   juist opgebouwd is, maar niet of de netwerkconfiguratie logisch klopt. Een overlappend subnet merk je
   daar pas wanneer Docker het netwerk weigert (`Pool overlaps ...`). Een host buiten zijn subnet of een
   route naar een onbestaande next hop merk je pas bij het testen. NetDeploy weigert zo'n topologie meteen,
   met een duidelijke foutmelding per probleem.
2. **Verwachte connectiviteit is deel van de beschrijving.** In NetDeploy staat in het JSON-bestand niet
   alleen hoe het netwerk eruitziet, maar ook wat moet werken en wat niet mag werken. Een verwachte
   `unreachable` die echt onbereikbaar is, is een geslaagde test. Compose en Containerlab kennen alleen een
   healthcheck per container: die zegt of één container gezond is, niet of het verkeer tussen twee netwerken
   de juiste weg volgt.
3. **Routing zonder zelf commando's te schrijven.** Bij Compose en Containerlab schrijf je de `ip route`-
   commando's zelf. NetDeploy leidt ze af uit de routes en gateways in de JSON, zet IP-forwarding aan op de
   routers en verwijdert de default route van Docker, zodat het verkeer echt via de routers loopt.
4. **Een resultaat dat je kunt bewaren en tonen.** Elke run levert een logbestand en een HTML-rapport op,
   ook als de run mislukt. Loopt de deployment halverwege mis, dan wordt het halve lab automatisch opgeruimd.
 
### Waar de andere tools sterker zijn
 
- **Containerlab** ondersteunt echte netwerkbesturingssystemen van verschillende fabrikanten, point-to-point
  links en veel meer soorten verbindingen. Voor labs met Cisco- of Arista-apparaten is het de betere keuze.
- **Docker Compose** is de standaard om applicaties met meerdere containers te beschrijven en wordt breed
  gebruikt. 
- NetDeploy ondersteunt enkel IPv4, statische routing en Linux-containers, op één machine.
 
### Conclusie
 
NetDeploy vervangt Docker Compose en Containerlab niet. Het voegt een laag toe die zij niet hebben:
**valideren vóór de deployment en testen erna**, op basis van één beschrijving van wat het netwerk moet doen.
Een mogelijke uitbreiding is om die validatie en testen ook te gebruiken voor labs die met Containerlab
uitgerold worden.
 
**Bronnen bij deze vergelijking**
- [Docker Compose: networks (ipam)](https://docs.docker.com/reference/compose-file/networks/)
- [Docker Compose: networking, vaste IP-adressen](https://docs.docker.com/compose/how-tos/networking/)
- [Docker Compose: lifecycle hooks](https://docs.docker.com/compose/how-tos/lifecycle/)
- [docker compose config](https://docs.docker.com/reference/cli/docker/compose/config/)
- [Containerlab: topology definition](https://containerlab.dev/manual/topo-def-file/)
- [Containerlab: nodes (`exec`, startup-config, healthcheck)](https://containerlab.dev/manual/nodes/)
- [Containerlab: kinds](https://containerlab.dev/manual/kinds/)
- [Containerlab: installatie](https://containerlab.dev/install/)