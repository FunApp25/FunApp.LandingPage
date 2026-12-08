import { readdirSync, readFileSync } from 'node:fs';
import { resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

import {
  preflightProductionRelease,
  repositoryRoot,
  targets,
} from './check_production_worker.mjs';

// Pre-merge production-readiness gate. It only reads: Cloudflare GETs plus fixed
// SELECT/PRAGMA D1 queries, never writes, and never prints a variable or secret value.
export const productionAccountId = 'c50680194e3202b0ea168b83852020bd';
const zoneName = 'funapp.world';
const registrationWorker = targets['venue-interest-worker'].name;
const paymentWorker = targets['founding-friend-payment-worker'].name;
const migrationsDirectory = 'cloudflare/venue-interest-worker/migrations';
const api = 'https://api.cloudflare.com/client/v4';

async function call(fetchMetadata, env, path, body) {
  try {
    const response = await fetchMetadata(`${api}${path}`, {
      method: body === undefined ? 'GET' : 'POST',
      headers: {
        Authorization: `Bearer ${env.CLOUDFLARE_API_TOKEN}`,
        ...(body === undefined ? {} : { 'Content-Type': 'application/json' }),
      },
      body: body === undefined ? undefined : JSON.stringify(body),
      redirect: 'error',
      signal: AbortSignal.timeout(30_000),
    });
    const json = await response.json().catch(() => null);
    return { status: response.status, result: response.ok && json?.success === true ? json.result : undefined };
  } catch {
    return { status: 0 };
  }
}

/** Distinguishes a denied read from a missing resource without echoing provider bodies. */
function unreadable({ status }, what) {
  if (status === 401 || status === 403) return `Insufficient Cloudflare token permission to read ${what}`;
  return status === 404 ? `Missing in the deployment account: ${what}` : `Cannot read ${what}`;
}

/** Every table, index and trigger the migration files create, so the check cannot drift from them. */
export function requiredSchemaObjects(sql) {
  return [...sql.matchAll(/^\s*CREATE\s+(?:UNIQUE\s+)?(?:TABLE|INDEX|TRIGGER)\s+(?:IF\s+NOT\s+EXISTS\s+)?"?(\w+)"?/gim)]
    .map((match) => match[1]);
}

export async function checkProductionDatabase(env, fetchMetadata, root = repositoryRoot) {
  const { database } = targets['venue-interest-worker'];
  const base = `/accounts/${encodeURIComponent(env.CLOUDFLARE_ACCOUNT_ID)}/d1/database/${database.database_id}`;
  const info = await call(fetchMetadata, env, base);
  if (info.result === undefined) return [unreadable(info, 'production D1 database GROUPS_DB')];
  if (info.result.uuid !== database.database_id || info.result.name !== database.database_name) {
    return ['Production D1 database identity does not match the pinned binding'];
  }
  const blockers = [];
  const directory = resolve(root, migrationsDirectory);
  const files = readdirSync(directory).filter((name) => name.endsWith('.sql')).sort();
  const objects = files.flatMap((name) => requiredSchemaObjects(readFileSync(resolve(directory, name), 'utf8')));
  const query = async (sql, what) => {
    const response = await call(fetchMetadata, env, `${base}/query`, { sql });
    const rows = response.result?.[0]?.results;
    if (!Array.isArray(rows)) blockers.push(unreadable(response, what));
    return rows;
  };
  const ledger = await query('SELECT name FROM d1_migrations', 'the production D1 migration ledger');
  if (ledger !== undefined) {
    const applied = new Set(ledger.map((row) => row.name));
    const missing = files.filter((name) => !applied.has(name));
    if (missing.length > 0) blockers.push(`Production D1 migrations not applied: ${missing.join(', ')}`);
  }
  const schema = await query('SELECT name FROM sqlite_master', 'the production D1 schema');
  if (schema !== undefined) {
    const present = new Set(schema.map((row) => row.name));
    const missing = objects.filter((name) => !present.has(name));
    if (missing.length > 0) blockers.push(`Production D1 schema objects missing: ${missing.join(', ')}`);
  }
  const violations = await query('PRAGMA foreign_key_check', 'production D1 foreign-key integrity');
  if (violations?.length > 0) blockers.push('Production D1 has foreign-key violations');
  return blockers;
}

export async function checkProductionRoutes(env, fetchMetadata) {
  const account = encodeURIComponent(env.CLOUDFLARE_ACCOUNT_ID);
  const zones = await call(fetchMetadata, env, `/zones?name=${zoneName}&account.id=${account}`);
  const zone = zones.result?.find((candidate) => candidate.name === zoneName);
  if (zone === undefined) return [unreadable(zones, `the ${zoneName} zone`)];
  const routes = await call(fetchMetadata, env, `/zones/${encodeURIComponent(zone.id)}/workers/routes`);
  if (!Array.isArray(routes.result)) return [unreadable(routes, `${zoneName} Worker routes`)];
  const required = [
    [`${zoneName}/api/registrations/*`, registrationWorker],
    [`${zoneName}/api/venue-interest*`, registrationWorker],
    [`${zoneName}/api/founding-friend-payments/*`, paymentWorker],
  ];
  if (env.SOCIETY_SUBMISSIONS_ENABLED === 'true') required.push([`${zoneName}/api/groups/*`, registrationWorker]);
  const blockers = [];
  for (const [pattern, script] of required) {
    const found = routes.result.filter((route) => route.pattern === pattern);
    if (found.length === 0) blockers.push(`Production route missing: ${pattern}`);
    else if (found.some((route) => route.script !== script)) blockers.push(`Production route ${pattern} must target ${script}`);
  }
  return blockers;
}

/**
 * Evaluates the release as a push to main would produce it, reading the candidate
 * checkout under `root` strictly as data. Returns every blocker found; empty means ready.
 */
export async function checkProductionReadiness(env, { root = repositoryRoot, fetchMetadata = fetch } = {}) {
  const blockers = [];
  if (env.CLOUDFLARE_ACCOUNT_ID !== productionAccountId) {
    blockers.push('CLOUDFLARE_ACCOUNT_ID does not match the production deployment account');
  }
  const release = { ...env, GITHUB_REF: 'refs/heads/main', GITHUB_EVENT_NAME: 'push' };
  try {
    await preflightProductionRelease(release, fetchMetadata, root);
  } catch (error) {
    blockers.push(error.message);
  }
  blockers.push(...await checkProductionDatabase(env, fetchMetadata, root));
  blockers.push(...await checkProductionRoutes(env, fetchMetadata));
  return blockers;
}

if (process.argv[1] !== undefined && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const blockers = await checkProductionReadiness(process.env, { root: resolve(process.argv[2] ?? repositoryRoot) });
  // A GUID check is not a form-contract check: no HubSpot read access is wired into this gate.
  console.log('::notice::HubSpot Society form fields, consent and GUID ownership are NOT verified by this gate.');
  for (const blocker of blockers) console.error(`::error::${blocker}`);
  if (blockers.length > 0) {
    console.error(`Production readiness: ${blockers.length} blocker(s).`);
    process.exitCode = 1;
  } else {
    console.log('Production readiness: all automated checks passed.');
  }
}
