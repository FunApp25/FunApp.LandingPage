import { applyD1Migrations, env as workerEnv } from 'cloudflare:test';
import { beforeAll, beforeEach, describe, expect, it, vi } from 'vitest';

import {
  generateReferralCode,
  normalizeReferralCode,
} from '../src/groups/referral-code';
import {
  addGroupAssociation,
  recordWaitlistRegistrant,
  type D1Like,
} from '../src/groups/repository';
import {
  handleRequest,
  type Env,
  type RateLimiter,
  type UpstreamFetch,
  type WorkerDependencies,
} from '../src/index';
import { handleStagingRequest } from '../src/staging';

const bindings = workerEnv as unknown as {
  GROUPS_DB: D1Like & { exec(query: string): Promise<unknown> };
  TEST_MIGRATIONS: Parameters<typeof applyD1Migrations>[1];
};
const db = bindings.GROUPS_DB;

const societyUrl = 'https://funapp.world/api/registrations/society';
const lookupUrl = (code: string) => `https://funapp.world/api/groups/${code}`;
const societyGuid = '33333333-3333-3333-3333-333333333333';
const hmacSecret = 'synthetic-groups-hmac-secret-for-tests-only';
const submissionA = '0a0a0a0a-0a0a-4a0a-8a0a-0a0a0a0a0a0a';
const submissionB = '0b0b0b0b-0b0b-4b0b-8b0b-0b0b0b0b0b0b';

const productionEnv: Env = {
  HUBSPOT_PORTAL_ID: '123456789',
  HUBSPOT_VENUE_FORM_GUID: '00000000-0000-0000-0000-000000000000',
  HUBSPOT_SOCIETY_FORM_GUID: societyGuid,
  SOCIETY_SUBMISSIONS_ENABLED: 'true',
  GROUPS_HMAC_SECRET: hmacSecret,
  GROUPS_DB: db,
};
const allowed: RateLimiter = { limit: async () => ({ success: true }) };
const registration = {
  submissionId: submissionA,
  typeOfGroup: 'Volunteering group',
  groupName: 'Synthetic Hiking Society',
  firstName: 'Alex',
  lastName: 'Morgan',
  role: 'Chair',
  email: 'organiser@example.com',
  marketingConsent: true,
};
const universityRegistration = {
  ...registration,
  typeOfGroup: 'University society',
  school: 'Synthetic University',
  city: 'Leeds',
  approximateMembers: '25 to 100',
  intendedUses: ['Run events', 'Venue discounts'],
};

const ok = async () => new Response(null, { status: 200 });

function upstream(status = 200) {
  return vi.fn<UpstreamFetch>(async () => new Response('hidden', { status }));
}

async function send(
  url: string,
  body: unknown,
  options: {
    env?: Env;
    fetch?: UpstreamFetch;
    deps?: WorkerDependencies;
    method?: string;
    limiter?: RateLimiter;
  } = {},
): Promise<Response> {
  const request = new Request(url, {
    method: options.method ?? 'POST',
    headers: { 'content-type': 'application/json' },
    body: options.method === 'GET' ? undefined : JSON.stringify(body),
  });
  return handleRequest(request, options.env ?? productionEnv, {
    upstreamFetch: options.fetch ?? ok,
    registrationRateLimiter: options.limiter ?? allowed,
    ...options.deps,
  });
}

const register = (body: unknown = registration, options = {}) =>
  send(societyUrl, body, options);
const lookup = (code: string, options = {}) =>
  send(lookupUrl(code), undefined, { method: 'GET', ...options });

async function rows<T>(query: string, ...values: unknown[]): Promise<T[]> {
  const result = await (db as any).prepare(query).bind(...values).all();
  return result.results as T[];
}

async function syncState(submissionId = submissionA): Promise<string | undefined> {
  const [row] = await rows<{ sync_state: string }>(
    'SELECT sync_state FROM group_registrations WHERE submission_id = ?',
    submissionId,
  );
  return row?.sync_state;
}

// Operator approval, exactly as documented in the README.
async function activate(code: string, name = 'Hiking Society'): Promise<void> {
  await db
    .prepare(
      "UPDATE groups SET name_status = 'approved', public_display_name = ?, name_reviewed_at = 1 " +
        "WHERE referral_code = ? AND name_status = 'pending'",
    )
    .bind(name, code)
    .run();
}

function failingDb(shouldFail: (query: string) => boolean): D1Like {
  return {
    prepare: (query) => {
      if (shouldFail(query)) {
        throw new Error('D1_ERROR: simulated outage');
      } else {
        return db.prepare(query);
      }
    },
    batch: (statements) => db.batch(statements),
  };
}

beforeAll(async () => {
  await applyD1Migrations(db as any, bindings.TEST_MIGRATIONS);
});

beforeEach(async () => {
  for (const table of [
    'waitlist_referral_claims',
    'group_associations',
    'waitlist_registrants',
    'group_registrations',
    'groups',
    'organisers',
  ]) {
    await db.prepare(`DELETE FROM ${table}`).run();
  }
});

describe('referral codes', () => {
  it('uses the unambiguous alphabet and is not repeated across many draws', () => {
    const codes = new Set(Array.from({ length: 2000 }, generateReferralCode));
    expect(codes.size).toBe(2000);
    for (const code of codes) {
      expect(code).toMatch(/^[23456789A-HJ-NP-Z]{10}$/);
    }
  });

  it('canonicalizes case and rejects anything else', () => {
    expect(normalizeReferralCode('abcde23456')).toBe('ABCDE23456');
    for (const bad of ['', 'ABCDE2345', 'ABCDE234567', 'ABCDE0O1I2', 'ABCDE-2345']) {
      expect(normalizeReferralCode(bad)).toBeNull();
    }
  });
});

describe('POST /api/registrations/society', () => {
  it('creates a group, submits the exact HubSpot fields once and stores no personal data', async () => {
    const fetchMock = upstream();
    const response = await register(registration, { fetch: fetchMock });
    const body = (await response.json()) as { referralCode: string };

    expect(response.status).toBe(201);
    expect(Object.keys(body).sort()).toEqual(['referralCode', 'synchronization']);
    expect(body).toMatchObject({ synchronization: 'complete' });
    expect(response.headers.get('cache-control')).toBe('no-store');
    expect(fetchMock).toHaveBeenCalledTimes(1);
    const [endpoint, init] = fetchMock.mock.calls[0];
    expect(endpoint).toEqual(
      new URL(
        `https://api.hsforms.com/submissions/v3/integration/submit/123456789/${societyGuid}`,
      ),
    );
    expect(JSON.parse(init?.body as string)).toEqual({
      fields: [
        { name: 'type_of_group', value: 'Volunteering group' },
        { name: 'group_name', value: 'Synthetic Hiking Society' },
        { name: 'firstname', value: 'Alex' },
        { name: 'lastname', value: 'Morgan' },
        { name: 'jobtitle', value: 'Chair' },
        { name: 'email', value: 'organiser@example.com' },
        { name: 'marketing_consent', value: 'true' },
      ],
    });
    // The code is served and stored by D1 only; HubSpot never receives it.
    expect(init?.body as string).not.toContain(body.referralCode);
    expect(await rows<{ referral_code: string }>('SELECT referral_code FROM groups')).toEqual([
      { referral_code: body.referralCode },
    ]);
    expect(await syncState()).toBe('synced');

    const stored = JSON.stringify(
      await Promise.all(
        ['organisers', 'groups', 'group_registrations'].map((table) =>
          rows(`SELECT * FROM ${table}`),
        ),
      ),
    );
    for (const personal of ['Alex', 'Morgan', 'organiser@', 'example.com', 'Chair']) {
      expect(stored).not.toContain(personal);
    }
    expect(stored).toContain('Synthetic Hiking Society');
  });

  it('creates an active group with an unreviewed name that stays unpublished', async () => {
    const { referralCode } = (await (await register()).json()) as { referralCode: string };
    const [group] = await rows<Record<string, unknown>>(
      'SELECT status, name_status, name_screening, public_display_name, submitted_name FROM groups',
    );
    expect(group).toEqual({
      status: 'active',
      name_status: 'pending',
      name_screening: 'clear',
      public_display_name: null,
      submitted_name: 'Synthetic Hiking Society',
    });
    const response = await lookup(referralCode);
    expect(response.status).toBe(200);
    expect(await response.json()).toEqual({ referralCode, displayName: null });
  });

  it.each([
    ['unknown field', { ...registration, extra: 'x' }],
    ['missing group name', { ...registration, groupName: undefined }],
    ['blank group name', { ...registration, groupName: '  ' }],
    ['multi-line group name', { ...registration, groupName: 'a\nb' }],
    ['over-long group name', { ...registration, groupName: 'x'.repeat(121) }],
    ['missing submission id', { ...registration, submissionId: undefined }],
    ['malformed submission id', { ...registration, submissionId: 'abc' }],
    ['invalid email', { ...registration, email: 'nope' }],
    ['missing type of group', { ...registration, typeOfGroup: undefined }],
    ['blank type of group', { ...registration, typeOfGroup: ' ' }],
    ['missing role', { ...registration, role: undefined }],
    ['blank role', { ...registration, role: '' }],
    ['missing first name', { ...registration, firstName: undefined }],
    ['missing last name', { ...registration, lastName: undefined }],
    ['missing marketing consent', { ...registration, marketingConsent: undefined }],
    ['non-boolean consent', { ...registration, marketingConsent: 'yes' }],
    ['array body', []],
  ])('rejects %s before any write or provider call', async (_name, body) => {
    const fetchMock = upstream();
    const response = await register(body, { fetch: fetchMock });
    expect(response.status).toBe(400);
    expect(await response.json()).toEqual({
      code: 'invalid_request',
      requestId: expect.any(String),
    });
    expect(fetchMock).not.toHaveBeenCalled();
    expect(await rows('SELECT * FROM groups')).toEqual([]);
  });

  it('rejects non-JSON content, malformed JSON and oversized bodies', async () => {
    const send = (init: RequestInit) =>
      handleRequest(new Request(societyUrl, { method: 'POST', ...init }), productionEnv, {
        registrationRateLimiter: allowed,
      });
    expect((await send({ body: '{}', headers: { 'content-type': 'text/plain' } })).status).toBe(400);
    expect((await send({ body: '{', headers: { 'content-type': 'application/json' } })).status).toBe(400);
    expect(
      (await send({ body: ' '.repeat(17 * 1024), headers: { 'content-type': 'application/json' } })).status,
    ).toBe(400);
  });

  it('answers 405 for other methods', async () => {
    const response = await send(societyUrl, undefined, { method: 'GET' });
    expect(response.status).toBe(405);
    expect(response.headers.get('allow')).toBe('POST');
  });
});

