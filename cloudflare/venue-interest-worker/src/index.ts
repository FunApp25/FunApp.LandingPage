import { hubSpotCountryValues } from './hubspot-country-values';
import { keyedDigest } from './groups/identifiers';
import {
  generateReferralCode,
  normalizeReferralCode,
} from './groups/referral-code';
import {
  registerGroup,
  GroupsStorageError,
  type SyncOutcome,
  type SynchronizationEvent,
} from './groups/registration';
import {
  applyReferralClaim,
  recordReferralClaim,
  recordReferralClaimOutcome,
  resolveActiveGroup,
  type D1Like,
} from './groups/repository';

export interface RateLimiter {
  limit(options: { key: string }): Promise<{ success: boolean }>;
}

export interface Env {
  HUBSPOT_PORTAL_ID?: string;
  HUBSPOT_VENUE_FORM_GUID?: string;
  HUBSPOT_FORM_GUID?: string;
  HUBSPOT_HERE_AND_NOW_FORM_GUID?: string;
  HUBSPOT_FOUNDING_FRIEND_FORM_GUID?: string;
  HUBSPOT_SOCIETY_FORM_GUID?: string;
  SOCIETY_SUBMISSIONS_ENABLED?: string;
  GROUPS_DB?: D1Like;
  /** Server-only key for email and payload digests. Permanent once groups exist. */
  GROUPS_HMAC_SECRET?: string;
  REGISTRATION_SUBMISSIONS_ENABLED?: string;
  HERE_AND_NOW_SUBMISSIONS_ENABLED?: string;
  FOUNDING_FRIEND_SUBMISSIONS_ENABLED?: string;
  REGISTRATION_RATE_LIMITER?: RateLimiter;
  LOCAL_DEVELOPMENT_ALLOWED_ORIGIN?: string;
  HUBSPOT_MOCK_SCENARIO?: string;
}

export type UpstreamFetch = (
  input: RequestInfo | URL,
  init?: RequestInit,
) => Promise<Response>;

export interface WorkerDependencies {
  upstreamFetch?: UpstreamFetch;
  submissionTimeoutMs?: number;
  registrationRateLimiter?: RateLimiter;
  registrationProvider?: 'hubspot' | 'staging_mock';
  generateReferralCode?: () => string;
  now?: () => number;
}

const venueEndpointPath = '/api/venue-interest';
const hereAndNowEndpointPath = '/api/registrations/here-and-now';
const foundingFriendEndpointPath = '/api/registrations/founding-friend';
const societyEndpointPath = '/api/registrations/society';
const groupLookupPathPattern = /^\/api\/groups\/([^/]+)$/;
const maxRequestBodyBytes = 16 * 1024;
const hubSpotSubmissionTimeoutMs = 10_000;

const venueAllowedFields = new Set([
  'venueName',
  'venueType',
  'chainStatus',
  'venueCount',
  'venueCapacity',
  'website',
  'firstName',
  'lastName',
  'role',
  'email',
  'phoneNumber',
]);
const registrationSharedFields = [
  'firstName',
  'lastName',
  'email',
  'age',
  'gender',
  'usageReason',
  'marketingConsent',
] as const;
// `referralCode` is an optional group invitation code, accepted only here.
const hereAndNowAllowedFields = new Set([
  ...registrationSharedFields,
  'referralCode',
]);
const foundingFriendAllowedFields = new Set([
  ...registrationSharedFields,
  'country',
]);
const societyAllowedFields = new Set([
  'submissionId',
  'typeOfGroup',
  'groupName',
  'school',
  'city',
  'firstName',
  'lastName',
  'role',
  'email',
  'approximateMembers',
  'intendedUses',
  'marketingConsent',
]);
// Canonical HubSpot option values (verified against the portal), sent
// unchanged. `school`, `role`, `group_name` and `city` are plain text.
const universitySocietyType = 'University society';
const typeOfGroupValues = new Set([
  universitySocietyType,
  'Sports club',
  'Fitness group',
  'Hobby club',
  'Community group',
  'Volunteering group',
  'Faith or cultural group',
  'Social group',
  'Other',
]);
const intendedUseValues = new Set([
  'Run events',
  'Find new members',
  'Promote socials',
  'Venue discounts',
]);
// Internal values of the HubSpot Contact property `numemployees`.
const approximateMembersValues = new Set([
  '1-5',
  '5-25',
  '25-50',
  '50-100',
  '100-500',
  '500-1000',
  '1000+',
]);
const contactObjectTypeId = '0-1';
const companyObjectTypeId = '0-2';
const genderValues = new Set([
  'Man',
  'Woman',
  'Non-binary',
  'Prefer not to answer',
]);
const mockScenarios = new Set([
  'success',
  'provider_rejection',
  'rate_limited',
  'provider_unavailable',
  'network_failure',
  'timeout',
]);

