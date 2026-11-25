# Taux de cache CloudFront (sprint 11 · G3)

Source : workflow `preuves`, résumé du run et artefact `preuves-<scénario>-<run>`. Tableaux copiés tels quels depuis les journaux des runs.

## Run #2

### Preuve : taux de cache CloudFront des ressources statiques — 2026-11-25 12:59 UTC — bee6f1c4157d770023a611c8e614aeaa3a0f498c

| Mesure | Valeur |
|---|---|
| x-cache « Hit from cloudfront » (50 requêtes sur /static/style.css) | 50/50 (100 %) |
| Exemple d'en-têtes | cache-control: public, max-age=86400 x-cache: Hit from cloudfront age: 7180  |
| CacheHitRate CloudFront (us-east-1, dernière heure) | 1 % |
| Note | le portail lui-même n'est pas mis en cache (dynamique) ; seul /static/* l'est |

**Objectif : > 80 % sur les ressources statiques — atteint**

Le taux `CacheHitRate` de CloudWatch (1 %) porte sur toutes les requêtes de la distribution, y compris les pages dynamiques non mises en cache. L'objectif de l'énoncé vise les ressources statiques : c'est la mesure par l'en-tête `x-cache`.