describe('society field contract and HubSpot mapping', () => {
  const sentFields = async (body: unknown, extra = {}) => {
    const fetchMock = upstream();
    const response = await register(body, { fetch: fetchMock, ...extra });
    const call = fetchMock.mock.calls[0];
    return {
      response,
      fetchMock,
      fields: call
        ? (JSON.parse(call[1]?.body as string).fields as { name: string; value: string }[])
        : [],
    };
  };
  const asRecord = (fields: { name: string; value: string }[]) =>
    Object.fromEntries(fields.map((entry) => [entry.name, entry.value]));

  it('maps every approved field to its HubSpot property, in a stable order', async () => {
    const { response, fields } = await sentFields(universityRegistration);
    const { referralCode } = (await response.json()) as { referralCode: string };

    expect(response.status).toBe(201);
    expect(fields).toEqual([
      { name: 'type_of_group', value: 'University society' },
      { name: 'group_name', value: 'Synthetic Hiking Society' },
      { name: 'school', value: 'Synthetic University' },
      { name: 'city', value: 'Leeds' },
      { name: 'firstname', value: 'Alex' },
      { name: 'lastname', value: 'Morgan' },
      { name: 'jobtitle', value: 'Chair' },
      { name: 'email', value: 'organiser@example.com' },
      { name: 'what_would_you_like_fun_app_for', value: 'Run events;Venue discounts' },
      { name: 'marketing_consent', value: 'true' },
    ]);
    expect(JSON.stringify(fields)).not.toContain(referralCode);
    expect(fields.map((entry) => entry.name)).not.toContain('fun_app_registration_code');
  });

  it('omits absent optional fields instead of sending blanks', async () => {
    const { fields } = await sentFields({
      ...registration,
      city: '  ',
      approximateMembers: '',
      intendedUses: [],
    });
    const names = fields.map((entry) => entry.name);
    for (const absent of ['school', 'city', 'approximate_members', 'what_would_you_like_fun_app_for']) {
      expect(names).not.toContain(absent);
    }
  });

  it('serializes a single selection and sends multiple selections as one semicolon-joined field', async () => {
    const single = await sentFields({ ...registration, intendedUses: ['Promote socials'] });
    expect(asRecord(single.fields).what_would_you_like_fun_app_for).toBe('Promote socials');

    const multiple = await sentFields({
      ...registration,
      submissionId: submissionB,
      intendedUses: ['Run events', 'Find new members', 'Promote socials', 'Venue discounts'],
    });
    const uses = multiple.fields.filter((entry) => entry.name === 'what_would_you_like_fun_app_for');
    expect(uses).toEqual([
      { name: 'what_would_you_like_fun_app_for', value: 'Run events;Find new members;Promote socials;Venue discounts' },
    ]);
  });

  it('sends marketing consent false explicitly', async () => {
    const { fields } = await sentFields({ ...registration, marketingConsent: false });
    expect(asRecord(fields).marketing_consent).toBe('false');
  });

  it.each(['Under 25', '25 to 100', '100 to 300', '300 plus'])(
    'accepts the canonical membership size %s but never forwards it to HubSpot',
    async (size) => {
      const { response, fields } = await sentFields({ ...registration, approximateMembers: size });
      expect(response.status).toBe(201);
      expect(fields.length).toBeGreaterThan(0);
      expect(fields.map((entry) => entry.name)).not.toContain('approximate_members');
      expect(fields.map((entry) => entry.value)).not.toContain(size);
    },
  );

  it('accepts a registration without a membership size and sends the same fields', async () => {
    const without = await sentFields(registration);
    const withSize = await sentFields({
      ...registration,
      submissionId: submissionB,
      approximateMembers: '25 to 100',
    });

    expect(without.response.status).toBe(201);
    expect(withSize.response.status).toBe(201);
    expect(without.fields).toEqual(withSize.fields);
  });

  it.each([
    'Sports club',
    'Fitness group',
    'Hobby club',
    'Community group',
    'Volunteering group',
    'Faith or cultural group',
    'Social group',
    'Other',
  ])('accepts the canonical group type %s without a school', async (typeOfGroup) => {
    const { response, fields } = await sentFields({ ...registration, typeOfGroup });
    expect(response.status).toBe(201);
    expect(asRecord(fields).type_of_group).toBe(typeOfGroup);
  });

  it.each(['Run events', 'Find new members', 'Promote socials', 'Venue discounts'])(
    'accepts the canonical intended use %s',
    async (use) => {
      const { response, fields } = await sentFields({ ...registration, intendedUses: [use] });
      expect(response.status).toBe(201);
      expect(asRecord(fields).what_would_you_like_fun_app_for).toBe(use);
    },
  );

  it('leaves free-text fields unrestricted', async () => {
    const { response, fields } = await sentFields({
      ...universityRegistration,
      school: 'Université de Genève — Faculté des Lettres',
      role: 'Events & Socials Lead',
      city: "King's Lynn",
    });
    expect(response.status).toBe(201);
    expect(asRecord(fields)).toMatchObject({
      school: 'Université de Genève — Faculté des Lettres',
      jobtitle: 'Events & Socials Lead',
      city: "King's Lynn",
    });
  });

  it('requires a school for a University society', async () => {
    const { school: _school, ...withoutSchool } = universityRegistration;
    for (const body of [withoutSchool, { ...universityRegistration, school: '  ' }]) {
      const fetchMock = upstream();
      expect((await register(body, { fetch: fetchMock })).status).toBe(400);
      expect(fetchMock).not.toHaveBeenCalled();
    }
    expect(await rows('SELECT 1 FROM groups')).toHaveLength(0);
  });

  it('does not require a school for other types and rejects one supplied with them', async () => {
    expect((await register()).status).toBe(201);
    const response = await register({ ...registration, submissionId: submissionB, school: 'Synthetic University' });
    expect(response.status).toBe(400);
  });

  it.each([
    ['an unknown membership size', { approximateMembers: '1000 plus' }],
    ['a non-canonical membership label', { approximateMembers: 'under 25' }],
    ['a numeric membership size', { approximateMembers: 50 }],
    ['non-array intended uses', { intendedUses: 'Events' }],
    ['non-string intended uses', { intendedUses: [1] }],
    ['an unknown intended use', { intendedUses: ['Run events', 'Fundraising'] }],
    ['a non-canonical intended use label', { intendedUses: ['run events'] }],
    ['blank intended use', { intendedUses: ['Run events', ' '] }],
    ['duplicate intended uses', { intendedUses: ['Run events', 'Run events'] }],
    ['two options in one entry', { intendedUses: ['Run events;Venue discounts'] }],
    ['an unknown group type', { typeOfGroup: 'Volunteer group' }],
    ['a non-canonical group type label', { typeOfGroup: 'university society' }],
    ['a group type with padding', { typeOfGroup: ' Sports club' }],
    ['null intended uses', { intendedUses: null }],
    ['an over-long city', { city: 'x'.repeat(257) }],
    ['a multi-line city', { city: 'a\nb' }],
    ['an over-long role', { role: 'x'.repeat(257) }],
  ])('rejects %s', async (_name, overrides) => {
    const fetchMock = upstream();
    const response = await register({ ...registration, ...overrides }, { fetch: fetchMock });
    expect(response.status).toBe(400);
    expect(fetchMock).not.toHaveBeenCalled();
    expect(await rows('SELECT 1 FROM groups')).toHaveLength(0);
  });

  it('replays an identical submission without a second provider call, ignoring selection order', async () => {
    const fetchMock = upstream();
    const first = await register(universityRegistration, { fetch: fetchMock });
    const replay = await register(
      { ...universityRegistration, intendedUses: ['Venue discounts', 'Run events'] },
      { fetch: fetchMock },
    );
    expect(first.status).toBe(201);
    expect(replay.status).toBe(200);
    expect(fetchMock).toHaveBeenCalledTimes(1);
  });

  it.each([
    ['type of group', { typeOfGroup: 'Volunteering group', school: undefined }],
    ['school', { school: 'Another University' }],
    ['city', { city: 'York' }],
    ['role', { role: 'Treasurer' }],
    ['membership size', { approximateMembers: '300 plus' }],
    ['intended uses', { intendedUses: ['Run events'] }],
    ['marketing consent', { marketingConsent: false }],
    ['first name', { firstName: 'Sam' }],
  ])('reports a conflict when only the %s changes under a reused submission id', async (_name, change) => {
    expect((await register(universityRegistration)).status).toBe(201);
    const fetchMock = upstream();
    const response = await register({ ...universityRegistration, ...change }, { fetch: fetchMock });
    expect(response.status).toBe(409);
    expect(fetchMock).not.toHaveBeenCalled();
  });

  it('reports a conflict when an optional field is added or removed', async () => {
    expect((await register(registration)).status).toBe(201);
    expect((await register({ ...registration, city: 'Leeds' })).status).toBe(409);
  });

  it('keeps recovery working: a transient provider decline retries with the full field set', async () => {
    const fetchMock = vi
      .fn<UpstreamFetch>()
      .mockResolvedValueOnce(new Response(null, { status: 429 }))
      .mockResolvedValue(new Response(null, { status: 200 }));
    expect((await register(universityRegistration, { fetch: fetchMock })).status).toBe(202);
    expect((await register(universityRegistration, { fetch: fetchMock })).status).toBe(200);
    const bodies = fetchMock.mock.calls.map((call) => JSON.parse(call[1]?.body as string));
    expect(bodies[1]).toEqual(bodies[0]);
    expect(bodies[0].fields).toHaveLength(10);
  });

  it('stores only the group name and keyed digests in D1', async () => {
    await register(universityRegistration);
    const stored = JSON.stringify(
      await Promise.all(
        ['organisers', 'groups', 'group_registrations'].map((table) => rows(`SELECT * FROM ${table}`)),
      ),
    );
    for (const absent of ['Synthetic University', 'Leeds', 'Chair', 'Run events', 'Venue discounts', '25 to 100', 'University society']) {
      expect(stored).not.toContain(absent);
    }
  });

  it('still screens the group name for the new contract', async () => {
    const response = await register({ ...universityRegistration, groupName: 'f u c k society' });
    expect(response.status).toBe(400);
    expect(await response.json()).toMatchObject({ code: 'group_name_not_allowed' });
  });
});