const venueEmailPattern = /^(?!.*\.\.)[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]{1,64}@(?:[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?\.)+[A-Za-z]{2,63}$/;
const registrationEmailPattern = /^(?!.*\.\.)(?!\.)[A-Za-z0-9.!#$%&'*+/=?^_`{|}~-]{1,64}(?<!\.)@(?:[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?\.)+[A-Za-z]{2,63}$/;
const websiteHostPattern = /^(?:[A-Za-z0-9](?:[A-Za-z0-9-]{0,61}[A-Za-z0-9])?\.)+[A-Za-z]{2,63}$/;
const guidPattern = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
const lineBreakPattern = /[\r\n]/;
const whitespacePattern = /\s/;

class InvalidRequestError extends Error {}
class RequestBodyTooLargeError extends Error {}

interface VenueInterest {
  venueName: string;
  venueType?: string;
  chainStatus?: 'Independent' | 'Part of chain';
  venueCount?: number;
  venueCapacity?: number;
  website: string;
  firstName: string;
  lastName: string;
  role: string;
  email: string;
  phoneNumber?: string;
}

interface UserRegistration {
  firstName: string;
  lastName: string;
  email: string;
  age: number;
  gender?: string;
  usageReason?: string;
  marketingConsent: boolean;
  country?: string;
  /** Canonical group invitation code (Here & Now only), validated by the D1 lookup. */
  referralCode?: string;
}

interface HubSpotField {
  /** Set only by the Group form, whose City is a Company property. */
  objectTypeId?: string;
  name: string;
  value: string;
}

type RegistrationWorkflow = 'here-and-now' | 'founding-friend';

interface SocietyRegistration {
  submissionId: string;
  typeOfGroup: string;
  groupName: string;
  /** Required for, and only accepted with, the University society type. */
  school?: string;
  city?: string;
  firstName: string;
  lastName: string;
  role: string;
  email: string;
  approximateMembers?: string;
  intendedUses: string[];
  marketingConsent: boolean;
}

type Endpoint =
  | { kind: 'venue' }
  | { kind: 'registration'; workflow: RegistrationWorkflow }
  | { kind: 'society' }
  | { kind: 'group-lookup'; code: string };

type RegistrationAvailability = 'enabled' | 'disabled' | 'invalid';

/** Handles all first-party form endpoints owned by the existing Worker. */
export async function handleRequest(
  request: Request,
  env: Env,
  dependencies: WorkerDependencies = {},
): Promise<Response> {
  const requestId = crypto.randomUUID();
  const url = new URL(request.url);
  const endpoint = endpointForPath(url.pathname);
  const corsHeaders = localDevelopmentCorsHeaders(request, env);

  if (endpoint === null) {
    return errorResponse(404, 'not_found', requestId);
  } else if (
    request.method === 'OPTIONS' &&
    endpoint.kind !== 'venue' &&
    corsHeaders !== null
  ) {
    return new Response(null, { status: 204, headers: corsHeaders });
  }

  const allowedMethod = endpoint.kind === 'group-lookup' ? 'GET' : 'POST';
  if (request.method !== allowedMethod) {
    return errorResponse(
      405,
      'method_not_allowed',
      requestId,
      { Allow: allowedMethod },
      corsHeaders,
    );
  } else if (endpoint.kind === 'society' || endpoint.kind === 'group-lookup') {
    return handleGroupsRequest(
      request,
      endpoint,
      env,
      dependencies,
      requestId,
      corsHeaders,
    );
  }

  const usesStagingMock =
    endpoint.kind === 'registration' &&
    dependencies.registrationProvider === 'staging_mock';
  const portalId = env.HUBSPOT_PORTAL_ID;
  let formGuid: string | null;
  if (endpoint.kind === 'registration') {
    const usesMock = usesStagingMock || isLoopbackHostname(url.hostname);
    const configuredValue = usesMock
      ? env.REGISTRATION_SUBMISSIONS_ENABLED
      : endpoint.workflow === 'here-and-now'
        ? env.HERE_AND_NOW_SUBMISSIONS_ENABLED
        : env.FOUNDING_FRIEND_SUBMISSIONS_ENABLED;
    const availability = registrationAvailability(configuredValue);

    if (availability === 'disabled') {
      return errorResponse(
        503,
        'service_unavailable',
        requestId,
        {},
        corsHeaders,
      );
    } else if (availability === 'invalid') {
      return errorResponse(500, 'unexpected', requestId, {}, corsHeaders);
    }

    if (!hasValidMockConfiguration(env, url)) {
      return errorResponse(500, 'unexpected', requestId, {}, corsHeaders);
    }

    formGuid = registrationFormGuid(endpoint.workflow, env, usesMock);
    const rateLimiter =
      dependencies.registrationRateLimiter ?? env.REGISTRATION_RATE_LIMITER;

    if (
      rateLimiter === undefined ||
      (!usesStagingMock && (formGuid === null || !hasValidPortalId(portalId)))
    ) {
      return errorResponse(500, 'unexpected', requestId, {}, corsHeaders);
    }

    let rateLimitSucceeded: boolean;

    try {
      const rateLimitResult = await rateLimiter.limit({
        key: registrationRateLimitKey(request, url.pathname),
      });
      rateLimitSucceeded = rateLimitResult.success;
    } catch {
      return errorResponse(
        503,
        'service_unavailable',
        requestId,
        {},
        corsHeaders,
      );
    }

    if (!rateLimitSucceeded) {
      return errorResponse(429, 'rate_limited', requestId, {}, corsHeaders);
    }
  } else {
    if (!hasValidMockConfiguration(env, url)) {
      return errorResponse(500, 'unexpected', requestId, {}, corsHeaders);
    }
    formGuid = venueFormGuid(env);
  }

  if (!isJsonContentType(request.headers.get('content-type'))) {
    return errorResponse(
      400,
      'invalid_request',
      requestId,
      {},
      corsHeaders,
    );
  }

  let fields: HubSpotField[];
  let registrationForAttribution: UserRegistration | undefined;

  try {
    const body = await readLimitedBody(request);

    if (endpoint.kind === 'venue') {
      fields = venueToHubSpotFields(parseVenueInterest(body));
    } else {
      const registration = parseRegistration(body, endpoint.workflow);
      fields = registrationToHubSpotFields(registration);
      registrationForAttribution = registration;
    }
  } catch (error) {
    if (
      error instanceof InvalidRequestError ||
      error instanceof RequestBodyTooLargeError
    ) {
      return errorResponse(
        400,
        'invalid_request',
        requestId,
        {},
        corsHeaders,
      );
    } else {
      return errorResponse(500, 'unexpected', requestId, {}, corsHeaders);
    }
  }

  if (!usesStagingMock && (formGuid === null || !hasConfiguredText(portalId))) {
    return errorResponse(500, 'unexpected', requestId, {}, corsHeaders);
  }

  // A referred registration records its intent durably BEFORE any provider
  // call. If that is impossible nothing is submitted, so nothing can be
  // accepted upstream and then lose its referral.
  const attribution =
    registrationForAttribution === undefined
      ? null
      : await beginReferralAttribution(
          registrationForAttribution,
          env,
          dependencies,
          usesStagingMock || isLoopbackHostname(url.hostname),
          requestId,
        );

  if (attribution === 'unavailable') {
    return errorResponse(503, 'service_unavailable', requestId, {}, corsHeaders);
  }

  const conclude = (
    response: Response,
    outcome: ProviderOutcome,
  ): Promise<Response> =>
    concludeReferralAttribution(
      attribution,
      response,
      outcome,
      env,
      dependencies,
      requestId,
    );
  const registrationSucceeded = (): Promise<Response> =>
    conclude(
      new Response(null, { status: 204, headers: corsHeaders ?? {} }),
      'accepted',
    );

  if (usesStagingMock) {
    return registrationSucceeded();
  }

  if (formGuid === null || !hasConfiguredText(portalId)) {
    return errorResponse(500, 'unexpected', requestId, {}, corsHeaders);
  }

  const mockResponse = localMockResponse(env, requestId, corsHeaders);

  if (mockResponse !== null) {
    return conclude(
      mockResponse,
      mockResponse.status === 204
        ? 'accepted'
        : mockResponse.status === 422 || mockResponse.status === 429
          ? 'rejected'
          : 'uncertain',
    );
  }

  const controller = new AbortController();
  const timeoutMs =
    dependencies.submissionTimeoutMs ?? hubSpotSubmissionTimeoutMs;
  const timeout = setTimeout(() => controller.abort(), timeoutMs);
  const upstreamFetch = dependencies.upstreamFetch ?? fetch;
  let hubSpotResponse: Response;

  try {
    hubSpotResponse = await upstreamFetch(
      buildHubSpotEndpoint(portalId, formGuid),
      {
        method: 'POST',
        headers: { 'content-type': 'application/json' },
        body: JSON.stringify({ fields }),
        signal: controller.signal,
      },
    );
  } catch {
    // A timeout or network error may still have reached HubSpot.
    return conclude(
      errorResponse(503, 'service_unavailable', requestId, {}, corsHeaders),
      'uncertain',
    );
  } finally {
    clearTimeout(timeout);
  }

  if (hubSpotResponse.status === 200) {
    return registrationSucceeded();
  } else if (hubSpotResponse.status === 400) {
    return conclude(
      errorResponse(422, 'submission_rejected', requestId, {}, corsHeaders),
      'rejected',
    );
  } else if (hubSpotResponse.status === 429) {
    return conclude(
      errorResponse(429, 'rate_limited', requestId, {}, corsHeaders),
      'rejected',
    );
  } else if (hubSpotResponse.status >= 500 && hubSpotResponse.status <= 599) {
    return conclude(
      errorResponse(503, 'service_unavailable', requestId, {}, corsHeaders),
      'uncertain',
    );
  } else {
    return conclude(
      errorResponse(500, 'unexpected', requestId, {}, corsHeaders),
      'uncertain',
    );
  }
}

/** Backwards-compatible export retained for existing Worker tests/users. */
export const handleVenueInterestRequest = handleRequest;

export const worker = {
  fetch(request: Request, env: Env): Promise<Response> {
    return handleRequest(request, env);
  },
};

export default worker;

type GroupsEndpoint = Extract<Endpoint, { kind: 'society' | 'group-lookup' }>;

/** Group registration and public code resolution, backed by D1. */
async function handleGroupsRequest(
  request: Request,
  endpoint: GroupsEndpoint,
  env: Env,
  dependencies: WorkerDependencies,
  requestId: string,
  corsHeaders: Headers | null,
): Promise<Response> {
  const url = new URL(request.url);
  const usesStagingMock = dependencies.registrationProvider === 'staging_mock';
  const usesMock = usesStagingMock || isLoopbackHostname(url.hostname);
  const availability = registrationAvailability(
    usesMock
      ? env.REGISTRATION_SUBMISSIONS_ENABLED
      : env.SOCIETY_SUBMISSIONS_ENABLED,
  );
  const db = env.GROUPS_DB;
  const rateLimiter =
    dependencies.registrationRateLimiter ?? env.REGISTRATION_RATE_LIMITER;
  const formGuid = societyFormGuid(env);
  const secret = env.GROUPS_HMAC_SECRET;

  if (availability === 'disabled') {
    return errorResponse(503, 'service_unavailable', requestId, {}, corsHeaders);
  } else if (
    availability === 'invalid' ||
    !hasValidMockConfiguration(env, url) ||
    db === undefined ||
    rateLimiter === undefined ||
    (endpoint.kind === 'society' &&
      (typeof secret !== 'string' ||
        secret.length < 32 ||
        (!usesMock && (formGuid === null || !hasValidPortalId(env.HUBSPOT_PORTAL_ID)))))
  ) {
    return errorResponse(500, 'unexpected', requestId, {}, corsHeaders);
  }

  let rateLimitSucceeded: boolean;
  try {
    // One bucket per route and IP: a per-code key would not slow enumeration.
    const rateLimitResult = await rateLimiter.limit({
      key: registrationRateLimitKey(
        request,
        endpoint.kind === 'society' ? societyEndpointPath : '/api/groups',
      ),
    });
    rateLimitSucceeded = rateLimitResult.success;
  } catch {
    return errorResponse(503, 'service_unavailable', requestId, {}, corsHeaders);
  }

  if (!rateLimitSucceeded) {
    return errorResponse(429, 'rate_limited', requestId, {}, corsHeaders);
  } else if (endpoint.kind === 'group-lookup') {
    return resolveGroup(db, endpoint.code, requestId, corsHeaders);
  } else if (!isJsonContentType(request.headers.get('content-type'))) {
    return errorResponse(400, 'invalid_request', requestId, {}, corsHeaders);
  }

  let registration: SocietyRegistration;
  try {
    registration = parseSocietyRegistration(await readLimitedBody(request));
  } catch (error) {
    if (
      error instanceof InvalidRequestError ||
      error instanceof RequestBodyTooLargeError
    ) {
      return errorResponse(400, 'invalid_request', requestId, {}, corsHeaders);
    } else {
      return errorResponse(500, 'unexpected', requestId, {}, corsHeaders);
    }
  }

  const portalId = env.HUBSPOT_PORTAL_ID;
  const submissionTimeoutMs =
    dependencies.submissionTimeoutMs ?? hubSpotSubmissionTimeoutMs;
  const upstreamFetch = dependencies.upstreamFetch ?? fetch;
  const normalizedEmail = registration.email.trim().toLowerCase();
  // Coarse provider detail for operator logs: an HTTP status or a failure kind.
  let providerDetail: string | undefined;
  const hubSpotEndpoint =
    !usesMock && formGuid !== null && hasValidPortalId(portalId)
      ? buildHubSpotEndpoint(portalId, formGuid)
      : null;

  try {
    const result = await registerGroup(
      {
        db,
        now: dependencies.now ?? Date.now,
        newId: () => crypto.randomUUID(),
        generateReferralCode:
          dependencies.generateReferralCode ?? generateReferralCode,
        observe: (submissionId, event) =>
          logGroupSynchronization(submissionId, event, providerDetail, requestId),
        submit: () => {
          const fields = societyToHubSpotFields(registration);
          if (usesStagingMock) {
            return Promise.resolve('synced');
          } else if (usesMock) {
            return Promise.resolve(localMockOutcome(env.HUBSPOT_MOCK_SCENARIO));
          } else if (hubSpotEndpoint !== null) {
            return deliverToHubSpot(
              hubSpotEndpoint,
              fields,
              upstreamFetch,
              submissionTimeoutMs,
              (detail) => {
                providerDetail = detail;
              },
            );
          } else {
            return Promise.resolve('failed');
          }
        },
      },
      {
        submissionId: registration.submissionId,
        groupName: registration.groupName,
        emailHmac: await keyedDigest(secret as string, 'email-v1', normalizedEmail),
        payloadHmac: await keyedDigest(
          secret as string,
          'group-registration-v2',
          // Every submitted field, so any change to a reused submissionId is a
          // conflict. Selections are order-insensitive.
          JSON.stringify([
            registration.typeOfGroup,
            registration.groupName,
            registration.school ?? null,
            registration.city ?? null,
            registration.firstName,
            registration.lastName,
            registration.role,
            normalizedEmail,
            registration.approximateMembers ?? null,
            [...registration.intendedUses].sort(),
            registration.marketingConsent,
          ]),
        ),
      },
    );

    if (result.kind === 'conflict') {
      return errorResponse(409, 'submission_conflict', requestId, {}, corsHeaders);
    } else if (result.kind === 'name_rejected') {
      return errorResponse(400, 'group_name_not_allowed', requestId, {}, corsHeaders);
    } else {
      return jsonResponse(
        result.synchronization === 'pending' ? 202 : result.created ? 201 : 200,
        {
          referralCode: result.referralCode,
          synchronization: result.synchronization,
        },
        corsHeaders,
      );
    }
  } catch (error) {
    logOperatorEvent(
      error instanceof GroupsStorageError
        ? 'group_storage_failed'
        : 'group_registration_unexpected',
      requestId,
    );
    return error instanceof GroupsStorageError
      ? errorResponse(503, 'service_unavailable', requestId, {}, corsHeaders)
      : errorResponse(500, 'unexpected', requestId, {}, corsHeaders);
  }
}

/**
 * Structured, personal-data-free signal for group synchronization trouble.
 * `submissionId` is a random client UUID that locates the D1 ledger row
 * (`group_registrations`); no name, email, code or form value is logged.
 */
function logGroupSynchronization(
  submissionId: string,
  event: SynchronizationEvent,
  providerDetail: string | undefined,
  requestId: string,
): void {
  if (event.kind === 'claim_failed') {
    logOperatorEvent('group_sync_claim_failed', requestId, { submissionId });
  } else if (event.kind === 'outcome_not_recorded') {
    logOperatorEvent('group_sync_outcome_not_recorded', requestId, {
      submissionId,
      outcome: event.outcome,
      providerDetail,
    });
  } else {
    logOperatorEvent(`group_sync_${event.outcome}`, requestId, {
      submissionId,
      providerDetail,
    });
  }
}

async function resolveGroup(
  db: D1Like,
  rawCode: string,
  requestId: string,
  corsHeaders: Headers | null,
): Promise<Response> {
  const code = normalizeReferralCode(rawCode);

  if (code === null) {
    return errorResponse(400, 'invalid_request', requestId, {}, corsHeaders);
  }

  try {
    const group = await resolveActiveGroup(db, code);
    return group === null
      ? errorResponse(404, 'not_found', requestId, {}, corsHeaders)
      : jsonResponse(
          200,
          { referralCode: group.referralCode, displayName: group.displayName },
          corsHeaders,
        );
  } catch {
    return errorResponse(503, 'service_unavailable', requestId, {}, corsHeaders);
  }
}

function societyFormGuid(env: Env): string | null {
  const formGuid = env.HUBSPOT_SOCIETY_FORM_GUID;
  const otherForms = [
    venueFormGuid(env),
    env.HUBSPOT_HERE_AND_NOW_FORM_GUID,
    env.HUBSPOT_FOUNDING_FRIEND_FORM_GUID,
  ];

  if (
    typeof formGuid === 'string' &&
    guidPattern.test(formGuid) &&
    !otherForms.some(
      (other) =>
        typeof other === 'string' &&
        other.toLowerCase() === formGuid.toLowerCase(),
    )
  ) {
    return formGuid;
  } else {
    return null;
  }
}

function parseSocietyRegistration(body: string): SocietyRegistration {
  const parsed = parseJsonObject(body, societyAllowedFields);
  const submissionId = requiredSingleLineText(parsed, 'submissionId', 36);
  const typeOfGroup = requiredSingleLineText(parsed, 'typeOfGroup', 64);
  const groupName = requiredSingleLineText(parsed, 'groupName', 120);
  const school = optionalSingleLineText(parsed, 'school', 256);
  const city = optionalSingleLineText(parsed, 'city', 256);
  const firstName = requiredSingleLineText(parsed, 'firstName', 256);
  const lastName = requiredSingleLineText(parsed, 'lastName', 256);
  const role = requiredSingleLineText(parsed, 'role', 256);
  const email = requiredSingleLineText(parsed, 'email', 254);
  const approximateMembers = optionalSingleLineText(
    parsed,
    'approximateMembers',
    32,
  );
  const intendedUses = optionalIntendedUses(parsed);
  const marketingConsent = requiredBoolean(parsed, 'marketingConsent');
  const isUniversity = typeOfGroup === universitySocietyType;

  if (!guidPattern.test(submissionId) || !registrationEmailPattern.test(email)) {
    throw new InvalidRequestError();
  } else if (!typeOfGroupValues.has(typeOfGroup)) {
    throw new InvalidRequestError();
  } else if (
    (isUniversity && school === undefined) ||
    (!isUniversity && school !== undefined)
  ) {
    throw new InvalidRequestError();
  } else if (
    approximateMembers !== undefined &&
    !approximateMembersValues.has(approximateMembers)
  ) {
    throw new InvalidRequestError();
  } else {
    return {
      submissionId: submissionId.toLowerCase(),
      typeOfGroup,
      groupName,
      school,
      city,
      firstName,
      lastName,
      role,
      email,
      approximateMembers,
      intendedUses,
      marketingConsent,
    };
  }
}

/** Absent or empty means none; entries are distinct canonical HubSpot options. */
function optionalIntendedUses(body: Record<string, unknown>): string[] {
  const value = body.intendedUses;

  if (value === undefined) {
    return [];
  } else if (
    !Array.isArray(value) ||
    value.some(
      (entry) => typeof entry !== 'string' || !intendedUseValues.has(entry),
    ) ||
    new Set(value).size !== value.length
  ) {
    throw new InvalidRequestError();
  } else {
    return value as string[];
  }
}

// The referral code is authoritative in D1 only and is never forwarded to HubSpot.
// Names, object types and values follow the existing "Fun App Group Form".
function societyToHubSpotFields(registration: SocietyRegistration): HubSpotField[] {
  const fields = [
    contactField('type_of_group', registration.typeOfGroup),
    contactField('group_name', registration.groupName),
  ];

  if (registration.school !== undefined) {
    fields.push(contactField('school', registration.school));
  }

  if (registration.city !== undefined) {
    // The form's "City or town" is the Company `city` property.
    fields.push({
      objectTypeId: companyObjectTypeId,
      name: 'city',
      value: registration.city,
    });
  }

  fields.push(
    contactField('firstname', registration.firstName),
    contactField('lastname', registration.lastName),
    contactField('jobtitle', registration.role),
    contactField('email', registration.email),
  );

  if (registration.approximateMembers !== undefined) {
    fields.push(contactField('numemployees', registration.approximateMembers));
  }

  if (registration.intendedUses.length > 0) {
    // One field, semicolon-joined without spaces: HubSpot's multiple-checkbox format.
    fields.push(
      contactField(
        'what_would_you_like_fun_app_for',
        registration.intendedUses.join(';'),
      ),
    );
  }

  fields.push(
    contactField('marketing_consent', registration.marketingConsent.toString()),
  );

  return fields;
}

function contactField(name: string, value: string): HubSpotField {
  return { objectTypeId: contactObjectTypeId, name, value };
}

function localMockOutcome(scenario: string | undefined): SyncOutcome {
  if (scenario === 'success') {
    return 'synced';
  } else if (scenario === 'provider_rejection') {
    return 'rejected';
  } else if (scenario === 'rate_limited') {
    return 'failed';
  } else {
    return 'uncertain';
  }
}

/**
 * One attempt, never retried here. Only statuses that prove HubSpot did not
 * process the submission are `failed`; timeouts, network errors, 5xx and
 * unrecognised statuses are `uncertain`.
 */
async function deliverToHubSpot(
  endpoint: URL,
  fields: HubSpotField[],
  upstreamFetch: UpstreamFetch,
  timeoutMs: number,
  observe: (detail: string) => void,
): Promise<SyncOutcome> {
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), timeoutMs);

  try {
    const response = await upstreamFetch(endpoint, {
      method: 'POST',
      headers: { 'content-type': 'application/json' },
      body: JSON.stringify({ fields }),
      signal: controller.signal,
    });

    observe(`status_${response.status}`);
    if (response.status === 200) {
      return 'synced';
    } else if (response.status === 400) {
      return 'rejected';
    } else if ([401, 403, 404, 429].includes(response.status)) {
      return 'failed';
    } else {
      return 'uncertain';
    }
  } catch {
    observe(controller.signal.aborted ? 'timeout' : 'network_error');
    return 'uncertain';
  } finally {
    clearTimeout(timeout);
  }
}

