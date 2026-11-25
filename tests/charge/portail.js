// Charge des conseillers sur le portail (sprint 09/13) : accueil, API et ressource statique.
// Seuils = SLO de l'énoncé : p95 < 500 ms, p99 < 1 s, taux d'erreur < 0,5 %.
// Débit volontairement sous la limite du WAF (3 000 requêtes / 5 min par adresse cliente) : 3 utilisateurs, 1 s de pause.
import http from 'k6/http';
import { check, sleep } from 'k6';

const CIBLE = __ENV.CIBLE;

export const options = {
  scenarios: {
    conseillers: { executor: 'constant-vus', vus: Number(__ENV.VUS || 3), duration: __ENV.DUREE || '2m' },
  },
  thresholds: {
    http_req_duration: ['p(95)<500', 'p(99)<1000'],
    http_req_failed: ['rate<0.005'],
  },
  summaryTrendStats: ['avg', 'med', 'p(95)', 'p(99)', 'max'],
};

export default function () {
  check(http.get(`${CIBLE}/`, { tags: { page: 'accueil' } }), { 'accueil 200': (r) => r.status === 200 });
  check(http.get(`${CIBLE}/api/sante`, { tags: { page: 'api' } }), { 'api 200': (r) => r.status === 200 });
  check(http.get(`${CIBLE}/static/style.css`, { tags: { page: 'statique' } }), { 'statique 200': (r) => r.status === 200 });
  sleep(1);
}