describe('group name moderation', () => {
  const screening = async () =>
    (await rows<{ name_screening: string; submitted_name: string }>(
      'SELECT name_screening, submitted_name FROM groups',
    ))[0];

  it('refuses a high-confidence prohibited name before storing or contacting HubSpot', async () => {
    const fetchMock = upstream();
    const response = await register({ ...registration, groupName: 'f u c k society' }, { fetch: fetchMock });

    expect(response.status).toBe(400);
    expect(await response.json()).toMatchObject({ code: 'group_name_not_allowed' });
    expect(fetchMock).not.toHaveBeenCalled();
    expect(await rows('SELECT 1 FROM groups')).toHaveLength(0);
    expect(await rows('SELECT 1 FROM organisers')).toHaveLength(0);
  });

  it('allows a corrected name to reuse the same submission id after a refusal', async () => {
    await register({ ...registration, groupName: 'Les Connards' });
    const retry = await register();
    expect(retry.status).toBe(201);
  });

  it('keeps an ambiguous name pending review while its code works', async () => {
    const response = await register({ ...registration, groupName: 'Sex Education Society' });
    const { referralCode } = (await response.json()) as { referralCode: string };

    expect(response.status).toBe(201);
    expect(await screening()).toEqual({ name_screening: 'review', submitted_name: 'Sex Education Society' });
    const resolved = await lookup(referralCode);
    expect(await resolved.text()).not.toContain('Sex Education');
  });

  it('preserves the submitted text exactly while screening a folded copy', async () => {
    const name = '  Société  des Échecs  ';
    await register({ ...registration, groupName: name });
    expect((await screening()).submitted_name).toBe(name);
    expect((await screening()).name_screening).toBe('clear');
  });

  it('does not re-moderate a replay of an accepted submission', async () => {
    const first = await register();
    expect(first.status).toBe(201);
    const replay = await register();
    expect(replay.status).toBe(200);
    expect(await rows('SELECT 1 FROM groups')).toHaveLength(1);
  });

  it('still reports a conflict for a reused submission id with a different name', async () => {
    await register();
    const response = await register({ ...registration, groupName: 'Another Society' });
    expect(response.status).toBe(409);
  });
});

describe('activation and configuration', () => {
  it.each([undefined, '', 'false'])('is disabled when the flag is %j', async (flag) => {
    const fetchMock = upstream();
    const response = await register(registration, {
      env: { ...productionEnv, SOCIETY_SUBMISSIONS_ENABLED: flag },
      fetch: fetchMock,
    });
    expect(response.status).toBe(503);
    expect(fetchMock).not.toHaveBeenCalled();
    expect(await rows('SELECT * FROM groups')).toEqual([]);
    expect((await lookup('ABCDE23456', { env: { ...productionEnv, SOCIETY_SUBMISSIONS_ENABLED: flag } })).status).toBe(503);
  });

  it('is not enabled by the other registration flags', async () => {
    const response = await register(registration, {
      env: {
        ...productionEnv,
        SOCIETY_SUBMISSIONS_ENABLED: undefined,
        HERE_AND_NOW_SUBMISSIONS_ENABLED: 'true',
        FOUNDING_FRIEND_SUBMISSIONS_ENABLED: 'true',
        REGISTRATION_SUBMISSIONS_ENABLED: 'true',
      },
    });
    expect(response.status).toBe(503);
  });

  it.each<[string, Partial<Env>]>([
    ['invalid flag', { SOCIETY_SUBMISSIONS_ENABLED: 'yes' }],
    ['missing database', { GROUPS_DB: undefined }],
    ['missing secret', { GROUPS_HMAC_SECRET: undefined }],
    ['short secret', { GROUPS_HMAC_SECRET: 'short' }],
    ['missing form', { HUBSPOT_SOCIETY_FORM_GUID: undefined }],
    ['malformed form', { HUBSPOT_SOCIETY_FORM_GUID: 'nope' }],
    ['form shared with Venue', { HUBSPOT_SOCIETY_FORM_GUID: '00000000-0000-0000-0000-000000000000' }],
    ['form shared with Founding Friend', { HUBSPOT_FOUNDING_FRIEND_FORM_GUID: societyGuid }],
    ['missing portal', { HUBSPOT_PORTAL_ID: undefined }],
  ])('fails closed for %s', async (_name, override) => {
    const fetchMock = upstream();
    const response = await register(registration, {
      env: { ...productionEnv, ...override },
      fetch: fetchMock,
    });
    expect(response.status).toBe(500);
    expect(fetchMock).not.toHaveBeenCalled();
  });

  it('fails closed when no rate limiter is bound', async () => {
    const response = await handleRequest(
      new Request(societyUrl, {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify(registration),
      }),
      productionEnv,
    );
    expect(response.status).toBe(500);
  });

  it('leaves the existing Venue, Here & Now and Founding Friend routes unchanged', async () => {
    const hereAndNow = await send(
      'https://funapp.world/api/registrations/here-and-now',
      { firstName: 'A', lastName: 'B', email: 'a@example.com', age: 30, marketingConsent: false },
      {
        env: {
          ...productionEnv,
          SOCIETY_SUBMISSIONS_ENABLED: 'false',
          HERE_AND_NOW_SUBMISSIONS_ENABLED: 'true',
          HUBSPOT_HERE_AND_NOW_FORM_GUID: '11111111-1111-1111-1111-111111111111',
        },
      },
    );
    const venue = await send(
      'https://funapp.world/api/venue-interest',
      {
        venueName: 'V', website: 'venue.test', firstName: 'A', lastName: 'B', role: 'Owner',
        email: 'v@example.com',
      },
    );
    expect(hereAndNow.status).toBe(204);
    expect(venue.status).toBe(204);
  });
});

describe('rate limiting', () => {
  it('returns 429 without touching D1 or HubSpot', async () => {
    const fetchMock = upstream();
    const response = await register(registration, {
      fetch: fetchMock,
      limiter: { limit: async () => ({ success: false }) },
    });
    expect(response.status).toBe(429);
    expect(fetchMock).not.toHaveBeenCalled();
    expect(await rows('SELECT * FROM groups')).toEqual([]);
  });

  it('returns 503 when the limiter itself fails', async () => {
    const response = await register(registration, {
      limiter: { limit: async () => { throw new Error('down'); } },
    });
    expect(response.status).toBe(503);
  });

  it('uses one lookup bucket per IP regardless of the code probed', async () => {
    const limit = vi.fn(async (_options: { key: string }) => ({ success: true }));
    for (const code of ['AAAAAAAAAA', 'BBBBBBBBBB']) {
      await lookup(code, { limiter: { limit } });
    }
    await register(registration, { limiter: { limit } });
    expect(limit.mock.calls.map(([{ key }]) => key)).toEqual([
      '/api/groups:unknown',
      '/api/groups:unknown',
      '/api/registrations/society:unknown',
    ]);
  });
});