function jsonResponse(
  status: number,
  body: Record<string, string | null>,
  corsHeaders: Headers | null,
): Response {
  const headers = new Headers({
    'content-type': 'application/json; charset=utf-8',
    'cache-control': 'no-store',
  });

  if (corsHeaders !== null) {
    corsHeaders.forEach((value, name) => headers.set(name, value));
  }

  return new Response(JSON.stringify(body), { status, headers });
}

function endpointForPath(pathname: string): Endpoint | null {
  if (pathname === venueEndpointPath) {
    return { kind: 'venue' };
  } else if (pathname === hereAndNowEndpointPath) {
    return { kind: 'registration', workflow: 'here-and-now' };
  } else if (pathname === foundingFriendEndpointPath) {
    return { kind: 'registration', workflow: 'founding-friend' };
  } else if (pathname === societyEndpointPath) {
    return { kind: 'society' };
  }

  const groupLookup = groupLookupPathPattern.exec(pathname);
  if (groupLookup !== null) {
    return { kind: 'group-lookup', code: groupLookup[1] };
  } else {
    return null;
  }
}

function registrationAvailability(
  configuredValue: string | undefined,
): RegistrationAvailability {
  if (
    configuredValue === undefined ||
    (typeof configuredValue === 'string' && configuredValue.trim() === '')
  ) {
    return 'disabled';
  } else if (configuredValue === 'true') {
    return 'enabled';
  } else if (configuredValue === 'false') {
    return 'disabled';
  } else {
    return 'invalid';
  }
}

