# Runbook — alarme `satom-vpn-<site>-tunnels-TM` (tunnel VPN tombé)

**Déclencheur** : `TunnelState` < 1 sur la connexion d'un site (au moins un des deux tunnels n'est plus UP) pendant 5 minutes. La statistique est `Minimum` : avec `Maximum`, la valeur reste à 1 tant qu'un tunnel tient, et l'alarme ne réagissait qu'à la perte des deux (constaté le 25.11, preuves #8). **Après une reconstruction** des stacks communes (`rto-dev`, déploiement neuf), les deux alarmes passent en ALARM faute de mesure, puis reviennent à OK quand les tunnels montent : 9 et 15 min le 25.11. C'est attendu ; n'agir que si l'état reste ALARM au-delà de 20 min. Le service n'est pas coupé tant que l'autre tunnel tient : BGP bascule seul.

## 1. Constater (2 min)

```bash
VPN=$(aws cloudformation describe-stacks --stack-name satom-commun-vpn-TM --query "Stacks[0].Outputs[?OutputKey=='VpnSiege'].OutputValue" --output text)
aws ec2 describe-vpn-connections --vpn-connection-ids "$VPN" --query 'VpnConnections[0].VgwTelemetry[].[OutsideIpAddress,Status,StatusMessage,AcceptedRouteCount]' --output table
```

## 2. Côté AWS (journaux IKE et BGP)

Groupe de journaux `/aws/vendedlogs/satom/prod/vpn-TM` (CloudWatch Logs Insights) :

```
fields @timestamp, @message | filter @message like /DOWN|failed|error|NO_PROPOSAL|AUTHENTICATION/ | sort @timestamp desc | limit 50
```

## 3. Côté site (routeur, par SSM, sans SSH)

```bash
aws ssm start-session --target <id du routeur>   # puis :
sudo swanctl --list-sas            # SA IKE et enfants : ESTABLISHED / INSTALLED ?
sudo vtysh -c 'show bgp summary'   # voisins 169.254.x.1 / .5 : Established ?
sudo journalctl -u strongswan --since -15min | tail -50
```

## 4. Rétablir

| Cause | Action |
|---|---|
| SA absente côté routeur | `sudo swanctl --initiate --child aws1` (ou `aws2`) |
| Clé partagée différente (AUTHENTICATION_FAILED) | la clé du secret `satom/vpn/<site>-tunnelN-TM-*` et celle du VPN divergent : redéployer la stack commune (pipeline), jamais de clé copiée à la main |
| BGP Idle, IKE UP | `sudo systemctl restart frr` |
| Routeur arrêté | redémarrer l'instance ; si elle est perdue, la pipeline la recrée (nouveau déploiement) |

## 5. Clore

L'alarme repasse OK d'elle-même (action OK vers le même sujet SNS). Noter dans le journal : heure de l'alarme, cause, heure du retour à 2/2.

## Redémarrage d'un routeur

Le script de démarrage est rejoué à chaque démarrage (cloud-init `scripts-user, always`) : interfaces de tunnel, strongSwan et FRR sont reconfigurés. Compter 2 à 5 minutes avant le retour à 2 tunnels sur 2. Journal : `/var/log/routeur-satom.log`.