describe('idempotency and multiple groups', () => {
  it('replays a completed submission without a new group or HubSpot call', async () => {
    const fetchMock = upstream();
    const first = (await (await register(registration, { fetch: fetchMock })).json()) as { referralCode: string };
    const replay = await register(registration, { fetch: fetchMock });

    expect(replay.status).toBe(200);
    expect(await replay.json()).toEqual({ referralCode: first.referralCode, synchronization: 'complete' });
    expect(fetchMock).toHaveBeenCalledTimes(1);
    expect(await rows('SELECT * FROM groups')).toHaveLength(1);
  });

  it('rejects a reused submission ID carrying different data', async () => {
    await register();
    const response = await register({ ...registration, groupName: 'Another Name' });
    expect(response.status).toBe(409);
    expect(await response.json()).toEqual({ code: 'submission_conflict', requestId: expect.any(String) });
    expect(await rows('SELECT * FROM groups')).toHaveLength(1);
  });

  it('lets one organiser email register several independent groups', async () => {
    const first = (await (await register()).json()) as { referralCode: string };
    const second = (await (
      await register({
        ...registration,
        submissionId: submissionB,
        groupName: 'Second Society',
        email: 'Organiser@Example.COM',
      })
    ).json()) as { referralCode: string };

    expect(second.referralCode).not.toBe(first.referralCode);
    const groups = await rows<{ id: string; organiser_id: string }>('SELECT id, organiser_id FROM groups');
    expect(groups).toHaveLength(2);
    expect(new Set(groups.map((group) => group.id)).size).toBe(2);
    expect(new Set(groups.map((group) => group.organiser_id)).size).toBe(1);
    expect(await rows('SELECT * FROM organisers')).toHaveLength(1);
  });

  it('keeps concurrent distinct registrations unique', async () => {
    const results = await Promise.all(
      Array.from({ length: 20 }, (_, index) =>
        register({
          ...registration,
          submissionId: `00000000-0000-4000-8000-${String(index).padStart(12, '0')}`,
          groupName: `Group ${index}`,
        }),
      ),
    );
    const codes = await Promise.all(results.map(async (response) => {
      expect(response.status).toBe(201);
      return ((await response.json()) as { referralCode: string }).referralCode;
    }));
    expect(new Set(codes).size).toBe(20);
    expect(await rows('SELECT * FROM groups')).toHaveLength(20);
    expect(await rows('SELECT * FROM organisers')).toHaveLength(1);
  });

  it('collapses concurrent duplicates of one submission to a single group and HubSpot call', async () => {
    const fetchMock = upstream();
    const responses = await Promise.all(
      Array.from({ length: 10 }, () => register(registration, { fetch: fetchMock })),
    );
    const bodies = (await Promise.all(responses.map((response) => response.json()))) as {
      referralCode: string;
    }[];

    expect(new Set(bodies.map((body) => body.referralCode)).size).toBe(1);
    expect(responses.every((response) => [200, 201, 202].includes(response.status))).toBe(true);
    expect(await rows('SELECT * FROM groups')).toHaveLength(1);
    expect(fetchMock).toHaveBeenCalledTimes(1);
    expect(await syncState()).toBe('synced');
  });
});

describe('referral code collisions', () => {
  it('retries with a fresh code when the database reports a collision', async () => {
    const codes = ['AAAAAAAAAA', 'AAAAAAAAAA', 'AAAAAAAAAA', 'BBBBBBBBBB'];
    const generate = () => codes.shift() as string;
    const first = (await (await register(registration, { deps: { generateReferralCode: generate } })).json()) as { referralCode: string };
    const second = (await (
      await register({ ...registration, submissionId: submissionB }, { deps: { generateReferralCode: generate } })
    ).json()) as { referralCode: string };

    expect(first.referralCode).toBe('AAAAAAAAAA');
    expect(second.referralCode).toBe('BBBBBBBBBB');
  });

  it('gives up after a bounded number of collisions without partial rows', async () => {
    await register();
    const [{ referral_code: taken }] = await rows<{ referral_code: string }>('SELECT referral_code FROM groups');
    const generate = vi.fn(() => taken);
    const fetchMock = upstream();
    const response = await register(
      { ...registration, submissionId: submissionB, email: 'other@example.com' },
      { deps: { generateReferralCode: generate }, fetch: fetchMock },
    );

    expect(response.status).toBe(503);
    expect(generate).toHaveBeenCalledTimes(5);
    expect(fetchMock).not.toHaveBeenCalled();
    expect(await rows('SELECT * FROM groups')).toHaveLength(1);
    expect(await rows('SELECT * FROM organisers')).toHaveLength(1);
  });
});

describe('D1 and HubSpot partial failures', () => {
  it('keeps the group when HubSpot returns a server error and never resubmits an uncertain outcome', async () => {
    const fetchMock = upstream(502);
    const first = await register(registration, { fetch: fetchMock });
    const replay = await register(registration, { fetch: fetchMock });

    expect(first.status).toBe(202);
    expect(await first.json()).toEqual({ referralCode: expect.any(String), synchronization: 'pending' });
    expect(replay.status).toBe(202);
    expect(fetchMock).toHaveBeenCalledTimes(1);
    expect(await syncState()).toBe('uncertain');
  });

  it('treats network failures as uncertain', async () => {
    const fetchMock = vi.fn<UpstreamFetch>(async () => { throw new TypeError('network'); });
    expect((await register(registration, { fetch: fetchMock })).status).toBe(202);
    expect(await syncState()).toBe('uncertain');
    await register(registration, { fetch: fetchMock });
    expect(fetchMock).toHaveBeenCalledTimes(1);
  });

  it('treats a provider timeout as uncertain', async () => {
    const hanging = vi.fn<UpstreamFetch>(
      (_input, init) =>
        new Promise((_resolve, reject) => {
          init?.signal?.addEventListener('abort', () => reject(new Error('aborted')));
        }),
    );
    const response = await register(registration, { fetch: hanging, deps: { submissionTimeoutMs: 5 } });
    expect(response.status).toBe(202);
    expect(await syncState()).toBe('uncertain');
  });

  it('records provider validation rejection for operators without retrying it', async () => {
    const fetchMock = upstream(400);
    expect((await register(registration, { fetch: fetchMock })).status).toBe(202);
    expect(await syncState()).toBe('rejected');
    await register(registration, { fetch: fetchMock });
    expect(fetchMock).toHaveBeenCalledTimes(1);
  });

  it.each([401, 403, 404, 429])('retries a definite non-delivery (%s) when the client replays', async (status) => {
    const fetchMock = vi.fn<UpstreamFetch>()
      .mockResolvedValueOnce(new Response(null, { status }))
      .mockResolvedValue(new Response(null, { status: 200 }));
    const first = await register(registration, { fetch: fetchMock });
    expect(first.status).toBe(202);
    expect(await syncState()).toBe('failed');

    const recovered = await register(registration, { fetch: fetchMock });
    expect(recovered.status).toBe(200);
    expect(await recovered.json()).toMatchObject({ synchronization: 'complete' });
    expect(fetchMock).toHaveBeenCalledTimes(2);
    expect(await rows('SELECT * FROM groups')).toHaveLength(1);
    const [row] = await rows<{ sync_attempts: number }>('SELECT sync_attempts FROM group_registrations');
    expect(row.sync_attempts).toBe(2);
  });

  it('survives HubSpot success followed by a failed outcome write and does not resubmit', async () => {
    const fetchMock = upstream();
    const flaky = failingDb((query) => query.includes("sync_state = ?"));
    const first = await register(registration, { fetch: fetchMock, env: { ...productionEnv, GROUPS_DB: flaky } });

    expect(first.status).toBe(202);
    expect(await syncState()).toBe('submitting');
    const replay = await register(registration, { fetch: fetchMock });
    expect(replay.status).toBe(202);
    expect(fetchMock).toHaveBeenCalledTimes(1);
  });

  it('does not contact HubSpot when the group cannot be stored', async () => {
    const fetchMock = upstream();
    const broken = {
      prepare: (query: string) => db.prepare(query),
      batch: async () => { throw new Error('D1_ERROR: simulated outage'); },
    };
    const response = await register(registration, { fetch: fetchMock, env: { ...productionEnv, GROUPS_DB: broken } });
    expect(response.status).toBe(503);
    expect(fetchMock).not.toHaveBeenCalled();
    expect(await rows('SELECT * FROM groups')).toEqual([]);
  });

  it('keeps the group and skips HubSpot when the attempt cannot be claimed, then recovers on replay', async () => {
    const fetchMock = upstream();
    const flaky = failingDb((query) => query.includes("SET sync_state = 'submitting'"));
    const first = await register(registration, { fetch: fetchMock, env: { ...productionEnv, GROUPS_DB: flaky } });
    expect(first.status).toBe(202);
    expect(fetchMock).not.toHaveBeenCalled();
    expect(await syncState()).toBe('pending');

    expect((await register(registration, { fetch: fetchMock })).status).toBe(200);
    expect(fetchMock).toHaveBeenCalledTimes(1);
  });

  it('never leaks provider bodies or submitted values in responses', async () => {
    const response = await register(registration, { fetch: upstream(500) });
    const text = await response.text();
    for (const secret of ['hidden', 'Alex', 'organiser@example.com', hmacSecret]) {
      expect(text).not.toContain(secret);
    }
  });
});

