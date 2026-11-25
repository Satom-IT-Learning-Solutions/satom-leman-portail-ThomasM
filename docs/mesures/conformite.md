# Conformité (sprint 12 · G4)

Source : workflow `preuves`, résumé du run et artefact `preuves-<scénario>-<run>`. Tableaux copiés tels quels depuis les journaux des runs.

Le run #1 a montré que GuardDuty, Config et Security Hub sont inactifs dans le compte partagé : le score Security Hub n'est pas mesurable. La PR #28 a ajouté la mesure de remplacement par Checkov (ADR 0017).

## Run #7 (avec la mesure de remplacement)

### Preuve : conformité (GuardDuty, Security Hub CIS, Config) — 2026-11-25 14:15 UTC — c4d712ba8f7abed5b838b48f80434890fc122356

| Mesure | Valeur |
|---|---|
| GuardDuty (détecteurs dans la région) | 0 |
| Config (enregistreurs actifs) | 0 |
| Security Hub | non activé dans le compte partagé (activation réservée au propriétaire du compte, ADR 0017) : score du compte non mesurable |
| Checkov 3.4.6 sur templates/ (commit déployé) : réussis / échoués / exemptés | 199 / 0 / 18 |
| Score sur les contrôles appliqués | 100 % |
| Score en comptant les exemptions comme des échecs | 91,7 % |
| Exemptions déclarées dans les templates avec une justification | 40 sur 40 |
| exemption | CKV_AWS_103 · Ensure that Load Balancer Listener is using at least TLS v1.2 (1) |
| exemption | CKV_AWS_109 · Ensure IAM policies does not allow permissions management without constraints (1) |
| exemption | CKV_AWS_111 · Ensure IAM policies does not allow write access without constraints (1) |
| exemption | CKV_AWS_115 · Ensure that AWS Lambda function is configured for function-level concurrent execution limit (1) |
| exemption | CKV_AWS_116 · Ensure that AWS Lambda function is configured for a Dead Letter Queue(DLQ) (1) |
| exemption | CKV_AWS_117 · Ensure that AWS Lambda function is configured inside a VPC (1) |
| exemption | CKV_AWS_149 · Ensure that Secrets Manager secret is encrypted using KMS CMK (5) |
| exemption | CKV_AWS_173 · Check encryption settings for Lambda environment variable (1) |
| exemption | CKV_AWS_174 · Verify CloudFront Distribution Viewer Certificate is using TLS v1.2 or higher (1) |
| exemption | CKV_AWS_2 · Ensure ALB protocol is HTTPS (1) |
| exemption | CKV_AWS_68 · CloudFront Distribution should have WAF enabled (1) |
| exemption | CKV_AWS_86 · Ensure CloudFront Distribution has Access Logging enabled (1) |
| exemption | CKV_AWS_88 · EC2 instance should not have public IP. (1) |
| exemption | CKV_AWS_91 · Ensure the ELBv2 (Application/Network) has access logging enabled (1) |

**Objectif : score ≥ 90 %, exemptions comptées comme des échecs (mesure de remplacement, Security Hub absent) — atteint**

## Run #1 (premier constat)

### Preuve : conformité (GuardDuty, Security Hub CIS, Config) — 2026-11-25 12:46 UTC — bee6f1c4157d770023a611c8e614aeaa3a0f498c

| Mesure | Valeur |
|---|---|
| GuardDuty (détecteurs dans la région) | 0 |
| Config (enregistreurs actifs) | 0 |
| Security Hub | non activé dans le compte partagé (activation réservée au propriétaire du compte, ADR 0017) |

**Objectif : score ≥ 90 % (mesure impossible sans Security Hub) — NON atteint**