function registrationFormGuid(
  workflow: RegistrationWorkflow,
  env: Env,
  usesMock: boolean,
): string | null {
  const formGuid =
    workflow === 'here-and-now'
      ? env.HUBSPOT_HERE_AND_NOW_FORM_GUID
      : env.HUBSPOT_FOUNDING_FRIEND_FORM_GUID;

  if (!usesMock && workflow === 'founding-friend' && typeof formGuid === 'string') {
    const normalized = formGuid.toLowerCase();
    const hereAndNowForm = env.HUBSPOT_HERE_AND_NOW_FORM_GUID;
    if (
      normalized === venueFormGuid(env)?.toLowerCase() ||
      (typeof hereAndNowForm === 'string' && normalized === hereAndNowForm.toLowerCase())
    ) {
      return null;
    }
  }

  return typeof formGuid === 'string' && guidPattern.test(formGuid)
    ? formGuid
    : null;
}

function venueFormGuid(env: Env): string | null {
  const canonical = env.HUBSPOT_VENUE_FORM_GUID;
  const legacy = env.HUBSPOT_FORM_GUID;
  const formGuid = canonical ?? legacy;
  if (canonical !== undefined && legacy !== undefined &&
      (typeof canonical !== 'string' || typeof legacy !== 'string' ||
        canonical.toLowerCase() !== legacy.toLowerCase())) {
    return null;
  }
  return typeof formGuid === 'string' && guidPattern.test(formGuid) ? formGuid : null;
}