describe('group synchronization observability', () => {
  const spyOnLogs = () => vi.spyOn(console, 'error').mockImplementation(() => undefined);
  const logged = (spy: ReturnType<typeof spyOnLogs>) =>
    spy.mock.calls.map(([line]) => JSON.parse(String(line)) as Record<string, string>);

  it.each([
    ['HubSpot definitively rejects the form', () => upstream(400), 'group_sync_rejected', 'rejected', 'status_400'],
    ['HubSpot throttles', () => upstream(429), 'group_sync_failed', 'failed', 'status_429'],
    ['the form GUID is unknown', () => upstream(404), 'group_sync_failed', 'failed', 'status_404'],
    ['HubSpot has a service failure', () => upstream(503), 'group_sync_uncertain', 'uncertain', 'status_503'],
    [
      'the network fails',
      () => vi.fn<UpstreamFetch>(async () => { throw new TypeError('network'); }),
      'group_sync_uncertain',
      'uncertain',
      'network_error',
    ],
  ])('logs one privacy-safe event, and returns 202, when %s', async (_name, provider, event, state, detail) => {
    const spy = spyOnLogs();
    const response = await register(universityRegistration, { fetch: provider() });
    const events = logged(spy);

    expect(response.status).toBe(202);
    expect(await syncState()).toBe(state);
    expect(events).toEqual([
      { event, requestId: expect.any(String), submissionId: submissionA, providerDetail: detail },
    ]);
    const text = spy.mock.calls.map(([line]) => String(line)).join('\n');
    for (const forbidden of [
      'Alex', 'Morgan', 'organiser@example.com', 'Synthetic Hiking Society', 'Synthetic University',
      'Leeds', 'Chair', hmacSecret, 'hidden',
    ]) {
      expect(text).not.toContain(forbidden);
    }
    spy.mockRestore();
  });

  it('logs a provider timeout as uncertain with a timeout detail', async () => {
    const spy = spyOnLogs();
    const hanging = vi.fn<UpstreamFetch>(
      (_input, init) =>
        new Promise((_resolve, reject) => {
          init?.signal?.addEventListener('abort', () => reject(new Error('aborted')));
        }),
    );
    await register(registration, { fetch: hanging, deps: { submissionTimeoutMs: 5 } });

    expect(logged(spy)).toMatchObject([{ event: 'group_sync_uncertain', providerDetail: 'timeout' }]);
    spy.mockRestore();
  });

  it('does not log again when a non-replayable row is replayed', async () => {
    const spy = spyOnLogs();
    const fetchMock = upstream(400);
    await register(registration, { fetch: fetchMock });
    await register(registration, { fetch: fetchMock });
    await register(registration, { fetch: fetchMock });

    expect(fetchMock).toHaveBeenCalledTimes(1);
    expect(logged(spy)).toHaveLength(1);
    spy.mockRestore();
  });

  it('logs nothing for a confirmed registration or its replay', async () => {
    const spy = spyOnLogs();
    await register(registration);
    await register(registration);

    expect(spy).not.toHaveBeenCalled();
    spy.mockRestore();
  });

  it('logs each failed replay of a retryable row but not the recovery', async () => {
    const spy = spyOnLogs();
    const fetchMock = vi.fn<UpstreamFetch>()
      .mockResolvedValueOnce(new Response(null, { status: 429 }))
      .mockResolvedValueOnce(new Response(null, { status: 429 }))
      .mockResolvedValue(new Response(null, { status: 200 }));
    await register(registration, { fetch: fetchMock });
    await register(registration, { fetch: fetchMock });
    const recovered = await register(registration, { fetch: fetchMock });

    expect(recovered.status).toBe(200);
    expect(logged(spy).map((entry) => entry.event)).toEqual(['group_sync_failed', 'group_sync_failed']);
    spy.mockRestore();
  });

  it('logs when the attempt cannot be claimed', async () => {
    const spy = spyOnLogs();
    const flaky = failingDb((query) => query.includes("SET sync_state = 'submitting'"));
    await register(registration, { env: { ...productionEnv, GROUPS_DB: flaky } });

    expect(logged(spy)).toMatchObject([{ event: 'group_sync_claim_failed', submissionId: submissionA }]);
    spy.mockRestore();
  });

  it('logs when HubSpot answered but the outcome could not be recorded', async () => {
    const spy = spyOnLogs();
    const flaky = failingDb((query) => query.includes('sync_state = ?'));
    await register(registration, { env: { ...productionEnv, GROUPS_DB: flaky } });

    expect(logged(spy)).toMatchObject([
      { event: 'group_sync_outcome_not_recorded', outcome: 'synced', providerDetail: 'status_200' },
    ]);
    spy.mockRestore();
  });

  it('logs a storage failure without any registration data', async () => {
    const spy = spyOnLogs();
    const broken = {
      prepare: (query: string) => db.prepare(query),
      batch: async () => { throw new Error('D1_ERROR: simulated outage'); },
    };
    const response = await register(registration, { env: { ...productionEnv, GROUPS_DB: broken } });

    expect(response.status).toBe(503);
    expect(logged(spy)).toEqual([{ event: 'group_storage_failed', requestId: expect.any(String) }]);
    spy.mockRestore();
  });

  it.each([400, 502])('never resubmits a non-replayable row (%s) and keeps its submission ID', async (status) => {
    const fetchMock = upstream(status);
    const first = await register(registration, { fetch: fetchMock });
    const replay = await register(registration, { fetch: fetchMock });

    expect(first.status).toBe(202);
    expect(replay.status).toBe(202);
    expect(fetchMock).toHaveBeenCalledTimes(1);
    expect(await rows('SELECT submission_id FROM group_registrations')).toEqual([
      { submission_id: submissionA },
    ]);
  });
});

describe('loopback and staging adapters', () => {
  const localEnv: Env = {
    ...productionEnv,
    SOCIETY_SUBMISSIONS_ENABLED: undefined,
    HUBSPOT_SOCIETY_FORM_GUID: undefined,
    HUBSPOT_PORTAL_ID: undefined,
    REGISTRATION_SUBMISSIONS_ENABLED: 'true',
    LOCAL_DEVELOPMENT_ALLOWED_ORIGIN: 'http://localhost:3000',
    HUBSPOT_MOCK_SCENARIO: 'success',
  };

  it.each([
    ['success', 201, 'synced'],
    ['provider_rejection', 202, 'rejected'],
    ['rate_limited', 202, 'failed'],
    ['provider_unavailable', 202, 'uncertain'],
    ['timeout', 202, 'uncertain'],
  ])('maps the %s scenario without provider I/O', async (scenario, status, state) => {
    const fetchMock = upstream();
    const response = await send('http://localhost:8787/api/registrations/society', registration, {
      env: { ...localEnv, HUBSPOT_MOCK_SCENARIO: scenario },
      fetch: fetchMock,
    });
    expect(response.status).toBe(status);
    expect(fetchMock).not.toHaveBeenCalled();
    expect(await syncState()).toBe(state);
  });

  it('serves staging registration and lookup from staging D1 with no HubSpot I/O', async () => {
    const fetchMock = upstream();
    vi.stubGlobal('fetch', fetchMock);
    try {
      const stagingEnv = {
        STAGING_REGISTRATION_MOCK_ENABLED: 'true',
        REGISTRATION_RATE_LIMITER: allowed,
        GROUPS_DB: db,
        GROUPS_HMAC_SECRET: hmacSecret,
      };
      const created = await handleStagingRequest(
        new Request('https://staging.funapp.world/api/registrations/society', {
          method: 'POST',
          headers: { 'content-type': 'application/json' },
          body: JSON.stringify(registration),
        }),
        stagingEnv,
      );
      const { referralCode } = (await created.json()) as { referralCode: string };
      expect(created.status).toBe(201);
      await activate(referralCode);
      const resolved = await handleStagingRequest(
        new Request(`https://staging.funapp.world/api/groups/${referralCode.toLowerCase()}`),
        stagingEnv,
      );
      expect(resolved.status).toBe(200);
      expect(await resolved.json()).toEqual({ referralCode, displayName: 'Hiking Society' });
      expect(fetchMock).not.toHaveBeenCalled();

      const wrongHost = await handleStagingRequest(
        new Request('https://funapp.world/api/groups/AAAAAAAAAA'),
        stagingEnv,
      );
      expect(wrongHost.status).toBe(404);
    } finally {
      vi.unstubAllGlobals();
    }
  });
});

