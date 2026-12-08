import assert from 'node:assert/strict';
import { cpSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { describe, it } from 'node:test';
import { fileURLToPath } from 'node:url';

import {
  checkProductionReadiness,
  productionAccountId,
  requiredSchemaObjects,
  runPullRequestGate,
  statusContext,
} from '../../tool/check_production_readiness.mjs';

const secrets = {
  CLOUDFLARE_API_TOKEN: 'synthetic-deployment-token-for-gate-tests',
  STRIPE_SECRET_KEY: ['rk', 'live', 'SyntheticRestrictedKeyForGateTests'].join('_'),
  PURCHASE_REFERENCE_SECRET: 'synthetic-purchase-reference-secret-for-tests',
  GROUPS_HMAC_SECRET: 'synthetic-groups-hmac-secret-for-gate-tests',
};
const env = {
  ...secrets,
  CLOUDFLARE_ACCOUNT_ID: productionAccountId,
  HUBSPOT_PORTAL_ID: '123456789',
  HUBSPOT_VENUE_FORM_GUID: '01234567-89ab-cdef-0123-456789abcdef',
  HUBSPOT_HERE_AND_NOW_FORM_GUID: '11111111-1111-1111-1111-111111111111',
  HUBSPOT_FOUNDING_FRIEND_FORM_GUID: '22222222-2222-2222-2222-222222222222',
  HUBSPOT_SOCIETY_FORM_GUID: '33333333-3333-3333-3333-333333333333',
  HERE_AND_NOW_SUBMISSIONS_ENABLED: 'true',
  FOUNDING_FRIEND_SUBMISSIONS_ENABLED: 'true',
  SOCIETY_SUBMISSIONS_ENABLED: 'true',
  PAYMENT_CREATION_ENABLED: 'true',
  STRIPE_PRICE_ID: 'price_fixture249',
  STRIPE_EXPECTED_LIVEMODE: 'true',
  STRIPE_AUTOMATIC_TAX_ENABLED: 'false',
  PUBLIC_APP_ORIGIN: 'https://funapp.world',
};
const registration = 'funapp-registration-forms';
const payment = 'funapp-founding-friend-payment';
const repository = fileURLToPath(new URL('../../', import.meta.url));
const migrations = 'cloudflare/venue-interest-worker/migrations';
const files = readdirSync(join(repository, migrations)).filter((name) => name.endsWith('.sql')).sort();
const objects = files.flatMap((name) => requiredSchemaObjects(readFileSync(join(repository, migrations, name), 'utf8')));
const routes = [
  { pattern: 'funapp.world/api/registrations/*', script: registration },
  { pattern: 'funapp.world/api/venue-interest*', script: registration },
  { pattern: 'funapp.world/api/founding-friend-payments/*', script: payment },
  { pattern: 'funapp.world/api/groups/*', script: registration },
  { pattern: 'staging.funapp.world/api/groups/*', script: `${registration}-staging` },
];
const price = {
  object: 'price', id: env.STRIPE_PRICE_ID, active: true, currency: 'gbp', livemode: true,
  type: 'one_time', unit_amount: 24_900, billing_scheme: 'per_unit', tax_behavior: 'inclusive',
};

/** A fake Cloudflare/Stripe provider. Every request is recorded so tests can prove it only reads. */
function provider({
  database = 200, applied = files, present = objects, violations = [], zone = 200,
  routeList = routes, query = 200, worker = 200,
} = {}) {
  const requests = [];
  const fetchMetadata = async (url, options) => {
    requests.push({ url, method: options.method, sql: options.body ? JSON.parse(options.body).sql : undefined });
    const ok = (result) => Response.json({ success: true, result });
    const fail = (status) => new Response(null, { status });
    if (url.startsWith('https://api.stripe.com/')) return Response.json(price);
    const path = url.replace('https://api.cloudflare.com/client/v4', '');
    const named = path.match(/\/workers\/(?:services|workers|scripts)\/([^/]+)/);
    if (named) {
      if (worker !== 200) return fail(worker);
      if (path.includes('/services/')) {
        return ok({ id: named[1], default_environment: { script: { tag: `tag-${named[1]}` } } });
      } else if (path.includes('/scripts/')) {
        return ok({ bindings: [] });
      }
      return ok({ subdomain: { enabled: false, previews_enabled: false } });
    } else if (path.endsWith('/query')) {
      const { sql } = JSON.parse(options.body);
      if (query !== 200) return fail(query);
      if (sql.includes('d1_migrations')) return ok([{ results: applied.map((name) => ({ name })) }]);
      if (sql.includes('sqlite_master')) return ok([{ results: present.map((name) => ({ name })) }]);
      return ok([{ results: violations }]);
    } else if (path.includes('/d1/database/')) {
      return database === 200
        ? ok({ uuid: '06c92014-8387-4111-8819-67ca88f399c7', name: 'funapp-groups-production' })
        : fail(database);
    } else if (path.startsWith('/zones?')) {
      return zone === 200 ? ok([{ id: 'zone-fixture', name: 'funapp.world' }]) : fail(zone);
    } else if (path === '/zones/zone-fixture/workers/routes') {
      return ok(routeList);
    }
    return assert.fail('Unexpected gate request');
  };
  return { requests, fetchMetadata };
}

const evaluate = async (override = {}, options = {}, root) => {
  const fake = provider(options);
  const blockers = await checkProductionReadiness(
    { ...env, ...override }, { fetchMetadata: fake.fetchMetadata, root },
  );
  return { blockers, requests: fake.requests };
};
const blocked = async (pattern, override, options, root) => {
  const { blockers } = await evaluate(override, options, root);
  assert.ok(blockers.some((message) => pattern.test(message)), `${pattern} not in ${JSON.stringify(blockers)}`);
  for (const value of [...Object.values(secrets), env.HUBSPOT_SOCIETY_FORM_GUID]) {
    assert.ok(!JSON.stringify(blockers).includes(value), 'a blocker leaked a configuration value');
  }
  return blockers;
};

/** A candidate checkout whose production Worker configuration names another D1 database. */
function candidateWithDatabase(databaseId) {
  const root = mkdtempSync(join(tmpdir(), 'readiness-candidate-'));
  for (const worker of ['venue-interest-worker', 'founding-friend-payment-worker']) {
    cpSync(join(repository, 'cloudflare', worker, 'wrangler.jsonc'), join(root, 'cloudflare', worker, 'wrangler.jsonc'));
  }
  cpSync(join(repository, migrations), join(root, migrations), { recursive: true });
  const config = join(root, 'cloudflare/venue-interest-worker/wrangler.jsonc');
  writeFileSync(config, readFileSync(config, 'utf8').replace('06c92014-8387-4111-8819-67ca88f399c7', databaseId));
  return root;
}

/** A candidate checkout with unchanged Worker configuration and a caller-edited migration set. */
function candidateWithMigrations(edit) {
  const root = candidateWithDatabase('06c92014-8387-4111-8819-67ca88f399c7');
  edit(join(root, migrations));
  return root;
}

describe('production readiness gate', () => {
  it('passes only when configuration, D1, Workers and routes are all verified, using reads only', async () => {
    const { blockers, requests } = await evaluate();
    assert.deepEqual(blockers, []);
    for (const { method, sql } of requests) {
      assert.ok(method === 'GET' || /^(SELECT|PRAGMA foreign_key_check)/.test(sql), `${method} ${sql}`);
    }
  });

  it('derives required objects from the migrations, including the immutable referral trigger', () => {
    assert.ok(objects.includes('waitlist_original_referral_immutable'));
    assert.ok(objects.includes('groups_identity_immutable'));
    assert.ok(objects.includes('waitlist_referral_claims'));
  });

  it('blocks missing or invalid activation configuration by name', async () => {
    await blocked(/SOCIETY_SUBMISSIONS_ENABLED must be exactly true or false/, { SOCIETY_SUBMISSIONS_ENABLED: undefined });
    await blocked(/SOCIETY_SUBMISSIONS_ENABLED must be exactly true or false/, { SOCIETY_SUBMISSIONS_ENABLED: 'TRUE' });
    await blocked(/HUBSPOT_SOCIETY_FORM_GUID/, { HUBSPOT_SOCIETY_FORM_GUID: undefined });
    await blocked(/HUBSPOT_SOCIETY_FORM_GUID/, { HUBSPOT_SOCIETY_FORM_GUID: env.HUBSPOT_VENUE_FORM_GUID });
    await blocked(/GROUPS_HMAC_SECRET/, { GROUPS_HMAC_SECRET: undefined });
    await blocked(/GROUPS_HMAC_SECRET/, { GROUPS_HMAC_SECRET: 'too-short' });
    await blocked(/GROUPS_HMAC_SECRET/, { GROUPS_HMAC_SECRET: secrets.CLOUDFLARE_API_TOKEN });
    await blocked(/CLOUDFLARE_API_TOKEN/, { CLOUDFLARE_API_TOKEN: '' });
  });

  it('keeps existing features and payment configuration enforced', async () => {
    await blocked(/HUBSPOT_FOUNDING_FRIEND_FORM_GUID/, { HUBSPOT_FOUNDING_FRIEND_FORM_GUID: undefined });
    await blocked(/STRIPE_PRICE_ID/, { STRIPE_PRICE_ID: undefined });
    await blocked(/PAYMENT_CREATION_ENABLED must be exactly/, { PAYMENT_CREATION_ENABLED: undefined });
  });

  it('blocks a wrong deployment account and a D1 ID that is not the pinned production database', async () => {
    await blocked(/deployment account/, { CLOUDFLARE_ACCOUNT_ID: '9cabceab87696cb2ce5ab4ed5d25132a' });
    const root = candidateWithDatabase('9a77ad14-66e1-404d-bae9-d37361cb9b19');
    try {
      await blocked(/Invalid production D1 binding: GROUPS_DB/, {}, {}, root);
    } finally {
      rmSync(root, { recursive: true, force: true });
    }
    await blocked(/Missing in the deployment account: production D1 database/, {}, { database: 404 });
  });

  it('blocks missing migrations, schema objects and foreign-key violations', async () => {
    await blocked(new RegExp(`not applied: ${files.at(-1)}`), {}, { applied: files.slice(0, -1) });
    await blocked(/ledger/, {}, { query: 400 });
    await blocked(/objects missing: waitlist_original_referral_immutable/, {}, {
      present: objects.filter((name) => name !== 'waitlist_original_referral_immutable'),
    });
    await blocked(/foreign-key violations/, {}, { violations: [{ table: 'groups' }] });
  });

  it('treats established migrations as immutable and lets a candidate only add new ones', async () => {
    const trigger = files.find((name) => readFileSync(join(repository, migrations, name), 'utf8')
      .includes('waitlist_original_referral_immutable'));
    assert.ok(trigger);
    const weakened = candidateWithMigrations((directory) => writeFileSync(
      join(directory, trigger),
      readFileSync(join(directory, trigger), 'utf8').replaceAll('waitlist_original_referral_immutable', 'renamed_trigger'),
    ));
    await blocked(new RegExp(`modifies established migration ${trigger}`), {}, {}, weakened);
    const deleted = candidateWithMigrations((directory) => rmSync(join(directory, trigger)));
    await blocked(new RegExp(`deletes established migration ${trigger}`), {}, {}, deleted);
    const misnamed = candidateWithMigrations((directory) => writeFileSync(join(directory, 'new.sql'), 'CREATE TABLE x (id TEXT);'));
    await blocked(/migration name is invalid: new.sql/, {}, {}, misnamed);

    const unchanged = await evaluate({}, {}, candidateWithMigrations(() => {}));
    assert.deepEqual(unchanged.blockers, []);
    // A new migration adds its objects to the requirements; the production database lacks them here.
    const added = candidateWithMigrations((directory) => writeFileSync(join(directory, '0099_new.sql'), 'CREATE TABLE brand_new (id TEXT);'));
    await blocked(/not applied: 0099_new.sql/, {}, {}, added);
    await blocked(/objects missing: brand_new/, {}, { applied: [...files, '0099_new.sql'] }, added);
    const complete = await evaluate({}, { applied: [...files, '0099_new.sql'], present: [...objects, 'brand_new'] }, added);
    assert.deepEqual(complete.blockers, []);
  });

  it('blocks missing or misdirected production routes and requires /api/groups/* only for activation', async () => {
    const without = (pattern) => routes.filter((route) => route.pattern !== pattern);
    await blocked(/route missing: funapp.world\/api\/groups\/\*/, {}, { routeList: without('funapp.world/api/groups/*') });
    await blocked(/route missing: funapp.world\/api\/registrations\/\*/, {}, { routeList: without('funapp.world/api/registrations/*') });
    await blocked(/api\/groups\/\* must target funapp-registration-forms/, {}, {
      routeList: routes.map((route) => route.pattern === 'funapp.world/api/groups/*'
        ? { ...route, script: `${registration}-staging` } : route),
    });
    const inactive = await evaluate({ SOCIETY_SUBMISSIONS_ENABLED: 'false' }, { routeList: without('funapp.world/api/groups/*') });
    assert.deepEqual(inactive.blockers, []);
  });

  it('reports insufficient permission differently from a missing resource', async () => {
    await blocked(/Insufficient Cloudflare token permission to read production D1 database/, {}, { database: 403 });
    await blocked(/Insufficient Cloudflare token permission to read the production D1 migration ledger/, {}, { query: 403 });
    await blocked(/Insufficient Cloudflare token permission to read the funapp.world zone/, {}, { zone: 403 });
    await blocked(/Cannot verify existing production Worker or bindings/, {}, { worker: 403 });
    const { blockers } = await evaluate({}, { database: 404 });
    assert.ok(!blockers.some((message) => message.startsWith('Insufficient')));
  });

  it('reports every independent blocker in one pass', async () => {
    const { blockers } = await evaluate({ HUBSPOT_SOCIETY_FORM_GUID: undefined }, {
      applied: [], routeList: [],
    });
    assert.ok(blockers.length >= 4, JSON.stringify(blockers));
  });
});

const repo = 'FunApp25/FunApp.LandingPage';
const head = 'b'.repeat(40);
const gateEnv = {
  ...env, GH_TOKEN: 'synthetic-github-token', GITHUB_REPOSITORY: repo, HEAD_SHA: head,
  CI_CONCLUSION: 'success', GITHUB_SERVER_URL: 'https://github.com', GITHUB_RUN_ID: '1',
};
const openPull = { state: 'open', base: { ref: 'main' }, head: { sha: head, repo: { full_name: repo } } };

/** Fake GitHub: candidate files default to this checkout's; every request is recorded. */
function github({ pulls = [openPull], files = {}, migrationList, failContents = false, failStatus = false } = {}) {
  const requests = [];
  const read = (path) => files[path] ?? readFileSync(join(repository, path), 'utf8');
  const fetchGitHub = async (url, options) => {
    const path = url.replace('https://api.github.com/', '');
    requests.push({ method: options.method, path, body: options.body && JSON.parse(options.body) });
    assert.equal(options.headers.Authorization, `Bearer ${gateEnv.GH_TOKEN}`);
    if (path.endsWith(`/commits/${head}/pulls`)) return Response.json(pulls);
    if (path === `repos/${repo}/statuses/${head}`) return failStatus ? new Response(null, { status: 403 }) : Response.json({});
    const contents = path.match(/^repos\/[^/]+\/[^/]+\/contents\/([^?]+)\?ref=(.+)$/);
    if (contents && contents[2] === head) {
      if (failContents) return new Response(null, { status: 404 });
      if (contents[1] === migrations) {
        return Response.json(migrationList ?? files_(migrations).map((name) => ({ type: 'file', name })));
      }
      return new Response(read(contents[1]));
    }
    return assert.fail(`Unexpected GitHub request ${path}`);
  };
  return { requests, fetchGitHub };
}
const files_ = (directory) => readdirSync(join(repository, directory)).filter((name) => name.endsWith('.sql')).sort();
const statuses = (requests) => requests.filter((request) => request.method === 'POST');

async function gate(override = {}, githubOptions = {}, cloudflareOptions = {}) {
  const remote = github(githubOptions);
  const cloud = provider(cloudflareOptions);
  const result = await runPullRequestGate({ ...gateEnv, ...override }, {
    fetchGitHub: remote.fetchGitHub, fetchMetadata: cloud.fetchMetadata,
  });
  return { result, github: remote.requests, cloudflare: cloud.requests, posted: statuses(remote.requests) };
}

describe('production readiness pull request gate', () => {
  it('reports success on the PR head only after reading the candidate as data', async () => {
    const { result, posted, cloudflare } = await gate();
    assert.deepEqual(result, { applicable: true, blockers: [] });
    assert.equal(posted.length, 1);
    assert.equal(posted[0].body.state, 'success');
    assert.equal(posted[0].body.context, statusContext);
    assert.equal(statusContext, 'Production readiness');
    assert.ok(cloudflare.length > 0);
  });

  it('does nothing for a head that is not an open same-repository pull request into main', async () => {
    for (const pulls of [
      [],
      [{ ...openPull, base: { ref: 'dev' } }],
      [{ ...openPull, state: 'closed' }],
      [{ ...openPull, head: { sha: 'c'.repeat(40), repo: { full_name: repo } } }],
      [{ ...openPull, head: { sha: head, repo: { full_name: 'attacker/FunApp.LandingPage' } } }],
    ]) {
      const { result, posted, cloudflare } = await gate({}, { pulls });
      assert.equal(result.applicable, false);
      assert.equal(posted.length, 0);
      assert.equal(cloudflare.length, 0);
    }
  });

  it('fails closed without touching production when the unprivileged checks did not pass', async () => {
    for (const CI_CONCLUSION of ['failure', 'cancelled', undefined]) {
      const { posted, cloudflare, github: requests } = await gate({ CI_CONCLUSION });
      assert.equal(posted[0].body.state, 'failure');
      assert.equal(cloudflare.length, 0);
      assert.ok(!requests.some((request) => request.path.includes('/contents/')));
    }
  });

  it('fails when the candidate configures another D1 database or production configuration is incomplete', async () => {
    const config = 'cloudflare/venue-interest-worker/wrangler.jsonc';
    const wrong = readFileSync(join(repository, config), 'utf8')
      .replace('06c92014-8387-4111-8819-67ca88f399c7', '9a77ad14-66e1-404d-bae9-d37361cb9b19');
    assert.equal((await gate({}, { files: { [config]: wrong } })).posted[0].body.state, 'failure');
    assert.equal((await gate({ GROUPS_HMAC_SECRET: undefined })).posted[0].body.state, 'failure');
    assert.equal((await gate({}, {}, { database: 403 })).posted[0].body.state, 'failure');
  });

  it('treats the candidate as untrusted data: bad names, entry types and unreadable files fail closed', async () => {
    const entries = (name, type = 'file') => [{ type, name }];
    for (const migrationList of [
      entries('../../escape.sql'), entries('0004_x.sh'), entries('0004_x.sql', 'symlink'),
      entries('0004_x.sql', 'dir'), { message: 'not a list' },
      Array.from({ length: 51 }, (_, index) => ({ type: 'file', name: `${String(index).padStart(4, '0')}_x.sql` })),
    ]) {
      const { posted, cloudflare } = await gate({}, { migrationList });
      assert.equal(posted[0].body.state, 'failure');
      assert.equal(cloudflare.length, 0);
    }
    const unreadable = await gate({}, { failContents: true });
    assert.equal(unreadable.posted[0].body.state, 'failure');
    const oversized = await gate({}, { files: { 'cloudflare/venue-interest-worker/wrangler.jsonc': 'x'.repeat(300_000) } });
    assert.equal(oversized.posted[0].body.state, 'failure');
  });

  it('lets a candidate add migration requirements but never remove one', async () => {
    const added = await gate({}, {
      migrationList: [...files_(migrations), '0099_new.sql'].map((name) => ({ type: 'file', name })),
      files: { [`${migrations}/0099_new.sql`]: 'CREATE TABLE brand_new (id TEXT);' },
    });
    assert.equal(added.posted[0].body.state, 'failure');
    const removed = await gate({}, {
      migrationList: files_(migrations).slice(0, -1).map((name) => ({ type: 'file', name })),
    }, { applied: files.slice(0, -1) });
    assert.equal(removed.posted[0].body.state, 'failure');
  });

  it('only reads provider data and writes one commit status; a failed status write rejects', async () => {
    const { github: requests, cloudflare } = await gate();
    assert.deepEqual(requests.filter((request) => request.method !== 'GET').map((request) => request.path),
      [`repos/${repo}/statuses/${head}`]);
    assert.ok(cloudflare.every(({ method, sql }) => method === 'GET' || /^(SELECT|PRAGMA foreign_key_check)/.test(sql)));
    await assert.rejects(gate({}, { failStatus: true }), /GitHub API request failed/);
    await assert.rejects(gate({ HEAD_SHA: 'not-a-sha' }), /Invalid gate context/);
    await assert.rejects(gate({ GITHUB_REPOSITORY: '../x' }), /Invalid gate context/);
  });

  it('never publishes a value in the status or blockers', async () => {
    const { posted, result } = await gate({ GROUPS_HMAC_SECRET: undefined });
    const text = JSON.stringify([posted, result]);
    for (const value of [...Object.values(secrets), gateEnv.GH_TOKEN, env.HUBSPOT_SOCIETY_FORM_GUID]) {
      assert.ok(!text.includes(value));
    }
  });
});

describe('production readiness workflow', () => {
  const workflow = readFileSync(join(repository, '.github/workflows/production_readiness.yml'), 'utf8');
  const code = workflow.split('\n').filter((line) => !line.trimStart().startsWith('#')).join('\n');

  it('runs from main after the unprivileged checks and never from untrusted PR code', () => {
    assert.match(code, /on:\n  workflow_run:\n    workflows:\n      - PR Checks\n    types:\n      - completed/);
    assert.match(code, /head_repository\.full_name == github\.repository/);
    assert.match(code, /environment: production/);
    assert.ok(!/pull_request_target|pull_request:/.test(code));
    assert.equal(code.match(/actions\/checkout@/g).length, 1);
    assert.match(code, /ref: \$\{\{ github\.sha \}\}/);
    assert.match(code, /persist-credentials: false/);
    assert.ok(!/head_sha[^\n]*\n[^\n]*(path|ref):/.test(code), 'the PR head is never checked out');
    assert.ok(!/head_branch|head_ref|head\.ref|\.head\.repo/.test(code));
  });

  it('uses only the read-only Cloudflare token and least-privilege GitHub permissions', () => {
    assert.ok(!code.includes('secrets.CLOUDFLARE_API_TOKEN'));
    assert.match(code, /CLOUDFLARE_API_TOKEN: \$\{\{ secrets\.CLOUDFLARE_READINESS_API_TOKEN \}\}/);
    assert.match(code, /\npermissions: \{\}\n/);
    assert.match(code, /permissions:\n      contents: read\n      pull-requests: read\n      statuses: write\n/);
    assert.ok(!/(contents|pull-requests|id-token|actions): write/.test(code));
    assert.ok(!/wrangler[^\n]*(deploy|upload)|deploy_production_workers/.test(code));
  });

  it('passes event data through the environment and runs only the trusted tool', () => {
    const run = code.match(/run: (.*)/g);
    assert.ok(run.every((line) => !line.includes('${{')), 'no expression is interpolated into a shell command');
    assert.ok(code.includes('run: node tool/check_production_readiness.mjs pull-request'));
    assert.ok(code.includes('run: npm ci --prefix tool/staging-wrangler'));
  });
});