function hasValidPortalId(value: string | undefined): value is string {
  return typeof value === 'string' && /^\d+$/.test(value);
}

function hasConfiguredText(value: string | undefined): value is string {
  return typeof value === 'string' && value.trim().length > 0;
}

function hasValidMockConfiguration(env: Env, workerUrl: URL): boolean {
  const origin = env.LOCAL_DEVELOPMENT_ALLOWED_ORIGIN;
  const scenario = env.HUBSPOT_MOCK_SCENARIO;
  const isLocalWorker = isLoopbackHostname(workerUrl.hostname);

  if (!isLocalWorker) {
    return origin === undefined && scenario === undefined;
  } else if (origin === undefined || scenario === undefined) {
    return false;
  }

  try {
    const url = new URL(origin);
    return (
      url.origin === origin &&
      isLoopbackHostname(url.hostname) &&
      (url.protocol === 'http:' || url.protocol === 'https:') &&
      mockScenarios.has(scenario)
    );
  } catch {
    return false;
  }
}

function isLoopbackHostname(hostname: string): boolean {
  return (
    hostname === 'localhost' || hostname === '127.0.0.1' || hostname === '[::1]'
  );
}

function localDevelopmentCorsHeaders(
  request: Request,
  env: Env,
): Headers | null {
  const configuredOrigin = env.LOCAL_DEVELOPMENT_ALLOWED_ORIGIN;
  const requestOrigin = request.headers.get('origin');

  if (
    configuredOrigin !== undefined &&
    requestOrigin === configuredOrigin &&
    hasValidMockConfiguration(env, new URL(request.url))
  ) {
    const headers = new Headers();
    headers.set('access-control-allow-origin', configuredOrigin);
    headers.set('access-control-allow-methods', 'GET, POST, OPTIONS');
    headers.set('access-control-allow-headers', 'content-type');
    headers.set('vary', 'Origin');
    return headers;
  } else {
    return null;
  }
}

