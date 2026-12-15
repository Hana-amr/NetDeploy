# NetDeploy: Onderzoek en experimenten

## Experiment 1: NET_ADMIN en IP-forwarding (03/12/2026)

**Doel:** nagaan of containers routes mogen aanpassen en hoe IP-forwarding werkt
(tip van de docent: test vroeg of containers de nodige rechten hebben).

**Image:** `nicolaka/netshoot`

| Test | Commando | Resultaat |
|---|---|---|
| Route zonder NET_ADMIN | `docker run --rm nicolaka/netshoot ip route add 10.99.0.0/24 dev lo` | `RTNETLINK answers: Operation not permitted` |
| Route met NET_ADMIN | `docker run --rm --cap-add NET_ADMIN nicolaka/netshoot sh -c "ip route add 10.99.0.0/24 dev lo && ip route"` | Route toegevoegd |
| Forwarding standaard | `docker run --rm nicolaka/netshoot cat /proc/sys/net/ipv4/ip_forward` | `1` |
| Forwarding aanzetten in container | `docker run --rm --cap-add NET_ADMIN nicolaka/netshoot sysctl -w net.ipv4.ip_forward=1` | `Read-only file system` |
| Forwarding via `--sysctl` | `docker run --rm --sysctl net.ipv4.ip_forward=1 nicolaka/netshoot cat /proc/sys/net/ipv4/ip_forward` | `1` |

**Conclusies**
- Alle containers (routers en hosts) krijgen `--cap-add NET_ADMIN`, anders kunnen ze geen routes of gateway instellen.
- IP-forwarding kan niet achteraf via `docker exec` aangezet worden, omdat `/proc/sys` read-only is.
  Het moet bij het aanmaken via `--sysctl net.ipv4.ip_forward=1`.
- Bij Docker Desktop stond forwarding standaard al op `1`, maar dat hangt af van de omgeving.
  NetDeploy zet het daarom altijd expliciet aan bij routers.
- Docker gebruikt het `.1`-adres van een subnet als gateway (`default via 172.17.0.1`).
  Routers en hosts mogen dat adres dus niet krijgen.