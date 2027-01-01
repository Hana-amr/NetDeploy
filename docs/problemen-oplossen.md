# NetDeploy – Problemen oplossen
 
Veelvoorkomende meldingen en hoe je ze oplost. De preflight van `Invoke-NetDeploy` controleert de meeste van deze problemen al vóór er iets gedeployed wordt.
 
## Meldingen
 
| Melding | Oplossing |
|---|---|
| `Docker draait niet. Start Docker Desktop.` | Start Docker Desktop en wacht tot het draait. |
| `Er bestaat al een lab '<naam>'. Ruim het eerst op.` | `Remove-NetDeployLab -Name <naam>`, of voer opnieuw uit met `-Force`. |
| `Pool overlaps with other one on this address space` | Een ander Docker-netwerk gebruikt al dat subnet. Kies een ander subnet of verwijder dat netwerk. NetDeploy ruimt wat al aangemaakt was automatisch op. |
| `Image '...' kon niet gedownload worden` | Controleer je internetverbinding, of download het image vooraf met `docker pull`. |
| Het rapport opent als code | Open het in een browser in plaats van in een editor. |
 
## Zelf in een lab kijken
 
Voorbeeld voor het lab `basic-lab`:
```powershell
docker ps --filter label=netdeploy.lab=basic-lab           # de containers van het lab
docker exec nd-basic-lab-r1 ip route                       # routingtabel van R1
docker exec nd-basic-lab-pc1 ping -c 2 10.10.2.10          # ping van PC1 naar PC2
```
 
Terug naar de [README](../README.md).