function localMockResponse(
  env: Env,
  requestId: string,
  corsHeaders: Headers | null,
): Response | null {
  const scenario = env.HUBSPOT_MOCK_SCENARIO;

  if (scenario === undefined) {
    return null;
  } else if (scenario === 'success') {
    return new Response(null, { status: 204, headers: corsHeaders ?? {} });
  } else if (scenario === 'provider_rejection') {
    return errorResponse(
      422,
      'submission_rejected',
      requestId,
      {},
      corsHeaders,
    );
  } else if (scenario === 'rate_limited') {
    return errorResponse(429, 'rate_limited', requestId, {}, corsHeaders);
  } else {
    return errorResponse(
      503,
      'service_unavailable',
      requestId,
      {},
      corsHeaders,
    );
  }
}

function registrationRateLimitKey(request: Request, pathname: string): string {
  const connectingIp = request.headers.get('cf-connecting-ip') ?? 'unknown';
  return `${pathname}:${connectingIp}`;
}

function isJsonContentType(contentType: string | null): boolean {
  return (
    contentType?.split(';', 1)[0]?.trim().toLowerCase() ===
    'application/json'
  );
}

async function readLimitedBody(request: Request): Promise<string> {
  const contentLength = request.headers.get('content-length');
  const declaredLength = contentLength === null ? null : Number(contentLength);

  if (
    declaredLength !== null &&
    Number.isFinite(declaredLength) &&
    declaredLength > maxRequestBodyBytes
  ) {
    throw new RequestBodyTooLargeError();
  }

  if (request.body === null) {
    return '';
  }

  const reader = request.body.getReader();
  const chunks: Uint8Array[] = [];
  let totalBytes = 0;

  try {
    let chunk = await reader.read();

    while (!chunk.done) {
      totalBytes += chunk.value.byteLength;

      if (totalBytes > maxRequestBodyBytes) {
        await reader.cancel();
        throw new RequestBodyTooLargeError();
      } else {
        chunks.push(chunk.value);
        chunk = await reader.read();
      }
    }
  } finally {
    reader.releaseLock();
  }

  const body = new Uint8Array(totalBytes);
  let offset = 0;

  for (const chunk of chunks) {
    body.set(chunk, offset);
    offset += chunk.byteLength;
  }

  try {
    return new TextDecoder('utf-8', { fatal: true }).decode(body);
  } catch {
    throw new InvalidRequestError();
  }
}