describe('GET /api/groups/{code}', () => {
  async function createGroup(): Promise<string> {
    const { referralCode } = (await (await register()).json()) as { referralCode: string };
    return referralCode;
  }

  it('exposes only the approved display name and code for an active group', async () => {
    const code = await createGroup();
    await activate(code, 'Approved Name');
    const response = await lookup(code.toLowerCase());

    expect(response.status).toBe(200);
    expect(await response.json()).toEqual({ referralCode: code, displayName: 'Approved Name' });
    expect(response.headers.get('cache-control')).toBe('no-store');
  });

  it('never exposes the unreviewed or submitted name', async () => {
    const code = await createGroup();
    expect(await (await lookup(code)).text()).not.toContain('Synthetic Hiking Society');
    await activate(code, 'Reviewed Name');
    expect(await (await lookup(code)).text()).not.toContain('Synthetic Hiking Society');
  });

  it('keeps the code valid and the name hidden after an operator rejects the name', async () => {
    const code = await createGroup();
    await db
      .prepare(
        "UPDATE groups SET name_status = 'rejected', name_reviewed_at = 1 WHERE referral_code = ? AND name_status = 'pending'",
      )
      .bind(code)
      .run();
    const response = await lookup(code);
    expect(response.status).toBe(200);
    expect(await response.json()).toEqual({ referralCode: code, displayName: null });
  });

  it('can withdraw an approved name without invalidating the code', async () => {
    const code = await createGroup();
    await activate(code, 'Approved Name');
    await db
      .prepare(
        "UPDATE groups SET name_status = 'rejected', public_display_name = NULL, name_reviewed_at = 2 WHERE referral_code = ?",
      )
      .bind(code)
      .run();
    expect(await (await lookup(code)).json()).toEqual({ referralCode: code, displayName: null });
  });

  it('enforces consistent review states in the database', async () => {
    const code = await createGroup();
    const attempt = (sql: string) => db.prepare(sql).bind(code).run();
    await expect(attempt("UPDATE groups SET name_status = 'approved', name_reviewed_at = 1 WHERE referral_code = ?")).rejects.toThrow();
    await expect(attempt("UPDATE groups SET public_display_name = 'Sneaky' WHERE referral_code = ?")).rejects.toThrow();
    await expect(attempt("UPDATE groups SET name_status = 'rejected' WHERE referral_code = ?")).rejects.toThrow();
    await expect(attempt("UPDATE groups SET name_status = 'bogus' WHERE referral_code = ?")).rejects.toThrow();
  });

  it.each(['suspended', 'archived'])('treats %s groups as unknown', async (status) => {
    const code = await createGroup();
    await activate(code);
    await db.prepare('UPDATE groups SET status = ? WHERE referral_code = ?').bind(status, code).run();
    expect((await lookup(code)).status).toBe(404);
  });

  it('returns 404 for an unknown well-formed code and 400 for malformed codes', async () => {
    expect((await lookup('ZZZZZZZZZZ')).status).toBe(404);
    for (const bad of ['short', 'ABCDE0O1I2', 'ABCDE234567']) {
      expect((await lookup(bad)).status).toBe(400);
    }
  });

  it('answers 405 to non-GET methods and 404 to deeper paths', async () => {
    const post = await send(lookupUrl('AAAAAAAAAA'), {}, { method: 'POST' });
    expect(post.status).toBe(405);
    expect(post.headers.get('allow')).toBe('GET');
    const deeper = await send('https://funapp.world/api/groups/AAAAAAAAAA/members', undefined, { method: 'GET' });
    expect(deeper.status).toBe(404);
  });

  it('returns 503 when the database is unavailable', async () => {
    const broken = failingDb(() => true);
    expect((await lookup('AAAAAAAAAA', { env: { ...productionEnv, GROUPS_DB: broken } })).status).toBe(503);
  });
});

describe('waitlist attribution and group associations (persistence only)', () => {
  async function activeGroup(submissionId: string, name: string): Promise<string> {
    const { referralCode } = (await (
      await register({ ...registration, submissionId, groupName: name })
    ).json()) as { referralCode: string };
    await activate(referralCode, name);
    return referralCode;
  }

  it('records the original referral once and ignores later changes', async () => {
    const first = await activeGroup(submissionA, 'First');
    const second = await activeGroup(submissionB, 'Second');
    const id = await recordWaitlistRegistrant(db, { id: crypto.randomUUID(), emailHmac: 'a'.repeat(64), originalReferralCode: first, now: 1 });
    const again = await recordWaitlistRegistrant(db, { id: crypto.randomUUID(), emailHmac: 'a'.repeat(64), originalReferralCode: second, now: 2 });
    const [row] = await rows<{ code: string }>(
      'SELECT g.referral_code AS code FROM waitlist_registrants w JOIN groups g ON g.id = w.original_referral_group_id',
    );

    expect(again).toBe(id);
    expect(row.code).toBe(first);
    await expect(
      db.prepare('UPDATE waitlist_registrants SET original_referral_group_id = NULL').run(),
    ).rejects.toThrow(/immutable/);
    await expect(
      db.prepare('UPDATE waitlist_registrants SET original_referral_group_id = (SELECT id FROM groups WHERE referral_code = ?)').bind(second).run(),
    ).rejects.toThrow(/immutable/);
  });

  it('keeps a registrant with no original referral unattributed forever', async () => {
    const group = await activeGroup(submissionA, 'First');
    const id = await recordWaitlistRegistrant(db, { id: crypto.randomUUID(), emailHmac: 'b'.repeat(64), now: 1 });
    await addGroupAssociation(db, id, group, 2);
    await recordWaitlistRegistrant(db, { id: crypto.randomUUID(), emailHmac: 'b'.repeat(64), originalReferralCode: group, now: 3 });
    const [row] = await rows<{ original_referral_group_id: string | null }>('SELECT original_referral_group_id FROM waitlist_registrants');
    expect(row.original_referral_group_id).toBeNull();
  });

  it('supports several self-reported associations distinct from the original referral', async () => {
    const first = await activeGroup(submissionA, 'First');
    const second = await activeGroup(submissionB, 'Second');
    const id = await recordWaitlistRegistrant(db, { id: crypto.randomUUID(), emailHmac: 'c'.repeat(64), originalReferralCode: first, now: 1 });

    expect(await addGroupAssociation(db, id, second, 2)).toBe(true);
    expect(await addGroupAssociation(db, id, second, 3)).toBe(false);
    expect(await addGroupAssociation(db, id, first, 4)).toBe(true);
    expect(await rows('SELECT * FROM group_associations')).toHaveLength(2);
    expect(await addGroupAssociation(db, id, 'ZZZZZZZZZZ', 5)).toBe(false);
  });

  it('attributes and associates to a group whose name is still pending review', async () => {
    await register();
    const [{ referral_code: pending }] = await rows<{ referral_code: string }>('SELECT referral_code FROM groups');
    const id = await recordWaitlistRegistrant(db, { id: crypto.randomUUID(), emailHmac: 'd'.repeat(64), originalReferralCode: pending, now: 1 });
    expect(await addGroupAssociation(db, id, pending, 2)).toBe(true);
    const [row] = await rows<{ original_referral_group_id: string | null }>('SELECT original_referral_group_id FROM waitlist_registrants');
    expect(row.original_referral_group_id).not.toBeNull();
  });

  it.each(['suspended', 'archived'])('cannot associate with or attribute to a %s group', async (status) => {
    await register();
    await db.prepare('UPDATE groups SET status = ?').bind(status).run();
    const [{ referral_code: code }] = await rows<{ referral_code: string }>('SELECT referral_code FROM groups');
    const id = await recordWaitlistRegistrant(db, { id: crypto.randomUUID(), emailHmac: 'd'.repeat(64), originalReferralCode: code, now: 1 });
    expect(await addGroupAssociation(db, id, code, 2)).toBe(false);
    const [row] = await rows<{ original_referral_group_id: string | null }>('SELECT original_referral_group_id FROM waitlist_registrants');
    expect(row.original_referral_group_id).toBeNull();
  });

  it('keeps group identity permanent and protects referenced groups', async () => {
    const code = await activeGroup(submissionA, 'First');
    await expect(db.prepare('UPDATE groups SET referral_code = ?').bind('ZZZZZZZZZZ').run()).rejects.toThrow(/permanent/);
    await expect(db.prepare('UPDATE groups SET id = ?').bind(crypto.randomUUID()).run()).rejects.toThrow(/permanent/);
    await expect(db.prepare('DELETE FROM groups WHERE referral_code = ?').bind(code).run()).rejects.toThrow();
  });
});