function parseVenueInterest(body: string): VenueInterest {
  const parsed = parseJsonObject(body, venueAllowedFields);
  const venueName = requiredSingleLineText(parsed, 'venueName', 512);
  const venueType = optionalSingleLineText(parsed, 'venueType', 256);
  const chainStatus = optionalChainStatus(parsed);
  const venueCount = optionalPositiveInteger(parsed, 'venueCount');
  const venueCapacity = optionalPositiveInteger(parsed, 'venueCapacity');
  const website = requiredSingleLineText(parsed, 'website', 2048);
  const firstName = requiredSingleLineText(parsed, 'firstName', 256);
  const lastName = requiredSingleLineText(parsed, 'lastName', 256);
  const role = requiredSingleLineText(parsed, 'role', 256);
  const email = requiredSingleLineText(parsed, 'email', 320);
  const phoneNumber = optionalSingleLineText(parsed, 'phoneNumber', 64);

  if (!isWebsite(website) || !venueEmailPattern.test(email)) {
    throw new InvalidRequestError();
  } else if (phoneNumber !== undefined && !/^\d+$/.test(phoneNumber)) {
    throw new InvalidRequestError();
  } else if (venueCount !== undefined && chainStatus !== 'Part of chain') {
    throw new InvalidRequestError();
  }

  return {
    venueName,
    venueType,
    chainStatus,
    venueCount,
    venueCapacity,
    website,
    firstName,
    lastName,
    role,
    email,
    phoneNumber,
  };
}

function parseRegistration(
  body: string,
  workflow: RegistrationWorkflow,
): UserRegistration {
  const allowedFields =
    workflow === 'here-and-now'
      ? hereAndNowAllowedFields
      : foundingFriendAllowedFields;
  const parsed = parseJsonObject(body, allowedFields);
  const firstName = requiredSingleLineText(parsed, 'firstName');
  const lastName = requiredSingleLineText(parsed, 'lastName');
  const email = requiredSingleLineText(parsed, 'email');
  const age = requiredInteger(parsed, 'age');
  const gender = optionalSingleLineText(parsed, 'gender');
  const usageReason = optionalText(parsed, 'usageReason');
  const marketingConsent = requiredBoolean(parsed, 'marketingConsent');
  const country =
    workflow === 'founding-friend'
      ? requiredSingleLineText(parsed, 'country')
      : undefined;
  const rawReferralCode = optionalSingleLineText(parsed, 'referralCode', 32);
  const referralCode =
    rawReferralCode === undefined
      ? undefined
      : normalizeReferralCode(rawReferralCode);

  if (!registrationEmailPattern.test(email)) {
    throw new InvalidRequestError();
  } else if (workflow === 'founding-friend' && age < 18) {
    throw new InvalidRequestError();
  } else if (gender !== undefined && !genderValues.has(gender)) {
    throw new InvalidRequestError();
  } else if (country !== undefined && !hubSpotCountryValues.has(country)) {
    throw new InvalidRequestError();
  } else if (rawReferralCode !== undefined && referralCode === null) {
    throw new InvalidRequestError();
  }

  return {
    firstName,
    lastName,
    email,
    age,
    gender,
    usageReason,
    marketingConsent,
    country,
    referralCode: referralCode ?? undefined,
  };
}

function parseJsonObject(
  body: string,
  allowedFields: ReadonlySet<string>,
): Record<string, unknown> {
  let parsed: unknown;

  try {
    parsed = JSON.parse(body);
  } catch {
    throw new InvalidRequestError();
  }

  if (!isJsonObject(parsed)) {
    throw new InvalidRequestError();
  }

  for (const fieldName of Object.keys(parsed)) {
    if (!allowedFields.has(fieldName)) {
      throw new InvalidRequestError();
    }
  }

  return parsed;
}

function isJsonObject(value: unknown): value is Record<string, unknown> {
  return typeof value === 'object' && value !== null && !Array.isArray(value);
}

function requiredSingleLineText(
  body: Record<string, unknown>,
  fieldName: string,
  maximumLength = maxRequestBodyBytes,
): string {
  const value = body[fieldName];

  if (
    typeof value !== 'string' ||
    value.trim().length === 0 ||
    value.length > maximumLength ||
    lineBreakPattern.test(value)
  ) {
    throw new InvalidRequestError();
  }

  return value;
}

function optionalSingleLineText(
  body: Record<string, unknown>,
  fieldName: string,
  maximumLength = maxRequestBodyBytes,
): string | undefined {
  const value = optionalText(body, fieldName);

  if (
    value !== undefined &&
    (value.length > maximumLength || lineBreakPattern.test(value))
  ) {
    throw new InvalidRequestError();
  }

  return value;
}

function optionalText(
  body: Record<string, unknown>,
  fieldName: string,
): string | undefined {
  if (!(fieldName in body)) {
    return undefined;
  }

  const value = body[fieldName];

  if (typeof value !== 'string') {
    throw new InvalidRequestError();
  } else if (value.trim().length === 0) {
    return undefined;
  } else {
    return value;
  }
}

function requiredInteger(
  body: Record<string, unknown>,
  fieldName: string,
): number {
  const value = body[fieldName];

  if (typeof value === 'number' && Number.isSafeInteger(value)) {
    return value;
  } else {
    throw new InvalidRequestError();
  }
}

function requiredBoolean(
  body: Record<string, unknown>,
  fieldName: string,
): boolean {
  const value = body[fieldName];

  if (typeof value === 'boolean') {
    return value;
  } else {
    throw new InvalidRequestError();
  }
}

function optionalChainStatus(
  body: Record<string, unknown>,
): 'Independent' | 'Part of chain' | undefined {
  const chainStatus = optionalSingleLineText(body, 'chainStatus', 32);

  if (
    chainStatus === undefined ||
    chainStatus === 'Independent' ||
    chainStatus === 'Part of chain'
  ) {
    return chainStatus;
  } else {
    throw new InvalidRequestError();
  }
}

function optionalPositiveInteger(
  body: Record<string, unknown>,
  fieldName: string,
): number | undefined {
  if (!(fieldName in body)) {
    return undefined;
  }

  const value = body[fieldName];

  if (typeof value === 'number' && Number.isSafeInteger(value) && value >= 1) {
    return value;
  } else {
    throw new InvalidRequestError();
  }
}

function isWebsite(value: string): boolean {
  if (whitespacePattern.test(value) || value.includes('@')) {
    return false;
  }

  const candidate = value.includes('://') ? value : `https://${value}`;

  try {
    const url = new URL(candidate);
    return (
      (url.protocol === 'http:' || url.protocol === 'https:') &&
      websiteHostPattern.test(url.hostname)
    );
  } catch {
    return false;
  }
}

function buildHubSpotEndpoint(portalId: string, formGuid: string): URL {
  return new URL(
    `https://api.hsforms.com/submissions/v3/integration/submit/${encodeURIComponent(portalId)}/${encodeURIComponent(formGuid)}`,
  );
}

function venueToHubSpotFields(venueInterest: VenueInterest): HubSpotField[] {
  const fields: HubSpotField[] = [
    field('your_venue_s_name', venueInterest.venueName),
  ];

  addOptionalField(fields, 'type_of_venue', venueInterest.venueType);
  addOptionalField(
    fields,
    'independent_or_part_of_chain_',
    venueInterest.chainStatus,
  );
  addOptionalField(
    fields,
    'if_chain__number_of_venues',
    venueInterest.venueCount?.toString(),
  );
  addOptionalField(
    fields,
    'your_venue_s_capacity',
    venueInterest.venueCapacity?.toString(),
  );
  fields.push(
    field('website', venueInterest.website),
    field('firstname', venueInterest.firstName),
    field('lastname', venueInterest.lastName),
    field('role', venueInterest.role),
    field('email', venueInterest.email),
  );
  addOptionalField(fields, 'mobilephone', venueInterest.phoneNumber);
  return fields;
}

type ProviderOutcome = 'accepted' | 'rejected' | 'uncertain';

interface ReferralAttribution {
  emailHmac: string;
  referralCode: string;
}

/** Structured, personal-data-free signal for operators (Workers Logs). */
function logReferralEvent(event: string, requestId: string): void {
  logOperatorEvent(`here_and_now_referral_${event}`, requestId);
}

/** One JSON line for Workers Logs; callers must pass only non-personal fields. */
function logOperatorEvent(
  event: string,
  requestId: string,
  fields: Record<string, string | undefined> = {},
): void {
  console.error(JSON.stringify({ event, requestId, ...fields }));
}

/**
 * Records a referred member's intent as a `pending` claim before the provider
 * is called. Returns null when there is nothing to attribute (no code, groups
 * not enabled here, or a code that is unknown or no longer active), which is
 * ordinary registration; returns 'unavailable' when the claim could not be
 * stored, so the caller must not submit anything.
 */
async function beginReferralAttribution(
  registration: UserRegistration,
  env: Env,
  dependencies: WorkerDependencies,
  usesMock: boolean,
  requestId: string,
): Promise<ReferralAttribution | null | 'unavailable'> {
  const db = env.GROUPS_DB;
  const secret = env.GROUPS_HMAC_SECRET;
  const availability = registrationAvailability(
    usesMock
      ? env.REGISTRATION_SUBMISSIONS_ENABLED
      : env.SOCIETY_SUBMISSIONS_ENABLED,
  );

  if (
    registration.referralCode === undefined ||
    availability !== 'enabled' ||
    db === undefined ||
    typeof secret !== 'string' ||
    secret.length < 32
  ) {
    return null;
  }

  try {
    const emailHmac = await keyedDigest(
      secret,
      'email-v1',
      registration.email.trim().toLowerCase(),
    );
    const recorded = await recordReferralClaim(db, {
      emailHmac,
      referralCode: registration.referralCode,
      now: (dependencies.now ?? Date.now)(),
    });
    return recorded
      ? { emailHmac, referralCode: registration.referralCode }
      : null;
  } catch {
    logReferralEvent('claim_unavailable', requestId);
    return 'unavailable';
  }
}

/**
 * Settles the claim from the provider outcome and reports the result in the
 * `x-referral-attribution` header (`applied` or `pending`) on a confirmed
 * registration. `applied` is only claimed when the association was actually
 * written; any D1 failure leaves a visible `pending` claim for reconciliation.
 * The registration response itself is never changed by attribution trouble.
 */
async function concludeReferralAttribution(
  attribution: ReferralAttribution | null,
  response: Response,
  outcome: ProviderOutcome,
  env: Env,
  dependencies: WorkerDependencies,
  requestId: string,
): Promise<Response> {
  const db = env.GROUPS_DB;

  if (attribution !== null && db !== undefined) {
    const now = (dependencies.now ?? Date.now)();
    let state: 'applied' | 'pending' = 'pending';

    try {
      if (outcome === 'accepted') {
        const result = await applyReferralClaim(db, {
          ...attribution,
          registrantId: crypto.randomUUID(),
          now,
        });
        state = result === 'applied' ? 'applied' : 'pending';
      } else {
        await recordReferralClaimOutcome(db, { ...attribution, outcome, now });
      }
    } catch {
      logReferralEvent('d1_write_failed', requestId);
    }

    if (outcome === 'accepted') {
      response.headers.set('x-referral-attribution', state);
      if (state === 'pending') {
        logReferralEvent('pending_after_accept', requestId);
      }
    } else if (outcome === 'uncertain') {
      logReferralEvent('provider_outcome_uncertain', requestId);
    }
  }

  return response;
}

function registrationToHubSpotFields(
  registration: UserRegistration,
): HubSpotField[] {
  const fields = [
    field('firstname', registration.firstName),
    field('lastname', registration.lastName),
    field('email', registration.email),
    field('age', registration.age.toString()),
  ];
  addOptionalField(fields, 'gender', registration.gender);
  addOptionalField(fields, 'usage_reason', registration.usageReason);
  fields.push(
    field('marketing_consent', registration.marketingConsent.toString()),
  );
  addOptionalField(fields, 'country', registration.country);
  return fields;
}

function addOptionalField(
  fields: HubSpotField[],
  name: string,
  value: string | undefined,
): void {
  if (value !== undefined) {
    fields.push(field(name, value));
  }
}

function field(name: string, value: string): HubSpotField {
  return { name, value };
}

function errorResponse(
  status: number,
  code: string,
  requestId: string,
  additionalHeaders: HeadersInit = {},
  corsHeaders: Headers | null = null,
): Response {
  const headers = new Headers(additionalHeaders);
  headers.set('content-type', 'application/json; charset=utf-8');
  headers.set('cache-control', 'no-store');

  if (corsHeaders !== null) {
    corsHeaders.forEach((value, name) => headers.set(name, value));
  }

  return new Response(JSON.stringify({ code, requestId }), {
    status,
    headers,
  });
}