describe('Here & Now referral attribution over HTTP', () => {
  const hereAndNowUrl = 'https://funapp.world/api/registrations/here-and-now';
  const hereAndNowGuid = '11111111-1111-1111-1111-111111111111';
  const hereAndNowEnv: Env = {
    ...productionEnv,
    HUBSPOT_HERE_AND_NOW_FORM_GUID: hereAndNowGuid,
    HERE_AND_NOW_SUBMISSIONS_ENABLED: 'true',
  };
  const member = {
    firstName: 'Sam',
    lastName: 'Rivers',
    email: 'Member@Example.com',
    age: 24,
    marketingConsent: false,
  };

  const joinWaitlist = (body: unknown, options = {}) =>
    send(hereAndNowUrl, body, { env: hereAndNowEnv, ...options });

  async function newGroupCode(): Promise<string> {
    const { referralCode } = (await (await register()).json()) as {
      referralCode: string;
    };
    return referralCode;
  }

  const attribution = () =>
    rows<{ code: string | null; associated: string }>(
      'SELECT g.referral_code AS code, ' +
        '(SELECT group_concat(a.group_id) FROM group_associations a WHERE a.registrant_id = w.id) AS associated ' +
        'FROM waitlist_registrants w LEFT JOIN groups g ON g.id = w.original_referral_group_id',
    );

  const claims = () =>
    rows<{ state: string; outcome: string; attempts: number }>(
      'SELECT state, outcome, attempts FROM waitlist_referral_claims',
    );

  it('persists the original referral and association for a group whose name is pending', async () => {
    const code = await newGroupCode();
    const fetchMock = upstream();
    const response = await joinWaitlist({ ...member, referralCode: code.toLowerCase() }, { fetch: fetchMock });
    const [row] = await attribution();

    expect(response.status).toBe(204);
    expect(response.headers.get('x-referral-attribution')).toBe('applied');
    expect(await claims()).toMatchObject([{ state: 'applied', outcome: 'accepted' }]);
    expect(row.code).toBe(code);
    expect(row.associated).not.toBeNull();
    expect(await rows('SELECT * FROM group_associations')).toHaveLength(1);
    // HubSpot receives the unchanged Here & Now fields, never the referral.
    const sent = JSON.parse(fetchMock.mock.calls[0][1]!.body as string) as { fields: { name: string }[] };
    expect(sent.fields.map((field) => field.name)).toEqual([
      'firstname',
      'lastname',
      'email',
      'age',
      'marketing_consent',
    ]);
  });

  it('stores only keyed digests of the email, never personal details', async () => {
    const code = await newGroupCode();
    await joinWaitlist({ ...member, referralCode: code });
    const [row] = await rows<Record<string, unknown>>('SELECT * FROM waitlist_registrants');

    expect(Object.keys(row).sort()).toEqual(['created_at', 'email_hmac', 'id', 'original_referral_group_id']);
    expect(JSON.stringify(row)).not.toContain('example.com');
    expect(JSON.stringify(row)).not.toContain('Sam');
  });

  it('leaves ordinary registrations unattributed and untouched', async () => {
    const fetchMock = upstream();
    const response = await joinWaitlist(member, { fetch: fetchMock });

    expect(response.status).toBe(204);
    expect(fetchMock).toHaveBeenCalledTimes(1);
    expect(await rows('SELECT * FROM waitlist_registrants')).toHaveLength(0);
  });

  it('registers normally and records nothing when the code is unknown or inactive', async () => {
    const code = await newGroupCode();
    const unknown = await joinWaitlist({ ...member, referralCode: 'ZZZZZZZZZZ' });
    await db.prepare("UPDATE groups SET status = 'suspended'").run();
    const suspended = await joinWaitlist({ ...member, email: 'other@example.com', referralCode: code });
    const stored = await rows<{ original_referral_group_id: string | null }>(
      'SELECT original_referral_group_id FROM waitlist_registrants',
    );

    expect([unknown.status, suspended.status]).toEqual([204, 204]);
    expect(stored.every((row) => row.original_referral_group_id === null)).toBe(true);
    expect(await rows('SELECT * FROM group_associations')).toHaveLength(0);
  });

  it.each(['too-short', 'AAAAAAAAA0', 'x'.repeat(40), 42])(
    'rejects a malformed referral code %s as an invalid request',
    async (referralCode) => {
      const fetchMock = upstream();
      const response = await joinWaitlist({ ...member, referralCode }, { fetch: fetchMock });

      expect(response.status).toBe(400);
      expect(fetchMock).not.toHaveBeenCalled();
    },
  );

  it('does not accept a client-supplied group name or id', async () => {
    const code = await newGroupCode();
    const response = await joinWaitlist({ ...member, referralCode: code, groupName: 'Injected' });

    expect(response.status).toBe(400);
    expect(await rows('SELECT * FROM waitlist_registrants')).toHaveLength(0);
  });

  it('does not accept a referral code on the Founding Friend route', async () => {
    const code = await newGroupCode();
    const response = await send('https://funapp.world/api/registrations/founding-friend', {
      ...member,
      country: 'United Kingdom',
      age: 31,
      referralCode: code,
    }, {
      env: {
        ...hereAndNowEnv,
        FOUNDING_FRIEND_SUBMISSIONS_ENABLED: 'true',
        HUBSPOT_FOUNDING_FRIEND_FORM_GUID: '22222222-2222-2222-2222-222222222222',
      },
    });

    expect(response.status).toBe(400);
  });

  it('keeps the original referral when the same member joins again through another group', async () => {
    const first = await newGroupCode();
    await register({ ...registration, submissionId: submissionB, groupName: 'Second' });
    const [{ referral_code: second }] = await rows<{ referral_code: string }>(
      'SELECT referral_code FROM groups WHERE referral_code <> ?',
      first,
    );
    await joinWaitlist({ ...member, referralCode: first });
    await joinWaitlist({ ...member, referralCode: second });
    const stored = await attribution();

    expect(stored).toHaveLength(1);
    expect(stored[0].code).toBe(first);
  });

  it('fails closed before any provider call when the intent cannot be recorded', async () => {
    const code = await newGroupCode();
    const fetchMock = upstream();
    const response = await joinWaitlist(
      { ...member, referralCode: code },
      { env: { ...hereAndNowEnv, GROUPS_DB: failingDb(() => true) }, fetch: fetchMock },
    );

    expect(response.status).toBe(503);
    expect(fetchMock).not.toHaveBeenCalled();
    expect(response.headers.get('x-referral-attribution')).toBeNull();
  });

  it('keeps ordinary registrations working while D1 is down', async () => {
    const fetchMock = upstream();
    const response = await joinWaitlist(member, {
      env: { ...hereAndNowEnv, GROUPS_DB: failingDb(() => true) },
      fetch: fetchMock,
    });

    expect(response.status).toBe(204);
    expect(fetchMock).toHaveBeenCalledTimes(1);
  });

  it('abandons the claim and records no attribution when HubSpot declines', async () => {
    const code = await newGroupCode();
    const response = await joinWaitlist({ ...member, referralCode: code }, { fetch: upstream(400) });

    expect(response.status).toBe(422);
    expect(await claims()).toMatchObject([{ state: 'abandoned', outcome: 'rejected' }]);
    expect(await rows('SELECT * FROM waitlist_registrants')).toHaveLength(0);
  });

  it.each([
    ['a server error', () => upstream(503)],
    ['a network failure', () => vi.fn<UpstreamFetch>(async () => { throw new Error('offline'); })],
  ])('keeps the claim pending and uncertain after %s, then applies it on a successful retry', async (_name, failing) => {
    const code = await newGroupCode();
    const spy = vi.spyOn(console, 'error').mockImplementation(() => undefined);
    const first = await joinWaitlist({ ...member, referralCode: code }, { fetch: failing() });

    expect(first.status).toBe(503);
    expect(await claims()).toMatchObject([{ state: 'pending', outcome: 'uncertain', attempts: 1 }]);
    expect(await rows('SELECT * FROM waitlist_registrants')).toHaveLength(0);
    expect(spy).toHaveBeenCalledWith(expect.stringContaining('provider_outcome_uncertain'));

    const retry = await joinWaitlist({ ...member, referralCode: code });

    expect(retry.status).toBe(204);
    expect(retry.headers.get('x-referral-attribution')).toBe('applied');
    expect(await claims()).toMatchObject([{ state: 'applied', outcome: 'accepted', attempts: 2 }]);
    spy.mockRestore();
  });

  it('keeps an applied claim applied and accepted when the member registers again', async () => {
    const code = await newGroupCode();
    await joinWaitlist({ ...member, referralCode: code });
    const again = await joinWaitlist({ ...member, referralCode: code });

    expect(again.headers.get('x-referral-attribution')).toBe('applied');
    expect(await claims()).toMatchObject([{ state: 'applied', outcome: 'accepted', attempts: 2 }]);
    expect(await rows('SELECT * FROM waitlist_registrants')).toHaveLength(1);
    expect(await rows('SELECT * FROM group_associations')).toHaveLength(1);
  });

  it('reopens an abandoned claim when the member retries', async () => {
    const code = await newGroupCode();
    await joinWaitlist({ ...member, referralCode: code }, { fetch: upstream(400) });
    const retry = await joinWaitlist({ ...member, referralCode: code });

    expect(retry.headers.get('x-referral-attribution')).toBe('applied');
    expect(await claims()).toMatchObject([{ state: 'applied', attempts: 2 }]);
  });

  it.each([
    ['400', 400, 422],
    ['429', 429, 429],
  ])('keeps an earlier uncertain outcome visible when a retry is then refused with %s', async (_name, status, expected) => {
    const code = await newGroupCode();
    const spy = vi.spyOn(console, 'error').mockImplementation(() => undefined);
    await joinWaitlist({ ...member, referralCode: code }, { fetch: upstream(503) });
    const retry = await joinWaitlist({ ...member, referralCode: code }, { fetch: upstream(status) });

    expect(retry.status).toBe(expected);
    expect(await claims()).toMatchObject([{ state: 'pending', outcome: 'uncertain', attempts: 2 }]);
    expect(
      await rows("SELECT * FROM waitlist_referral_claims WHERE state = 'pending' ORDER BY created_at"),
    ).toHaveLength(1);
    expect(await rows('SELECT * FROM waitlist_registrants')).toHaveLength(0);
    spy.mockRestore();
  });

  it('applies a claim that was uncertain and is then accepted', async () => {
    const code = await newGroupCode();
    const spy = vi.spyOn(console, 'error').mockImplementation(() => undefined);
    await joinWaitlist({ ...member, referralCode: code }, { fetch: upstream(503) });
    await joinWaitlist({ ...member, referralCode: code }, { fetch: upstream(400) });
    const accepted = await joinWaitlist({ ...member, referralCode: code });

    expect(accepted.headers.get('x-referral-attribution')).toBe('applied');
    expect(await claims()).toMatchObject([{ state: 'applied', outcome: 'accepted', attempts: 3 }]);
    expect(await attribution()).toMatchObject([{ code }]);
    spy.mockRestore();
  });

  it('treats an earlier crash or D1 failure after acceptance as uncertain on the next attempt', async () => {
    const code = await newGroupCode();
    const spy = vi.spyOn(console, 'error').mockImplementation(() => undefined);
    await joinWaitlist(
      { ...member, referralCode: code },
      {
        env: { ...hereAndNowEnv, GROUPS_DB: failingDb((query) => query.includes('INSERT INTO waitlist_registrants')) },
      },
    );
    expect(await claims()).toMatchObject([{ state: 'pending', outcome: 'unknown' }]);
    await joinWaitlist({ ...member, referralCode: code }, { fetch: upstream(400) });

    expect(await claims()).toMatchObject([{ state: 'pending', outcome: 'uncertain', attempts: 2 }]);
    spy.mockRestore();
  });

  it('abandons only a claim with no earlier uncertainty, and a fresh attempt after abandonment', async () => {
    const code = await newGroupCode();
    await joinWaitlist({ ...member, referralCode: code }, { fetch: upstream(429) });
    expect(await claims()).toMatchObject([{ state: 'abandoned', outcome: 'rejected', attempts: 1 }]);

    await joinWaitlist({ ...member, referralCode: code }, { fetch: upstream(400) });
    expect(await claims()).toMatchObject([{ state: 'abandoned', outcome: 'rejected', attempts: 2 }]);
    expect(await rows("SELECT * FROM waitlist_referral_claims WHERE state = 'pending'")).toHaveLength(0);
  });

  it('never changes an applied claim when a later attempt is refused or uncertain', async () => {
    const code = await newGroupCode();
    await joinWaitlist({ ...member, referralCode: code });
    await joinWaitlist({ ...member, referralCode: code }, { fetch: upstream(400) });
    await joinWaitlist({ ...member, referralCode: code }, { fetch: upstream(503) });

    expect(await claims()).toMatchObject([{ state: 'applied', outcome: 'accepted', attempts: 3 }]);
  });

  it('keeps concurrent attempts conservative: a refusal cannot abandon a claim another attempt may satisfy', async () => {
    const code = await newGroupCode();
    const spy = vi.spyOn(console, 'error').mockImplementation(() => undefined);
    const responses = await Promise.all([
      joinWaitlist({ ...member, referralCode: code }, { fetch: upstream(400) }),
      joinWaitlist({ ...member, referralCode: code }, { fetch: upstream(400) }),
    ]);

    expect(responses.map((response) => response.status)).toEqual([422, 422]);
    const [claim] = await claims();
    expect(claim.attempts).toBe(2);
    expect(['pending', 'abandoned']).toContain(claim.state);
    if (claim.state === 'abandoned') {
      expect(claim.outcome).toBe('rejected');
    } else {
      expect(claim.outcome).toBe('uncertain');
    }
    spy.mockRestore();
  });

  it('is explicit and recoverable when D1 fails after HubSpot accepted', async () => {
    const code = await newGroupCode();
    const spy = vi.spyOn(console, 'error').mockImplementation(() => undefined);
    const fetchMock = upstream();
    const response = await joinWaitlist(
      { ...member, referralCode: code },
      {
        env: {
          ...hereAndNowEnv,
          GROUPS_DB: failingDb((query) => query.includes('INSERT INTO waitlist_registrants')),
        },
        fetch: fetchMock,
      },
    );

    expect(response.status).toBe(204);
    expect(response.headers.get('x-referral-attribution')).toBe('pending');
    expect(await claims()).toMatchObject([{ state: 'pending', outcome: 'unknown' }]);
    expect(await rows('SELECT * FROM waitlist_registrants')).toHaveLength(0);
    expect(spy).toHaveBeenCalledWith(expect.stringContaining('d1_write_failed'));
    expect(spy).toHaveBeenCalledWith(expect.stringContaining('pending_after_accept'));
    for (const [line] of spy.mock.calls) {
      expect(String(line)).not.toContain('example.com');
      expect(String(line)).not.toContain(code);
    }

    const replay = await joinWaitlist({ ...member, referralCode: code }, { fetch: fetchMock });
    expect(replay.headers.get('x-referral-attribution')).toBe('applied');
    expect(await attribution()).toMatchObject([{ code }]);
    spy.mockRestore();
  });

  it('does not report attribution that was not made when the group is suspended mid-flight', async () => {
    const code = await newGroupCode();
    const suspendingFetch = vi.fn<UpstreamFetch>(async () => {
      await db.prepare("UPDATE groups SET status = 'suspended'").run();
      return new Response(null, { status: 200 });
    });
    const response = await joinWaitlist({ ...member, referralCode: code }, { fetch: suspendingFetch });

    expect(response.status).toBe(204);
    expect(response.headers.get('x-referral-attribution')).toBe('pending');
    expect(await claims()).toMatchObject([{ state: 'pending' }]);
    expect(await rows('SELECT * FROM group_associations')).toHaveLength(0);
    expect((await attribution())[0]?.code ?? null).toBeNull();
  });

  it('collapses concurrent referred requests from one member into one attribution', async () => {
    const code = await newGroupCode();
    const results = await Promise.all(
      [1, 2, 3].map(() => joinWaitlist({ ...member, referralCode: code })),
    );

    expect(results.map((r) => r.status)).toEqual([204, 204, 204]);
    expect(await rows('SELECT * FROM waitlist_registrants')).toHaveLength(1);
    expect(await rows('SELECT * FROM group_associations')).toHaveLength(1);
    expect(await claims()).toMatchObject([{ state: 'applied', outcome: 'accepted' }]);
  });

  it.each([
    ['pending name', async () => undefined, true],
    ['approved name', async (code: string) => activate(code), true],
    ['rejected name', async () => {
      await db.prepare("UPDATE groups SET name_status = 'rejected', name_reviewed_at = 1").run();
    }, true],
    ['suspended group', async () => { await db.prepare("UPDATE groups SET status = 'suspended'").run(); }, false],
    ['archived group', async () => { await db.prepare("UPDATE groups SET status = 'archived'").run(); }, false],
    ['unknown code', null, false],
  ] as const)('referral lifecycle: %s', async (_name, prepare, attributed) => {
    const code = await newGroupCode();
    if (prepare !== null) {
      await prepare(code);
    }
    const response = await joinWaitlist({
      ...member,
      referralCode: prepare === null ? 'ZZZZZZZZZZ' : code,
    });

    expect(response.status).toBe(204);
    expect(response.headers.get('x-referral-attribution')).toBe(attributed ? 'applied' : null);
    expect(await claims()).toHaveLength(attributed ? 1 : 0);
    expect((await attribution())[0]?.code ?? null).toBe(attributed ? code : null);
  });

  it('never stores an email address or name in the claim table', async () => {
    const code = await newGroupCode();
    await joinWaitlist({ ...member, referralCode: code });
    const [row] = await rows<Record<string, unknown>>('SELECT * FROM waitlist_referral_claims');

    expect(Object.keys(row).sort()).toEqual([
      'applied_at', 'attempts', 'created_at', 'email_hmac', 'group_id', 'outcome', 'state', 'updated_at',
    ]);
    expect(JSON.stringify(row)).not.toMatch(/example\.com|Sam|Rivers/i);
  });

  it('preserves ordinary registration without touching the claim table', async () => {
    const fetchMock = upstream();
    const response = await joinWaitlist(member, { fetch: fetchMock });

    expect(response.status).toBe(204);
    expect(response.headers.get('x-referral-attribution')).toBeNull();
    expect(await claims()).toHaveLength(0);
  });

  it('ignores the code while groups are not enabled', async () => {
    const code = await newGroupCode();
    const response = await joinWaitlist(
      { ...member, referralCode: code },
      { env: { ...hereAndNowEnv, SOCIETY_SUBMISSIONS_ENABLED: 'false' } },
    );

    expect(response.status).toBe(204);
    expect(await rows('SELECT * FROM waitlist_registrants')).toHaveLength(0);
  });

  it('persists to the staging database through the no-I/O staging adapter', async () => {
    const code = await newGroupCode();
    const stagingEnv = {
      STAGING_REGISTRATION_MOCK_ENABLED: 'true',
      REGISTRATION_RATE_LIMITER: allowed,
      GROUPS_DB: db,
      GROUPS_HMAC_SECRET: hmacSecret,
    };
    const response = await handleStagingRequest(
      new Request('https://staging.funapp.world/api/registrations/here-and-now', {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ ...member, referralCode: code }),
      }),
      stagingEnv,
    );

    expect(response.status).toBe(204);
    expect((await attribution())[0].code).toBe(code);
  });
});
