# Fun App Landing Page

This repository owns the public Fun App website and landing page. The active
application is a Flutter Web-only project deployed through GitHub Pages.

## Where to start

- [`SPECIFICATIONS.md`](SPECIFICATIONS.md) is the authoritative source for
  product scope, technical decisions, open questions, and change policy.
- [`AGENTS.md`](AGENTS.md) tells coding agents how to work in this repository.
- `README.md` provides practical setup and contributor onboarding.

## Current repository state

- The active web-only Flutter package is `fun_app_landing_page`.
- All 13 surfaces in Figma `Landing Page - V1` now have a presentation-only
  Flutter implementation, including the Free, Here & Now, and Lifetime
  Membership cards and the Founding Friend explanation. The header remains
  fixed above the scrolling page, repeated header/footer navigation moves to
  the corresponding page sections, and the independently expandable FAQ
  supports its complete item surface. The localized header "Join the queue"
  CTA, Free Membership, Limited Offer queue CTA, Here & Now membership CTA,
  Lifetime Membership CTA, and Founding Friend CTA retain their approved labels
  and styling and navigate to the appropriate public form route. The
  `/#/here-and-now` and `/#/founding-friend` destinations use responsive
  branded forms with optional, unchecked marketing consent. Separate domain
  models, provider-neutral repository contracts, and application BLoCs own
  validation, pending, success, failure, duplicate prevention, and retry. The
  development can explicitly select the temporary direct HubSpot transport or
  a first-party local Worker transport backed by deterministic mocks. Without
  an explicit development selection, both development repositories fail closed.
  Production Flutter uses the same-origin registration Worker for both forms.
  Each form has an independent server-side flag that defaults to disabled.
  Forwarding requires Cloudflare routing, Worker configuration, and the
  approved HubSpot form. Production Stripe Checkout creation has its own
  disabled-by-default flag.
  A groups and societies registration backend (D1 plus the registration
  Worker, disabled by default in production) is paired with the Flutter group
  registration form at `/#/groups` and `/#/societies`, its shareable invitation
  thank-you page, and referral-aware Here & Now sign-up; see
  [Groups and societies registration](#groups-and-societies-registration-d1).
  The flows were exercised in Chrome against the local Worker and D1; a
  pixel-level comparison with Figma remains a design review item.
  Injected test repositories can confirm the existing Here & Now success
  presentation. After a confirmed Founding Friend registration, the separate
  payment workflow prepares a server-owned one-time Stripe-hosted Checkout for
  a £249 GBP base price, with Stripe Adaptive Pricing for localized payments.
  A payment return page shows confirmation and the purchase reference only
  after the payment Worker verifies the Checkout Session; it
  never claims that membership has been activated.
  The stable
  responsive presentation includes the mobile navigation menu, a mobile
  Research-statistics and Founding Friend carousels, restrained anchor/FAQ
  interaction motion, and
  one-time scroll accents only for Research Statistics, Membership pricing
  cards, Founding Friends, and Venue; the Hero and all other landing sections
  remain static. The first provider-neutral prospective-venue domain model and
  application form workflow now sit above one concrete provider-neutral
  repository. Dependency injection selects a deterministic development data
  source or the production first-party data source. Production submits
  provider-neutral venue leads through the same-origin, unauthenticated
  `/api/venue-interest` endpoint. The deployed Cloudflare Worker owns the
  HubSpot mapping behind that boundary; Flutter does not send HubSpot fields or
  identifiers. The Venue CTA navigates to the dedicated `/#/venues` page,
  whose responsive Figma-aligned shell contains the localized form backed by a
  fresh `VenueLeadFormBloc`. A confirmed submission replaces the form with the
  responsive full-page success presentation on the same route; refresh and
  re-entry create a fresh form lifecycle. Failures preserve the draft for
  retry. The success email and shared footer email open
  `mailto:info@funapp.world`. The
  form shows the approved informational privacy acknowledgement immediately
  before Send, provides an optional presentation-local checkbox, and links to
  the hosted Privacy Notice without adding a submitted consent field. The
  Privacy Notice is also discoverable through same-tab footer navigation at
  [https://funapp.world/#/privacy](https://funapp.world/#/privacy). The Venue
  form's inline Privacy Notice link remains a new-tab link so a draft is
  preserved.
  All five legal routes now load selected `en-GB` publications at runtime from
  `https://legal.funapp.world/manifest.json`; the legal repository is the sole
  content authority. The shared footer exposes Privacy Notice, Website Terms,
  Founding Friend purchase terms, User Agreement, and Acceptable Use Policy.
  Refund/cancellation and cookie placeholder routes remain restricted. The
  landing, form, success, Privacy, and legal-document shells share a
  viewport-aware scrolling layout: short content keeps the footer at the
  bottom of the viewport, while longer content and scaled text remain in the
  normal scroll flow without a fixed overlay. The
  Membership section is rendered between Connection and Limited Offer; its
  header and mobile-menu anchor is active. Production registration and Checkout
  creation follow the activation flags applied by the coordinated release.
- Reusable branding assets live under `assets/branding/`, with active widget
  paths centralized in project code. Figma assets consumed by implemented
  landing sections live under `assets/landing/`.
- Google Fonts typography remains implemented through `google_fonts`, but its
  required Manrope and Instrument Serif files are bundled under `assets/fonts/`.
  Runtime font fetching is disabled in the common bootstrap. When adding a
  family, weight, or style, add its correctly named official font file and
  applicable license asset, then keep the bootstrap license registration in sync.
- Release builds use `--no-web-resources-cdn` to load CanvasKit from the site's
  own `canvaskit/` directory. The engine's default Roboto Regular is declared in
  `pubspec.yaml` and bundled with its Apache 2.0 license; Manrope and Instrument
  Serif remain the application fonts. Roboto is the unmodified font from the
  pinned Flutter 3.47.2 SDK (`engine/src/flutter/txt/third_party/fonts/`, SHA-256
  `79e851404657dac2106b3d22ad256d47824a9a5765458edb72c9102a45816d95`).
  Default Roboto loading is separate from dynamic glyph fallback: unsupported
  characters (including user-entered scripts or emoji) may still request fonts
  from `fonts.gstatic.com`. No `fontFallbackBaseUrl` override or fallback
  disabling is applied. Instrument Serif lacks Belarusian glyphs; the existing
  engine fallback remains available, and bundled Manrope and Roboto cover the
  four current UI catalogs. This is not complete font self-hosting.
  Keep the renderer flag in every release command and run
  `puro dart run tool/verify_web_resources.dart` after artifact preparation.
  CanvasKit filenames are not version-hashed: retain host cache revalidation;
  do not add an immutable cache policy to `canvaskit/`.
- `web/index.html` shows a small HTML/CSS loading shell (logo and brand dots;
  its only text is the failure message described below) and inlines Flutter's generated bootstrap through the
  `{{flutter_bootstrap_js}}` template. The shell is removed on the engine's
  `flutter-first-frame` event. `bootstrapApp` first loads the Manrope and
  Instrument Serif fonts, the header logo and, on the landing route, the hero
  artwork (guarded by a 5-second timeout), because the engine reports its
  first frame before those assets arrive. Script or engine failures, unhandled
  rejections and a 30-second slow start reveal a reload message in the shell;
  its handlers and timer are removed at handoff so later errors cannot bring it
  back. The message is selected from the browser's languages (English,
  Spanish, Welsh, Belarusian; English fallback) because Flutter localization
  does not exist yet. The Spanish, Welsh and Belarusian wording is drafted
  and still needs native review; keep its language codes in step with
  `lib/l10n/` (`test/tool/loading_shell.test.mjs` checks this). Flutter
  semantics are enabled at startup through `enableWebSemantics()` (one
  app-lifetime handle); otherwise Flutter Web builds them only after a user
  activates its hidden accessibility placeholder. The landing hero, sign-up,
  Venue, Groups and Societies page titles are level-one headings, as the
  legal documents already were. Keep the exact production `robots` and
  `canonical` tags in `web/index.html`: the staging preparation tool rewrites
  them by exact match.
- Flutter localization supports complete application-UI catalogs for English,
  Spanish, Welsh, and Belarusian, with English as the source and unsupported-
  locale fallback language. Published legal documents remain English (`en-GB`); interface labels are
  localized without translating legal prose.
- Dart analysis follows the main Fun App Flutter project's
  `very_good_analysis` policy.
- GitHub Pages builds Flutter directly through `subosito/flutter-action@v2`
  and deploys `build/web` to
  [https://funapp.world](https://funapp.world).
- Web-root static inputs, including `CNAME` and `robots.txt`, live under `web/`.

The previous Astro implementation is retained under `archive/astro_site/` only
as deprecated historical, design, and content reference. It is not built or
deployed, and production work must not be implemented there.

## Setup

Flutter and Dart commands use the named Puro environment `fun-app-landing`,
which tracks Flutter stable.

For a fresh checkout:

```bash
puro create fun-app-landing stable
puro use fun-app-landing
puro flutter pub get
puro flutter gen-l10n
puro flutter pub run build_runner build
```

Puro records the local selection in `.puro.json`. That file is excluded
locally rather than committed, so each fresh checkout must create or select the
environment.

VS Code and VSCodium users should also generate local editor SDK settings:

```bash
puro use fun-app-landing --vscode --no-intellij
```

Those machine-specific settings remain ignored.

## Run Flutter Web

```bash
puro flutter run -d chrome -t lib/main_dev.dart --no-web-resources-cdn
```

Both entrypoints expose the Here & Now and Founding Friend forms. Their BLoCs
validate and attempt submission. Development remains fail-closed by default,
and does not load local HubSpot configuration. If the ignored local `.env`
does not exist, copy it from `.env.example`. Use only approved portal and
form identifiers for direct HubSpot testing. The Venue form identifier is retained
only as a local reference for configuring the Worker-specific `.dev.vars` file;
Flutter does not read it. The shared portal identifier and two registration
form identifiers configure only an explicitly configured temporary
direct-HubSpot development test:

```bash
puro flutter run -d chrome -t lib/main_dev.dart \
  --dart-define-from-file=.env \
  --dart-define=FUN_APP_REGISTRATION_TRANSPORT=direct_hubspot \
  --dart-define=FUN_APP_PAYMENT_TRANSPORT=deferred
```

These are public form identifiers, not credentials. Do not put private HubSpot
access tokens or secrets in Dart defines or a Flutter Web bundle. The direct
transport sends no `legalConsentOptions`; independently verify each form's
required fields and legal-consent settings in HubSpot before any authorized
live test. Production ignores browser-side HubSpot defines and uses the first-party
Worker for Here & Now. Consent and age-eligibility decisions remain open.
Refund/cookie placeholder routes remain restricted.

VS Code and VSCodium use the shared Chrome launch profiles in
`.vscode/launch.json`. Run the Puro editor setup above on a new machine.

- **Fun App Landing — Development** is the first and recommended everyday
  profile. It uses the deterministic Venue repository and defers user
  registration and payment. It serves Flutter's web resources locally and
  needs neither `.env` nor local Workers.
- **Fun App Landing — Development (Booking .env)** loads
  `FUN_APP_VENUE_BOOKING_URL` from the ignored root `.env` and explicitly
  keeps registration and payment deferred. The equivalent terminal launch is
  shown below.
- **Fun App Landing + Local Registration Worker** starts the registration
  Worker and the **Development (Mock Registration)** Flutter profile. Use it to
  test Group, society and Here & Now registration, invitation lookup and
  referral claims at `http://localhost:7357` with payment deferred. The Worker
  code and local D1 database are real; HubSpot is mocked. See
  [Which backend does a manual test exercise?](#which-backend-does-a-manual-test-exercise).
- **Fun App Landing + Mock Registration and Payment** starts both mock Workers
  and the **Development (Mock Registration + Payment)** Flutter profile. Use
  it for the deterministic Founding Friend registration and Checkout journey.
- **Fun App Registration Worker — Local Mock** and **Fun App Payment Worker —
  Local Mock** start just their respective Worker on port `8787` or `8788`.
  The Flutter profiles in the compounds are also available for Workers you
  have already started.
- **Fun App Landing — Development (Direct HubSpot)** loads the approved public
  identifiers from `.env`. Submitting Here & Now or Founding Friend can
  create real HubSpot records. Payment remains deferred.
- **Fun App Landing — Production (Local Inspection)** uses the production
  dependency graph without `.env`. Venue and both registration endpoints
  resolve to localhost. Payment requests can target `https://funapp.world`.
  Use the local mock profiles for end-to-end development.

To launch the booking profile from a terminal:

```bash
puro flutter run -d chrome -t lib/main_dev.dart --no-web-resources-cdn \
  --dart-define-from-file=.env \
  --dart-define=FUN_APP_REGISTRATION_TRANSPORT=deferred \
  --dart-define=FUN_APP_PAYMENT_TRANSPORT=deferred
```

For mock integration, run `npm ci` in each Worker directory you will start.
Copy the registration Worker's `.dev.vars.example` to its ignored `.dev.vars`.
Use the root `.env.example` for the loopback URL settings. If you already have
a root `.env` for booking, add any missing Worker URL settings to it. The
default payment mock needs no additional file or credential.

For a terminal production launch, use the production entrypoint without the
development-only registration configuration:

```bash
puro flutter run -d chrome -t lib/main_prod.dart
```

The explicit entrypoints select the dependency environment. Development uses
`lib/main_dev.dart` and its deterministic fake source; production uses
`lib/main_prod.dart` and sends current-origin Venue requests. A local production
browser run resolves `/api/venue-interest` to localhost and therefore does not
reach the deployed Worker. Use development for local form behavior, or test the
production data source with its deterministic request-target seam.

Build the production entrypoint locally without runtime defines:

```bash
puro flutter build web --no-web-resources-cdn -t lib/main_prod.dart
puro dart run tool/prepare_intermediate_release_artifact.dart
puro dart run tool/verify_web_resources.dart
```

The second command rejects any bundled `assets/assets/legal` directory and
restores production robots/header state if `build/web` previously held a staging
artifact. It refuses to delete an unrecognized `_headers` file. No local legal
Markdown is bundled; refund/cookie drafts remain inactive source references.

## Environment and execution guide

The entrypoint chooses the dependency graph. Builds never submit forms, create
Checkout Sessions, or deploy anything; provider activity is possible only when
a running browser submits through an explicitly selected transport. The
staging artifact is deliberately separate from `web/CNAME`, which remains the
production declaration for `funapp.world`.

### Venue booking and email logo

The Venue waitlist action submits the existing enquiry form. The booking action
opens a separate browser tab and preserves the current draft. On wide layouts
the orange booking button is on the left and the blue waitlist button is on the
right. On narrow layouts the waitlist button comes first.

Set the public `FUN_APP_VENUE_BOOKING_URL` in the ignored `.env` file for local
development and choose **Development (Booking .env)** or use its terminal
command above.
Keep the value quoted if it contains a URL fragment.
Hosted builds read the same-named Actions variable from the `staging` or
`production` Environment. A missing or invalid HTTPS URL leaves the button
available and displays localized feedback on activation. A URL change needs a
new web build.

`web/email/fun-app-logo.png` is copied to `/email/fun-app-logo.png` in both
artifacts. After publishing and verifying the production site, use
`https://funapp.world/email/fun-app-logo.png` in HTML email signatures or
footers. The production URL is intended for anonymous access. Staging retains
its existing site protection.

### Environment matrix

| Environment or mode | Purpose | Flutter entrypoint or build command | VS Code/VSCodium | Website location | Configuration and preparation |
| --- | --- | --- | --- | --- | --- |
| Local fake development | Default UI work with no registration or payment I/O. Venue submissions are deterministic local success; user registration and payment fail closed. | `puro flutter run -d chrome -t lib/main_dev.dart --no-web-resources-cdn`; build-only: `puro flutter build web --no-web-resources-cdn -t lib/main_dev.dart` | **Fun App Landing — Development** (first/default). | Flutter-selected localhost; build output is `build/web`. | Booking configuration is optional. The default mode requires no external services. |
| Local booking configuration | Use the configured scheduler with deferred registration and payment. | Use the booking terminal launch above. | **Fun App Landing — Development (Booking .env)** | Flutter-selected localhost. | Set `FUN_APP_VENUE_BOOKING_URL` in the ignored root `.env`. |
| Local direct HubSpot testing | Explicit browser-to-HubSpot testing for Here & Now and Founding Friend only. | `puro flutter run -d chrome -t lib/main_dev.dart --dart-define-from-file=.env --dart-define=FUN_APP_REGISTRATION_TRANSPORT=direct_hubspot --dart-define=FUN_APP_PAYMENT_TRANSPORT=deferred` | **Fun App Landing — Development (Direct HubSpot)** | Flutter-selected localhost. | Copy `.env.example` to ignored `.env` and set the public portal and two registration form IDs. No private token belongs in Flutter. |
| Local registration Worker with local D1 (mocked HubSpot) | Exercise Group, society and Here & Now registration, invitation lookup, referral claims, serialization, validation, rate limiting, and deterministic provider responses without starting payment. | Start `npm run dev` in `cloudflare/venue-interest-worker`, then run `lib/main_dev.dart` on port `7357` with `.env`, `FUN_APP_REGISTRATION_TRANSPORT=local_worker`, and `FUN_APP_PAYMENT_TRANSPORT=deferred`. | **Fun App Landing + Local Registration Worker** compound. | Flutter at `http://localhost:7357`; registration Worker at `http://localhost:8787`. | Copy the registration `.dev.vars.example` to ignored `.dev.vars` and root `.env.example` to ignored `.env`, then apply the local D1 migrations once (see [Groups and societies registration](#groups-and-societies-registration-d1)). |
| Local mocked Worker integration | Exercise registration plus the complete deterministic Checkout/verification journey, without HubSpot or Stripe. | Start registration `npm run dev` and payment `npm run dev:mock`, then run `lib/main_dev.dart` on port `7357` with both `local_worker` defines. | **Fun App Landing + Mock Registration and Payment** compound. | Flutter at `http://localhost:7357`; Workers at ports `8787` and `8788`. | Same ignored `.env` and registration `.dev.vars`; payment `dev:mock` needs no file or credential. Copy its `.dev.vars.example` only to choose another scenario. |
| Production-mode local run/build | Compile or inspect the exact production composition without deploying it. | Run: `puro flutter run -d chrome -t lib/main_prod.dart`; build: `puro flutter build web --no-web-resources-cdn -t lib/main_prod.dart`, then `puro dart run tool/prepare_intermediate_release_artifact.dart`. | **Fun App Landing — Production (Local Inspection)** | Localhost when run; `build/web` when built. | Venue and both registrations resolve to localhost. Payment routes target `https://funapp.world`, subject to browser CORS. Builds make no requests. |
| Staging artifact build | Compile the staging composition and produce an upload-safe artifact. This is a build, not a supported local integration runtime. | `puro flutter build web --no-web-resources-cdn -t lib/main_staging.dart`, then `puro dart run tool/prepare_staging_release_artifact.dart`. | No extra launch configuration; use the terminal tasks above to avoid implying localhost is staging. | `build/web` only. The preparation tool removes `CNAME`, rejects bundled local legal assets, and adds staging canonical/noindex metadata. | Booking configuration is optional. No provider credential is required. Registration and payment requests target `https://staging.funapp.world`. |
| Hosted staging | Protected staging UI, mocked registration, and optionally real Stripe sandbox Checkout. | Pushes to `dev` validate, then automatically publish the two staging API Workers and staging site. | Not launched by Run; GitHub `staging` permits deployments from `dev` only. | `https://staging.funapp.world` on Workers Static Assets Worker `funapp-landing-staging`. | GitHub `staging` Environment, Cloudflare Workers credentials, Stripe sandbox configuration, custom domain, routes, and Access. Existing resources and environment configuration are maintained externally; CI does not provision them. |
| Hosted production | Public site, Venue, both registrations, and Founding Friend Checkout. | **Deploy Production** validates the `main` revision, builds `lib/main_prod.dart`, and deploys both API Workers before publishing Pages. | **Fun App Landing — Production (Local Inspection)** is local inspection only. | GitHub Pages at `https://funapp.world` with externally managed API Worker routes. | Registration and Checkout creation follow the explicit `production` Environment flags. |

The standalone Worker commands are also supported execution modes:

- `cloudflare/staging-site-worker`: after preparing `build/web`, `npm run dev`
  serves the Static Assets composition locally on port `8789`; `npm run
  typecheck`, `npm test`, and `npm run wrangler:validate` validate without
  deploying.
- `cloudflare/venue-interest-worker`: `npm run dev` is loopback-only and mock-only;
  `npm run typecheck`, `npm test`, `npm run wrangler:validate`, and
  `npm run wrangler:validate:staging` validate without deploying. Group routes
  additionally need the local database: run `npx wrangler d1 migrations apply
  GROUPS_DB --local` once (see [Groups and societies registration](#groups-and-societies-registration-d1)).
- `cloudflare/founding-friend-payment-worker`: `npm run dev:mock` is the
  credential-free default; `npm run dev` reads an ignored `.dev.vars` for a
  selected local scenario. The same typecheck, test, and two Wrangler dry-run
  commands validate both Worker environments without deployment.

### Integration matrix

| Mode | Venue form | Here & Now / Founding Friend registration | HubSpot | Founding Friend payment | Stripe | Can create external records or payments? | Can affect production? | Current status |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Local fake development | In-memory fake success | Deferred/fail-closed | Unavailable | Deferred/fail-closed | Unavailable | No | No | Implemented; local-only. |
| Local direct HubSpot testing | In-memory fake success | Direct public HubSpot Forms API | **Real** development-selected forms | Deferred/fail-closed | Unavailable | **Can create HubSpot form records** when a developer submits | Cannot change production infrastructure, but supplied IDs may identify real HubSpot forms | Implemented; use only for explicitly authorized tests. |
| Local registration Worker with local D1 | In-memory fake success | Local registration Worker; Group registration and referral lookup use the same Worker and its local D1 | Mocked, no upstream call | Deferred/fail-closed | Unavailable | No | No | Implemented; deterministic. |
| Local mocked Worker integration | In-memory fake success | Local registration Worker | Mocked, no upstream call | Local payment Worker | Mocked, no upstream call | No | No | Implemented; deterministic. |
| Production-mode local run | Same-origin localhost request | Both registrations resolve to localhost | Requires separate local routing | Fixed `https://funapp.world` payment endpoints, subject to browser CORS | Production payment service boundary | No during build; runtime payment routes can attempt production requests | Payment requests target production | Use local mocked Worker integration for payment development. |
| Staging artifact build | No runtime activity | No runtime activity | No runtime activity | No runtime activity | No runtime activity | No | No | Implemented build path; artifact is not deployed. |
| Hosted staging | In-memory fake success; no staging Venue API route | `funapp-registration-forms-staging` staging-only adapter | Mocked, with no HubSpot identifiers or fallback | `funapp-founding-friend-payment-staging` | Stripe **sandbox only**; creation follows the required `STAGING_PAYMENT_CREATION_ENABLED` environment variable | Can create sandbox Checkout/Customer/payment records while enabled; never HubSpot records | No, when the documented identities/routes/Environment are used | Automated deployment verified; registration, sandbox Checkout and verification reported successful by the operator. See [operational status](#operational-configuration-and-rollback). |
| Hosted production | `funapp-registration-forms` keeps the existing Venue submission path to HubSpot | Both forms are Worker-backed and controlled by independent release flags | Venue and each enabled registration's approved form | `funapp-founding-friend-payment` serves creation and verification | Live-mode configuration required | Venue and enabled registrations can create HubSpot records. Enabled Checkout can create live Stripe records. | This is production | Activation follows the [production release](#production-release). |

### Which backend does a manual test exercise?

| Goal | How | Real | Mocked or absent |
| --- | --- | --- | --- |
| Local Group, society and Here & Now testing | **Fun App Landing + Local Registration Worker** | Flutter Web; the registration Worker code (validation, moderation, idempotency, referral lookup and claims, synchronization state); a local SQLite D1 with migrations `0001`–`0003`; the rate limiter | HubSpot (`HUBSPOT_MOCK_SCENARIO` is mandatory on loopback, so no upstream call is possible); payment is deferred |
| Hosted staging | Open `https://staging.funapp.world` behind Cloudflare Access after a `dev` deployment | The deployed staging Worker and staging D1 | HubSpot (`src/staging.ts` performs no HubSpot I/O); Stripe is sandbox-only |
| Real HubSpot for Group registration | Not available locally or in staging | Production Worker only, once `SOCIETY_SUBMISSIONS_ENABLED` is `true` | Follow the [activation gate](#groups-and-societies-registration-d1): one authorized synthetic submission through the production Worker and form |
| Real HubSpot from the browser | **Development (Direct HubSpot)** | Here & Now and Founding Friend only, through the public Forms API | Group registration stays deferred; this mode says nothing about the Group Worker |

A local Flutter run cannot target staging: the staging entrypoint uses the fixed
staging origin and the staging Worker sends CORS headers only to loopback
development origins. Payment is real Stripe only in hosted staging (sandbox) and
production.

### Trigger matrix

| Event or command | Builds/tests | Deploys | Target and safety boundary |
| --- | --- | --- | --- |
| Press Run in VSCodium | Starts only the selected launch configuration. The first/default choice is fake development. | Nothing | The profile name identifies the booking, mock integration, direct HubSpot, or production inspection mode. |
| Start **Landing + Local Registration Worker** | Starts Flutter plus the registration Worker (local D1, mocked HubSpot). | Nothing | Localhost only; payment remains deferred. |
| Start **Landing + Mock Registration and Payment** | Starts Flutter plus both deterministic Workers. | Nothing | Localhost only; no HubSpot or Stripe request. |
| Run any local `flutter build web --no-web-resources-cdn` command | Compiles the selected entrypoint into `build/web`. | Nothing | Build commands perform no provider I/O. Run the matching artifact preparation command before upload. |
| Push a feature branch other than `dev` or `main` | No repository workflow is triggered solely by the push. | Nothing | No staging Worker uses Cloudflare Git integration or an automatic repository trigger. |
| Open or update a PR targeting `dev` or `main` | `pr_checks.yml` formats, generates, analyzes, tests, dry-runs the site Worker and both API Workers, and builds production plus staging artifacts. | Nothing | Hosted CI validation only. |
| Merge a reviewed PR to `main` | Reuses `pr_checks.yml`, builds the production artifact, and preflights both Workers. | **Deploys both production API Workers, then GitHub Pages** | The merge authorizes deployment with the configured `production` activation flags. |
| Manually dispatch **Deploy Production** on `main` | Runs the same coordinated validation, build and preflight. | **Deploys both production API Workers, then GitHub Pages** | Each enabled capability requires its matching dispatch authorization. |
| Push a commit to `dev` (including a PR merge) | Reuses every `pr_checks.yml` validation, including production/staging builds and all three Worker suites. | **Deploys staging registration, sandbox payment, then site** | `deploy-staging-site.yml` uses GitHub `staging` after all checks pass, complete read-only preflight, and the dev-HEAD check under the publishing lock. |

The staging workflow has no manual or PR deployment trigger. The former
individual staging API deployment workflows have been retired so there is one
validation gate and no manual checkbox that resets payment creation. Production
build and Worker jobs use the GitHub `production` Environment. Pages publishes
through `github-pages` after the Worker job.

### Staging architecture and routing

Cloudflare Workers Static Assets is the staging host. The independent
`cloudflare/staging-site-worker/` project deploys `build/web` as Worker
`funapp-landing-staging`, serves unmatched navigation through the SPA fallback,
and runs its minimal handler first for `/api` and `/api/*`. That handler returns
`404` instead of allowing a missing API route to resolve to `index.html`.
`workers.dev` and preview/version URLs are explicitly disabled. No
source-controlled route or custom domain is attached, so deploying the Worker
cannot change DNS or claim either staging or production traffic.

Named Wrangler environments remain the boundary for the two distinct API
Workers. Bindings and variables are non-inherited, so each `env.staging` block
declares its own vars and rate limiter. Rate-limit namespace IDs are
account-defined positive integers; `2001` and `2002` are deliberately distinct
from each other and from the production source IDs `1001` and `1002`, but an
operator must retain the established unique account namespaces. Automatic
staging deployments preserve the deployed rate limiters instead of reconciling
these source defaults over dashboard settings.

After `staging.funapp.world` is added as the site Worker's dashboard-managed
Custom Domain, the intended dashboard-managed Worker Routes are:

```text
staging.funapp.world/api/registrations/*
  -> funapp-registration-forms-staging

staging.funapp.world/api/groups/*
  -> funapp-registration-forms-staging

staging.funapp.world/api/founding-friend-payments/*
  -> funapp-founding-friend-payment-staging
```

Cloudflare creates the DNS record and certificate for a Worker Custom Domain.
The more-specific Routes then take precedence over that site origin and send
only the API families to their isolated Workers. Those Workers still accept
only their exact supported paths and return `404` for other suffixes. If a
Route is absent or incorrect, the site Worker also fails closed for every
`/api` path. Do not add a staging `/api/venue-interest` route, do not add any
staging route on `funapp.world`, and do not change the existing
`funapp.world/api/venue-interest` route.

Relevant current Cloudflare references are [Static Assets configuration](https://developers.cloudflare.com/workers/static-assets/binding/),
[Static Assets headers](https://developers.cloudflare.com/workers/static-assets/headers/),
[Worker Custom Domains](https://developers.cloudflare.com/workers/configuration/routing/custom-domains/),
[Worker Routes](https://developers.cloudflare.com/workers/configuration/routing/routes/),
[Cloudflare Access for Workers](https://developers.cloudflare.com/workers/configuration/cloudflare-access/),
[Workers authorization](https://developers.cloudflare.com/workers/authorization/),
and [Wrangler environments](https://developers.cloudflare.com/workers/wrangler/environments/).

### Staging configuration inventory

Public, source-controlled staging configuration:

- Site origin: `https://staging.funapp.world`.
- Static Assets Worker: `funapp-landing-staging`, entrypoint
  `cloudflare/staging-site-worker/src/index.ts`, asset directory `build/web`,
  SPA fallback enabled, `/api` fallback blocked, `workers.dev` disabled, preview
  URLs disabled, and no route or custom domain in source.
- Registration Worker: `funapp-registration-forms-staging`, staging entrypoint,
  deterministic mock enabled, rate namespace `2001`, no HubSpot identifiers,
  and the isolated D1 database `funapp-groups-staging` bound as `GROUPS_DB`.
- Payment Worker: `funapp-founding-friend-payment-staging`,
  `STRIPE_EXPECTED_LIVEMODE=false`, staging return/cancel origin, and source
  rate namespace `2002`. Source-only fail-closed Price/tax placeholders and the
  disabled creation default remain useful for dry runs; automatic deployment
  removes them and supplies the reviewed GitHub environment values explicitly.

Required GitHub `staging` environment configuration (names only; values are
managed outside source control):

| Kind | Name | Purpose |
| --- | --- | --- |
| Variable | `CLOUDFLARE_ACCOUNT_ID` | Account containing the intended staging Workers and `funapp.world` zone. |
| Variable | `STRIPE_SANDBOX_PRICE_ID` | Sandbox, active, one-time, tax-inclusive GBP 24900 Price. |
| Variable | `STRIPE_SANDBOX_AUTOMATIC_TAX_ENABLED` | Must preserve disabled automatic tax for this staging automation. |
| Variable | `STAGING_PAYMENT_CREATION_ENABLED` | Required exact boolean string; explicitly mapped to Worker `PAYMENT_CREATION_ENABLED`, with no fallback. Currently enabled. |
| Secret | `CLOUDFLARE_STAGING_SITE_API_TOKEN` | Existing least-privilege token for `funapp-landing-staging`, including settings read and code deployment. No DNS, route, or Access permission is added. |
| Secret | `CLOUDFLARE_WORKERS_API_TOKEN` | Existing least-privilege token limited to the two staging API Workers, including settings read and code deployment. No permissions are broadened automatically. |
| Secret | `STRIPE_SANDBOX_RESTRICTED_KEY` | Restricted key beginning `rk_test_`; the workflow rejects live or standard secret keys. |
| Secret | `STAGING_PURCHASE_REFERENCE_SECRET` | Independent random value of at least 32 characters, never shared with production. |
| Secret | `STAGING_GROUPS_HMAC_SECRET` | Independent random value of at least 32 characters, mapped to the registration Worker's `GROUPS_HMAC_SECRET`; never shared with production. |

`STRIPE_SANDBOX_RESTRICTED_KEY` is the canonical GitHub staging secret name;
deployment maps it to the Worker's `STRIPE_SECRET_KEY` binding. If the GitHub
environment currently uses `STRIPE_SECRET_KEY`, manually copy the existing
sandbox restricted credential to the canonical name before deployment. This
naming correction requires no credential rotation; there is no fallback alias.

`STAGING_PAYMENT_CREATION_ENABLED` is required on every deployment. Missing,
blank, or malformed values fail preflight before any Worker is changed; an
explicit disabled value is supported for an intentional staging sales stop.
Automatic tax must remain disabled. The workflow pins expected live mode to
false and the public origin to staging, and accepts only a sandbox restricted
key. It does not alter pricing, Adaptive Pricing, or payment verification.
Flutter contains none of these credentials. Local `.env` and `.dev.vars` files
remain ignored.

### Staging validation and deployment

Build and validate locally without deployment:

```bash
puro flutter build web --no-web-resources-cdn -t lib/main_staging.dart
puro dart run tool/prepare_staging_release_artifact.dart
puro dart run tool/verify_web_resources.dart
bash tool/verify_staging_artifact.sh
cd cloudflare/staging-site-worker
npm ci
npm run typecheck
npm test
npm run wrangler:validate
```

The **Deploy Staging** workflow (`deploy-staging-site.yml`) runs on pushes to
`dev` only and calls the same credential-free checks used by PRs. Required-check
names remain **Worker checks**, **Payment Worker checks**, and **Flutter and
staging site checks**. PRs targeting `dev` or `main` validate only, without the
staging Environment or deployment credentials. Common deployment-safety tests and
Wrangler backport regressions run once in **Flutter and staging site checks**;
each API Worker job filters the deployment suite to its own upload-metadata test.
The site upload-metadata test runs with the common tests. Staging artifact upload is enabled
only for dev pushes; coverage upload remains available to PRs.

After all checks pass, the build job enters GitHub `staging` and compiles the
same revision with its public booking URL. The deploy job downloads that
verified artifact. The Flutter build receives no deployment credentials.
Publishing holds `funapp-staging-deployment` with `cancel-in-progress: false`.
The dev-HEAD check under that lock rejects superseded revisions and stale reruns.
A newer push waits for an active publish to finish. Order remains registration,
sandbox payment, then site. These sequential deployments are not atomic: a later
failure can still leave a partial release.

`tool/staging-wrangler/` is the isolated staging deployment toolchain. Install it
with `npm ci --prefix tool/staging-wrangler`; invoke it with
`node tool/staging-wrangler/wrangler.mjs` from the repository root. All staging
publishing, generated-config dry runs, and upload-metadata tests use this wrapper.
Production reuses the same locked wrapper for version upload and traffic deployment.

The package locks Wrangler **4.155.0** with npm integrity checks. Its postinstall
backports [workers-sdk PR #16531](https://github.com/cloudflare/workers-sdk/pull/16531)
from immutable revision
[`416ed05ea788852c9c06784c370d77603ee10936`](https://github.com/cloudflare/workers-sdk/commit/416ed05ea788852c9c06784c370d77603ee10936).
The checked-in patch requires the exact original bundle SHA-256, applies without
fuzz, and verifies the resulting SHA-256. Every wrapper invocation verifies the
installed version and patched bundle. A different version, changed bundle, or
reapplied patch fails closed; reinstall with `npm ci`. No mutable prerelease build
or maintained fork is used.

The backport limits dashboard-origin metadata reads to route categories actually
being deployed. With no local routes/Custom Domains it queries neither endpoint;
configured categories still require their metadata permissions. Versions upload
omits unrelated routes from its comparison. Binding/environment checks,
configuration diffs, and Worker identity validation remain active. As verified
on 2026-11-01, PR #16531 is open and stable 4.156.0 still has the defect. Remove
the backport only after inspecting a stable release's implementation and upstream
tests, pinning it in this isolated toolchain, and passing the local CLI permission,
strict-diff, identity, and upload-preservation regressions.

`tool/prepare_staging_deployment.mjs` validates the complete environment before
writing any deployment files. For all three existing identities and their own
tokens it reads service metadata, the service's actual internal environment's
bindings/subdomain/environment metadata, script schedules/settings/deployments,
and Worker metadata (`/workers/workers/<name>`) used by trigger publishing.
A multi-version current deployment also requires its version metadata reads.
Payment deployment additionally checks secret names for conflicts with public
variables. Preflight checks required binding types (including rate limiters,
site assets, registration mock enablement, and encrypted payment secrets) and
consistent settings/environment binding inventories. The purchase-reference
secret must contain at least 32 characters and no CR/LF, matching runtime
validation; invalid values fail before metadata reads or deployment-file writes.
Preflight never queries routes or Custom Domains, follows redirects, publishes,
or logs provider bodies/values.
Denied or unusable required reads fail before any Worker publishes. Successful
reads reduce partial-release risk; they do not prove write permission or make
the release atomic.

Run regressions after preparing the staging artifact:

```bash
npm ci --prefix tool/staging-wrangler
node --test test/tool/staging_wrangler.test.mjs test/tool/staging_deployment.test.mjs
```

The CLI tests use a loopback mock API with denied route/domain endpoints; they
perform no authenticated Cloudflare verification or actual deployment.
Temporary generated configs contain public payment settings, absolute staging
entrypoints/assets, and preservation metadata. Dashboard variable values are not
copied into files or logs.

Wrangler reconciliation is deliberate:

- [`keep_vars`](https://developers.cloudflare.com/workers/wrangler/commands/workers/#deploy)
  preserves plain/JSON variables, and Wrangler retains encrypted secrets. It
  does **not** preserve arbitrary resource bindings or rate-limit configuration.
- The generated configs use the Cloudflare upload API's
  [`keep_bindings`](https://developers.cloudflare.com/api/resources/workers/subresources/scripts/methods/update/)
  metadata via Wrangler `unsafe.metadata`, retaining every binding type found
  during preflight plus plain/JSON variables and encrypted secret types. Source
  rate-limit declarations are omitted, preserving deployed namespaces and limits.
  Only the five reviewed payment variables and the new site assets are supplied
  explicitly. Tests inspect the actual locked Wrangler multipart output.
- Routes and Custom Domains are absent from generated configs. With
  `workers_dev: false`, Wrangler leaves dashboard routing managed externally
  ([documented behavior](https://developers.cloudflare.com/workers/wrangler/deprecations/)).
  No DNS, routing, or Access command is used.
- The two payment secrets come from the existing GitHub secrets, are written
  with mode `0600` under `RUNNER_TEMP`, and are uploaded with code using
  `--secrets-file`. This avoids a separate secret-update deployment. Temporary
  files are deleted even on failure and never uploaded as artifacts. Keep these
  GitHub secrets synchronized with Cloudflare when rotating them.

Keep dashboard configuration stable during a deployment: binding types added
after preflight are outside its preservation snapshot. The `unsafe.metadata`
interface is version-sensitive; CI tests the exact fixed staging tool output.
Changing that tool requires rerunning these tests.

### Operational configuration and rollback

As verified on 2026-11-03, [Deploy Staging run 41300396058, attempt 2](https://github.com/FunApp25/FunApp.LandingPage/actions/runs/41300396058/attempts/2)
succeeded on 2026-11-01 for `dev` revision
`83c5c2a775d15feda56db2dfc4a9cb24d2ab4a4a`. GitHub records successful
preflight, artifact verification, and registration, sandbox payment, and site
deployment steps. This is deployment evidence, not a fresh browser or provider
test.

The Checkout-creation HTTP 500 reported on 2026-11-01 is a historical incident.
The operator reports it was resolved by correcting the staging purchase-reference
secret, and that registration, Stripe sandbox Checkout, and payment verification
subsequently passed. These runtime results are operator-reported, not independently
repeated in this audit. Registration remains mocked without HubSpot I/O; payment
uses Stripe sandbox only. The staging diagnostics remain available for future
failures; the incident is not a current unresolved blocker.

That run predates the registration Worker rename. Verify the renamed target in the first post-merge staging run.
The Stripe business account has been approved. The production-capable code in
this repository defaults Founding Friend registration and Checkout creation to
disabled. Approved legal applicability, production configuration, controlled
live verification, and public launch authorization remain separate release steps.

For subsequent deployments:

1. Retain GitHub `staging` restricted to `dev`, `production` restricted to `main`,
   and the existing `github-pages` environment and required checks.
2. Preserve least-privilege token access, the site Custom Domain, the two API
   Routes, unique rate-limit namespaces, and hostname-wide Cloudflare Access,
   including the Stripe Checkout return path.
3. Keep payment enablement explicit, automatic tax disabled, and sandbox
   configuration synchronized. Preserve the canonical mappings
   `STRIPE_SANDBOX_RESTRICTED_KEY` → `STRIPE_SECRET_KEY` and
   `STAGING_PURCHASE_REFERENCE_SECRET` → `PURCHASE_REFERENCE_SECRET`.
   Secret-name existence does not prove equal values; privately check against
   the operator's source of truth when configuration changes, never print values.
4. Review the hosted run and all three deployed versions, then perform an
   authorized sandbox smoke test. A later deployment failure can still leave
   components at different revisions because publishing is sequential.

For a code rollback, revert the offending change through a PR to `dev`; merging
it runs the same validation and republishes all three staging components using
the current environment configuration. Re-running an old workflow revision is
intentionally skipped by the dev-HEAD check. If publishing itself is broken,
disable **Deploy Staging** in GitHub Actions, cancel pending runs, and let any
active publish settle. Use Cloudflare's version history to restore a known-good
version on each affected **staging** Worker, then repair/re-enable automation.
Before a version rollback, check its variables and encrypted secrets: an old
version can restore a pre-rotation purchase-reference secret. Prefer a code
revert with the current secrets. Neither rollback path changes routes, DNS,
production Pages, or production Workers automatically.

## Localization

Localization source files live under `lib/l10n/` using Flutter ARB generation
configured by `l10n.yaml`. English (`en`) is the source/default language;
Spanish (`es`), Welsh (`cy`), and Belarusian (`be`) are also supported.

Product terminology keeps `Fun App`, `Here & Now`, `Founding Friend`,
`Safe Guard`, and `Footprint` unchanged. Generic terms such as Membership,
Venue, and Waitlist are localized. Country option labels use Unicode CLDR
translations while their stored integration values remain unchanged.
Each catalog's country rows are ordered by the displayed localized name using
locale collation. Preserve that order when updating countries; full-ICU Node.js
tests check all four locales, including accents and Welsh digraphs. Chrome tests
check dropdown ordering changes, search, selection, and keyboard interaction.
Changing locale updates the order without changing the selected canonical value.
This also preserves Welsh ordering in browsers whose `Intl.Collator` falls back
to English. Run `node --test test/tool/country_ordering.test.mjs` after editing
country catalogs.

Regenerate localization output after changing an ARB file:

```bash
puro flutter gen-l10n
```

Generated localization Dart files are local build inputs and are not committed.

## Routing

Flutter routing uses `auto_route` with generated typed route classes and
`MaterialApp.router`. The public paths are `/`, `/venues`, `/privacy`,
`/terms`, `/founding-friend/purchase-terms`, `/user-agreement`,
`/acceptable-use-policy`, `/here-and-now`, `/founding-friend`,
`/founding-friend/payment`, and `/founding-friend/payment/cancelled`; deployed URLs retain Flutter Web's hash
form (for example, `/#/privacy`). Visits to `/#/refunds`, `/#/cookies`, or `/#/cookie-banner` redirect to `/` without rendering
the unfinished legal document. Unknown paths fall back to `/`. Direct-route
loads do not synthesize a landing-page history entry, while in-app pushes,
logo navigation, Back, and Forward are handled by Router 2. Landing-section
targets are typed route arguments rather than URL fragments.

Route source is declared in `lib/presentation/core/routing/app_router.dart`.
The generated `app_router.gr.dart` file is a local build input and remains
uncommitted; regenerate it with the repository's standard `build_runner`
command after changing route declarations or `@RoutePage` constructors.

## Published legal documents and release constraint

The independent `FunApp.LegalDocumentation` repository owns content, metadata,
versions and publication. The landing website reads only its public production
manifest and selected JSON assets; PDFs use validated manifest references.

| Hash route | Publisher ID |
| --- | --- |
| `/#/privacy` | `privacy_notice` |
| `/#/terms` | `terms_of_use` |
| `/#/founding-friend/purchase-terms` | `founding_member_purchase_terms` |
| `/#/user-agreement` | `user_agreement` |
| `/#/acceptable-use-policy` | `acceptable_use_policy` |

Each route resolves `active[id]["en-GB"]` and requires one matching entry.
The data repository validates schema, metadata, timestamps, MIME, strict UTF-8,
asset destinations and manifest/document hash equality. Hash equality is an
identity consistency check, not an independent digest recomputation or signature.
Requests reject redirects, share a 15-second deadline, and bound manifest/JSON
bodies to 256 KiB/1 MiB. A missing or mismatched asset permits one fresh manifest
resolution within that deadline. There is no persistent cache, guessed URL,
background refresh or old bundled fallback. Browser HTTP caching follows the
publisher's revalidation headers; one loaded snapshot remains stable per open
route. Retry starts a fresh operation. A PDF link does not fetch or gate JSON;
a removed PDF can report the service's 404 in its separate browser tab.

The shared branded Markdown shell displays the exact title, version, English
language, publication timestamp and effective timestamp, retaining published
offsets. Only interface labels are localized. Legal text remains selectable;
HTTPS/email links have focus and keyboard controls. Unsupported Markdown, raw
HTML, images and unsafe links fail explicitly rather than dropping clauses.
There is no arbitrary HTML execution. Browser link destinations are exposed
through semantics. A scoped, app-lifetime listener prevents native anchor
navigation from duplicating the existing Flutter callbacks, preserving new-tab
form links and typed same-tab footer history. Current publications require paragraphs,
headings, ordered/unordered lists, emphasis, autolinks and hard line breaks.

**Release constraint:** all five initially selected documents have
`effectiveAt: 2026-11-14T00:00:00+01:00` (13 November at 23:00 UTC), distinct
from `publishedAt: 2026-11-08T11:57:22.034Z`. The page labels future-effective
publications. Selection/publication does not establish current applicability.
This feature branch prepares the pages; it does not authorize production
replacement of the currently applicable notice before the effective-date
transition is approved. If a prior applicable notice must remain available,
obtain its authoritative source and a publication-contract decision: the public
manifest exposes no prior applicable version. Never guess one or restore obsolete
bundled wording as current authority.

Here & Now links Privacy and Website Terms before submission. Founding Friend
also links purchase terms before its automatic Checkout transition, with access
retained in Checkout retry/cancellation presentation. These links are informational;
they do not create acceptance, consent, eligibility rules or backend fields.
Venue retains its optional presentation-only acknowledgement and new-tab link.

`test/fixtures/legal/` contains exact public JSON responses captured on
10 November 2026 solely for regression tests; it is not an application asset or
runtime fallback. The refund/cookie drafts in `assets/legal/` remain unbundled
references. Their routes still redirect home. Both artifact preparation tools
reject accidentally bundled local legal material while preserving host metadata
safeguards. A pre-integration build may retain a stale legal directory; build
from a fresh `build/web` directory if the guard detects one. Roll back landing code through the existing release process, without
silently making old legal wording current. Legal publication rollback is separate.

Auto Route, Freezed, and Injectable sources are generated locally and remain
uncommitted. Regenerate all generated Dart source after changing a route,
model, or dependency registration:

```bash
puro flutter pub run build_runner build
```

## Validation

```bash
puro flutter gen-l10n
puro flutter pub run build_runner build
puro flutter analyze
puro flutter test
puro flutter test --platform chrome \
  test/data/founding_friend_payment/session_pending_founding_friend_payment_store_web_test.dart \
  test/presentation/user_sign_up/country_ordering_web_test.dart \
  test/presentation/legal/legal_link_navigation_web_test.dart
puro flutter build web --no-web-resources-cdn -t lib/main_prod.dart
puro dart run tool/prepare_intermediate_release_artifact.dart
puro dart run tool/verify_web_resources.dart
```

Validation limits and length semantics are documented in
[SPECIFICATIONS.md, user input](SPECIFICATIONS.md#8-user-input-and-future-backend-direction).
Founding Friend email is checked before registration against the existing
254-unit Checkout limit; Venue text and quantities match its Worker contract.
Validation feedback wraps fully at narrow widths and enlarged text scales.
Checkout recovery ignores disposed completions and preserves newer stored
attempts before writing storage or starting another request.

The approved cancellation FAQ asks for 48 hours' notice for the ongoing
Here & Now subscription. Its existing Founding Friend 14-day purchase refund
statement remains unchanged; no pending legal document is modified.

The test suite covers domain validation, Venue and prospective-user form
orchestration, the Founding Friend Checkout and payment-verification lifecycle,
the user sign-up widgets, and the active landing surface's branding,
localization, theme, interactions, and responsive viewport contracts.

A07 local release measurements (2026-11-02, Flutter 3.47.2, headless Chrome):
fresh-cache landing screenshots were byte-identical before/after for `en`,
`es`, `cy`, and `be` at 390px and 1440px. Startup changed from three Google
resource requests across two external origins to zero external requests in
those eight cases; updated builds rendered with Google resource hosts blocked.
The prepared production artifact grew from 50,656,659 to 50,840,645 bytes
(+183,986); the existing 37,851,412-byte renderer directory was unchanged.
Roboto and its license add 183,098 bytes. Summing each artifact file compressed
with gzip level 9 gives 21,264,454 versus 21,358,688 bytes (+94,234); this is a
local size comparison, not a hosted transfer measurement. The observed desktop
startup transfer was 12,194,588 versus 16,237,542 bytes: the temporary local
server served renderer files uncompressed while Google's CDN compressed them,
so that transfer increase does not predict production performance. Hosted
compression, cache behavior, and deployment remain unverified. Dynamic fallback
for additional scripts/emoji remains an external dependency: typing synthetic
emoji and Han characters into the local form successfully fetched Noto Color
Emoji and Noto Sans SC from `fonts.gstatic.com`. No form was submitted.

A08 photography uses WebP at quality 95 (cwebp 1.6.0), with lossless alpha
encoding and the same sRGB interpretation, composition, cropping, semantics,
and responsive breakpoints. Hero retains separate mobile/desktop assets, and
Connection retains its source dimensions. The two promotional images use
Flutter's standard 1×/2× asset variants: their maximum painted size is 673 × 410,
so DPR 1 uses that resolution while DPR 2/3 retain the original 1346 × 820 files.
No custom selection code or new build dependency is needed. Original PNGs remain
in Git history at `cb7f977` and are removed from active asset directories.

| Photography | Original pixels / PNG bytes | DPR 1 WebP pixels / bytes | DPR 2/3 WebP pixels / bytes |
| --- | --- | --- | --- |
| Mobile Hero | 864 × 878 / 660,012 | 864 × 878 / 92,378 | Same |
| Desktop Hero | 1412 × 1434 / 1,525,413 | 1412 × 1434 / 195,972 | Same |
| Connection | 1360 × 614 / 1,404,150 | 1360 × 614 / 187,270 | Same |
| Founding Friends | 1346 × 820 / 1,463,719 | 673 × 410 / 66,616 | 1346 × 820 / 205,750 |
| Venue | 1346 × 820 / 1,613,807 | 673 × 410 / 80,674 | 1346 × 820 / 265,450 |

Reproduce full-resolution conversions from original PNGs outside active assets:

```bash
cwebp -q 95 -m 6 -sharp_yuv -alpha_q 100 -exact -metadata icc input.png -o output.webp
```

For the two 1× promotional assets, use the same command without `-exact` and
add `-resize 673 0`; keep the full-resolution outputs under `2.0x/`. Existing
directory declarations include these variants.
Benchmarks also covered PNG recompression, lossless WebP, quality 90, and
half-size quality-95 WebP. Quality 95 retains more photographic detail than
quality 90 while saving 84–87% at unchanged resolution. Further dimension cuts
were rejected to preserve existing high-density sharpness. AVIF was not
selected because its engine/browser support matrix was not established.

The 390px DPR-1 photography payload drops from 5,141,688 to 426,938 bytes
(91.7%); desktop DPR 1 drops from 6,007,089 to 530,532 bytes (91.2%). At DPR 2/3,
payloads are 750,848 and 854,442 bytes respectively. Four-byte decoded RGBA
estimates fall from 15,204,288 to 8,581,968 bytes on mobile DPR 1 and from
20,269,152 to 13,646,832 on desktop DPR 1: a 6,622,320-byte reduction. DPR 2/3
decoded sizes remain unchanged. These estimates exclude temporary copies and
GPU storage; they are not browser heap/peak-memory measurements.
The prepared production artifact drops from 50,840,646 to 45,268,073 bytes
(5,572,573 bytes smaller), including both promotional resolutions.

Local release checks on 2026-11-02 covered all four locales at 320/390/1440px
and DPR 1/2/3, plus 599/600/1024px breakpoint cases (39 cold-load cases).
Whole-page scrolling captures at DPR 1 retained matching page dimensions and
composition; representative DPR-3 scrolling and photo-detail comparisons also
passed. Every case fetched exactly four photos at startup and selected the
expected promotional resolution, with no console/network failures. These are
headless desktop simulations, not physical mobile tests. A controlled 390px
DPR-1 pair used fresh caches, no HTTP compression, 6 Mbps and 80 ms latency:
photography request durations changed from approximately 4.2–7.7 seconds to
1.2–1.4 seconds; total startup transfer was 15,371,390 versus 10,656,879 bytes.
First-frame time remained approximately 13.5 seconds in both runs because the
unchanged renderer/application payload dominated this uncompressed simulation.
No hosted performance or browser peak-memory result is claimed.

Sections remain eager: the three below-fold images still download 334,560 bytes
at DPR 1 (658,470 at DPR 2/3). Deferring them would require a separate viewport
policy in the current `SingleChildScrollView`/`Column` composition. It remains
a potential future optimization; no lazy-loading framework is added.

## Cloudflare Worker development

`cloudflare/venue-interest-worker/` is the isolated TypeScript project for the
existing `funapp-registration-forms` Worker. It preserves `POST
/api/venue-interest` and implements exact dispatch for `POST
/api/registrations/here-and-now` and `POST
/api/registrations/founding-friend`. Both registrations use the same first-party
transport, with independent production activation. The Worker validates each
Fun App-owned request contract and maps to HubSpot internally.
GitHub Pages remains the origin for every non-API path.

Install and validate it independently:

```bash
cd cloudflare/venue-interest-worker
npm ci
npm run typecheck
npm test
npm run wrangler:validate
```

Fake local values live only in the tracked `.dev.vars.example`; copy that file
to an ignored `.dev.vars` for local Wrangler development. Its required mock
scenario makes both Venue and registration submissions deterministic and
prevents HubSpot I/O. Start it with `npm run dev`; copy `.env.example` to the
ignored root `.env`; apply the local D1 migrations once; then use
**Fun App Landing + Local Registration Worker**. Change `HUBSPOT_MOCK_SCENARIO` and restart Wrangler to exercise `success`,
`provider_rejection`, `rate_limited`, `provider_unavailable`,
`network_failure`, or `timeout`. Send malformed JSON or omit a required field
to exercise request validation.

```bash
cd cloudflare/venue-interest-worker
cp .dev.vars.example .dev.vars
npx wrangler d1 migrations apply GROUPS_DB --local   # once; local database only
npm run dev
```

The Here & Now request requires `firstName`, `lastName`, `email`, integer
`age`, and boolean `marketingConsent`; `gender` and `usageReason` are optional.
Founding Friend also requires a canonical `country` and a self-declared
integer age of at least 18. The Flutter form and the registration Worker
enforce 18+ before submission, with localized feedback in the form. Here &
Now keeps its integer-age contract. Registration does not verify date of birth,
age, or identity. The payment API's email and attempt ID do not prove that an
eligible registration exists. Reconcile Purchase Terms clause 3.1 and its
exception wording with the strict form rule before launch.
Unknown properties, malformed JSON, unsupported gender/country values,
non-safe-integer ages, non-JSON content, and bodies over 16 KiB are rejected.
The Flutter Worker client applies the same JavaScript safe-integer and
UTF-8 body-size boundaries before sending.
Responses are provider-neutral: `204` success, `400` invalid request, `404`
unknown route, `405` unsupported method, `422` provider validation rejection,
`429` rate limited, `503` disabled/unavailable, and `500` unexpected or invalid
configuration. Provider bodies and submitted personal data are never returned
or logged.

The Worker uses `HUBSPOT_PORTAL_ID` and the canonical
`HUBSPOT_VENUE_FORM_GUID` for Venue. Existing deployments can use
`HUBSPOT_FORM_GUID` when the canonical binding is absent. If both exist they
must match as GUIDs, ignoring hex case. A conflict or invalid selected GUID
fails before any Venue forwarding. Production preflight requires the canonical
GitHub variable and checks it against the deployed legacy binding before upload.
The release preserves the legacy binding. Retire the compatibility fallback
only after confirming the canonical binding is deployed and deciding how to
handle any rollback to a legacy version.

Production registration requires a numeric portal ID and the source-declared
`REGISTRATION_RATE_LIMITER`.
`HERE_AND_NOW_SUBMISSIONS_ENABLED=true` requires a valid
`HUBSPOT_HERE_AND_NOW_FORM_GUID`. `FOUNDING_FRIEND_SUBMISSIONS_ENABLED=true`
requires a valid `HUBSPOT_FOUNDING_FRIEND_FORM_GUID` for its own approved form,
distinct from the Venue and Here & Now forms. Production deployment requires
both flags explicitly. Only the exact string `true` enables forwarding. Disabled
requests return `503` and invalid settings fail closed. Venue remains independent
of both flags.
The shared `REGISTRATION_SUBMISSIONS_ENABLED` switch continues to gate
deterministic registration in local Worker development. Hosted staging uses its
separate staging-only enablement and mock entrypoint.

The production `wrangler.jsonc` sets `keep_vars: true`, declares the rate
limiter, and leaves routing externally managed. The Worker makes at most one
HubSpot attempt with a 10-second timeout. Loopback requests require
`LOCAL_DEVELOPMENT_ALLOWED_ORIGIN` and a supported `HUBSPOT_MOCK_SCENARIO`.
The deployed Worker rejects local mock settings.

The coordinated [production release](#production-release) installs the
registration Worker configuration. Each enabled registration uses its approved
HubSpot form, with the associated fields and consent settings managed in HubSpot.
The existing dashboard routing sends
`funapp.world/api/venue-interest*` and `funapp.world/api/registrations/*` to
`funapp-registration-forms`. The Worker handles the exact paths above.

### Groups and societies registration (D1)

The same Worker also serves the groups and societies backend. Flutter now has
the registration form and thank-you page (below). **No confirmation email,
account or mobile-backend integration exists**, and production group
registration is disabled by default.

| Route | Purpose |
| --- | --- |
| `POST /api/registrations/society` | Register one group. Body is an exact schema (unknown fields are `400`; 16 KiB limit); see the field table below. |
| `GET /api/groups/{code}` | Referral-code resolution for invitation links. Returns only `{ "referralCode", "displayName" }` for an `active` group. `displayName` is `null` until an operator approves the name, so an unreviewed name is never published. Suspended, archived and unknown codes are indistinguishable `404`s; a malformed code is `400`. There is no search or listing route. |

Society request fields (settled contract; values are the canonical HubSpot
values and are sent unchanged):

| Request field | HubSpot property | Rules |
| --- | --- | --- |
| `submissionId` | none (idempotency key) | Required client-generated UUID. |
| `typeOfGroup` | `type_of_group` | Required; exactly one of `University society`, `Sports club`, `Fitness group`, `Hobby club`, `Community group`, `Volunteering group`, `Faith or cultural group`, `Social group`, `Other`. |
| `groupName` | `group_name` | Required plain text, single line, 1–120. Moderated (below). |
| `school` | `school` | Plain text. Required when `typeOfGroup` is `University society`; `400` if sent for any other type. Up to 256. |
| `city` | `city` (**Company**, `0-2`) | Optional plain text, up to 256. The existing form binds City or town to the Company property. |
| `firstName`, `lastName` | `firstname`, `lastname` | Required, up to 256. |
| `role` | `jobtitle` | Required plain text, up to 256. The client field stays `role`; only the HubSpot destination is the standard Job Title property. |
| `email` | `email` | Required, validated. |
| `approximateMembers` | `numemployees` | Optional; exactly `1-5`, `5-25`, `25-50`, `50-100`, `100-500`, `500-1000` or `1000+` (the HubSpot property's internal values; the existing property is reused by owner decision despite its employee-count semantics). Sent when selected, omitted otherwise, and part of the idempotency digest. |
| `intendedUses` | `what_would_you_like_fun_app_for` | Optional array of distinct values from `Run events`, `Find new members`, `Promote socials`, `Venue discounts`; unknown values are `400`. Sent as one field joined with `;` and no spaces (HubSpot's multiple-checkbox format). |
| `marketingConsent` | `marketing_consent` | Required boolean (the existing opt-in semantics): sent as `true` or `false`. |

Every field is sent with an explicit `objectTypeId`: Contact `0-1`, except
`city` (Company `0-2`). Blank optional text, an empty `intendedUses` and an
absent field are all omitted from the HubSpot submission. The generated referral code is **not**
sent to HubSpot (settled MVP decision): it is generated, stored and served by D1
only, and returned in the registration response. HubSpot Contacts therefore
cannot independently identify their originating Group registration; correlation
and historical Group identity are D1 responsibilities. The unused
`fun_app_registration_code` Contact property is left in place and must not be
added to the Society form. The option lists
were verified against the portal's property definitions; the free-text fields
(`group_name`, `school`, `role`, `city`) are deliberately not restricted. If the
portal's options change, update the constants in `src/index.ts`. School, city and
role are not moderated; only the group name is.

`POST` responses: `201` created and `200` replay, both `{ "referralCode",
"synchronization": "complete" }`; `202` `{ "referralCode", "synchronization":
"pending" }` when the group is stored but the CRM delivery is not confirmed;
`400` invalid request, or `400 group_name_not_allowed` when the name hits the
moderation reject list (nothing is stored and HubSpot is not called, so the
form can ask for another name); `409 submission_conflict` when a `submissionId` is
reused with different data; `429`; `503` disabled/unavailable; `500`
unexpected or invalid configuration. A `202` is a successful registration:
the organiser keeps the code. Error bodies are `{ "code", "requestId" }`.

Persistence and lifecycle:

- D1 (`GROUPS_DB`) is canonical for group identity and referral codes.
  Migrations `0001` (organisers, groups with name moderation state, registration ledger), `0002`
  (waitlist registrants, self-reported group associations) and `0003`
  (referral claims, below) live in
  `cloudflare/venue-interest-worker/migrations/`. D1 stores no personal names or email
  addresses (only the submitted group name): organisers and registrants are keyed HMAC-SHA-256 digests of the
  lower-cased email, made with the server-only `GROUPS_HMAC_SECRET`. The secret
  must stay stable, because digests cannot be recomputed without the original
  emails.
- One organiser may own many groups. Each group has a permanent UUID and a
  permanent unique 10-character referral code (CSPRNG, 32-symbol alphabet
  without `0 1 I O`). Uniqueness is enforced by the database; the Worker
  retries a collision at most 5 times and then returns `503`.
- Referral validity (`groups.status`: `active`, `suspended`, `archived`) is
  independent of name moderation (`name_status`: `pending`, `approved`,
  `rejected`). New groups are `active` with a `pending` name, so invitation links
  work immediately and waitlist attribution can use them. Only an `approved` name
  has a `public_display_name`; a database constraint enforces that pairing.
- D1 still stores only the submitted group name, never the other form fields;
  the rest go to HubSpot only. A reused `submissionId` must carry identical
  data: a keyed digest over every field (with `intendedUses` compared as a set)
  turns any change, including adding or removing an optional field, into
  `409 submission_conflict`.
- `waitlist_registrants.original_referral_group_id` is written once and a
  trigger rejects changes. `group_associations` holds additional
  **self-reported** links; they are not verified membership and grant nothing.
  `POST /api/registrations/here-and-now` writes them: see
  [Here & Now referral attribution](#here--now-referral-attribution).

#### Flutter group journey

- `/#/groups` registers a group; `/#/societies` is the same form with
  `University society` preselected. Required: type of group, group name, first
  and last name, organiser role and email; the university/school is required
  only for a University society and never sent for other types. Optional: city
  or town, approximate members, intended uses (multiple) and marketing
  consent, which is always sent as `true` or `false`.
- Values are the exact canonical enumerations in
  `lib/domain/group_registration/group_registration_options.dart`.
- One `submissionId` (random UUID v4, no personal data) identifies one logical
  registration. Retrying the same draft reuses it, so a timeout cannot create a
  second group. A new ID is issued only when the draft is edited after an
  attempt whose outcome may have been stored (unavailable, rate limited,
  conflict, unexpected); after a definite refusal (`400`) the same ID is kept
  because nothing was stored. There is no automatic retry. Reloading the page
  loses the draft and the ID: the organiser's form draft and personal details
  are never persisted in the browser. Only the issued invitation receipt (public
  code, synchronization state and link) is kept, in `sessionStorage`, for
  same-tab recovery (see below).
- Responses: `201`/`200` show the confirmed thank-you page; `202` shows a
  distinct page, "Your invitation link is ready", that still offers the working
  link but states that delivery of the organiser's details to the team is **not
  confirmed** and asks the organiser to email the team (the shared footer
  address) with the group's name. It never says the registration was received.
  It has no retry control: the `202` cannot tell a replayable row from a
  permanently `rejected` or `uncertain` one, a replay of those makes no
  provider call, and a reload discards the draft and `submissionId` a replay
  would need;
  `400 group_name_not_allowed` is reported on the name field; other `400` is a
  generic rejection; `409`, `429` and `500`/`503` have their own messages.
- The primary action sits beside a secondary "Book a call" action (the
  existing Venue booking URL, shared Venue footer component). The group form
  renders the secondary action white; the Venue form keeps its orange fill.
- Optional approximate membership can be cleared again (choose the leading
  placeholder entry).
- The thank-you heading is "Thank you, you're on the list!" (pending:
  "Your invitation link is ready"). The invitation link sits beside its copy button on
  desktop and stacks on mobile.
- The issued invitation survives a reload of the same tab: the public referral
  code, its synchronization state and the link are kept in `sessionStorage`
  (`funapp.groupRegistration.issuedInvitation.v1`, validated on read, no name,
  email or other personal data). "Register another group" forgets it and starts
  a fresh form; closing the tab loses it.
- The thank-you page shows
  `<public origin>/#/here-and-now?group=<referralCode>` with a copy button and
  live-region feedback. The origin comes from the environment's
  `RegistrationWorkerConfig.publicOrigin`: the same origin in hosted builds,
  `https://staging.funapp.world` in staging, and in local development
  `FUN_APP_PUBLIC_APP_ORIGIN` (default `http://localhost:7357`).
- Locally: run the Worker (`npm run dev`, apply the local D1 migrations once)
  and Flutter with `FUN_APP_REGISTRATION_TRANSPORT=local_worker`. The default
  development graph keeps group registration deferred (fail closed).

#### Here & Now referral attribution

- A member link `/#/here-and-now?group=<code>` is resolved with
  `GET /api/groups/{code}`. A valid active group is attached even while its
  name is pending (shown as a generic invitation; an unapproved name is never
  sent to the browser). The member can remove it. Invalid or unknown codes and
  transient lookup failures never block ordinary registration; a transient
  failure is reported as "not linked", never as invalid or attributed. Submit
  waits while a lookup is in flight. There is no search, catalogue or manual
  code entry.
- Only a still-selected code is sent as the optional `referralCode` field of
  `POST /api/registrations/here-and-now` (exact schema; no group name or id is
  accepted, and Founding Friend rejects the field). An ordinary registration
  (no code, groups not enabled, or a code that is unknown or no longer
  `active`) behaves exactly as before.
- **Referral claim lifecycle** (migration `0003`, table
  `waitlist_referral_claims`, keyed by the email digest and group id; no
  plaintext email):
  1. Before HubSpot is called, the Worker records a `pending` claim. If that
     cannot be stored it returns `503` and submits **nothing**, so a referred
     registration is never accepted upstream without a durable record. Other
     registrations are unaffected by D1 trouble.
  2. HubSpot `200`: one batch writes the registrant (original referral is
     immutable), the self-reported association and marks the claim `applied`
     (`outcome = accepted`). It is `applied` only if the association really
     exists; a group suspended meanwhile leaves the claim `pending`.
  3. HubSpot `400`/`429` (definitely not processed): a claim with no earlier
     uncertainty is `abandoned` (`outcome = rejected`). Timeouts, network
     errors, `5xx` and unknown statuses leave it `pending` with
     `outcome = uncertain`. **A refusal never abandons a claim that was ever
     uncertain**: an earlier attempt may have created the contact, so the claim
     stays `pending` and `uncertain` in the operator queue until it is applied
     or an operator closes it.
  4. A D1 failure after HubSpot accepted leaves the claim `pending` with
     `outcome = unknown`. The registration response is unchanged (`204`).
  5. A retry by the member (same email and code) is idempotent and counts
     `attempts`. It reopens a definitely `abandoned` claim with a clean
     `unknown` outcome, but turns a still-`pending` claim `uncertain` (the
     earlier attempt never reached a definite outcome, including a crash or a D1
     failure after HubSpot accepted), then applies it on success. Concurrent
     requests collapse into one registrant and one association; while another
     attempt may be in flight a refusal cannot abandon the claim.
- The `204` carries an `x-referral-attribution` header on referred, confirmed
  registrations: `applied` or `pending` (never `applied` unless it is true).
  The Flutter UI does not show attribution state.
- Observability: personal-data-free `console.error` lines (Workers Logs)
  `here_and_now_referral_claim_unavailable`, `..._d1_write_failed`,
  `..._pending_after_accept` and `..._provider_outcome_uncertain`, plus the
  unresolved queue below.
- **Reconciliation** (operator; use `--env staging` for staging). Unresolved
  claims, oldest first:

  ```sql
  SELECT c.email_hmac, g.referral_code, c.outcome, c.attempts, c.created_at
    FROM waitlist_referral_claims c JOIN groups g ON g.id = c.group_id
    WHERE c.state = 'pending' ORDER BY c.created_at;
  ```

  `outcome = uncertain` or `unknown` means HubSpot may hold the contact; a claim
  that was ever uncertain stays here even after a later provider refusal. To
  find a member's digest compute it locally with the Worker secret (never
  commit it): `GROUPS_HMAC_SECRET=... node -e "console.log(require('crypto').createHmac('sha256',process.env.GROUPS_HMAC_SECRET).update('email-v1\\n'+process.argv[1].trim().toLowerCase()).digest('hex'))" member@example.com`.
  If the contact exists in HubSpot, apply the claim (replace the three `?`
  with the digest, the referral code and a new UUID for `:id`); otherwise
  close it:

  ```sql
  INSERT INTO waitlist_registrants (id, email_hmac, original_referral_group_id, created_at)
    SELECT :id, :digest, id, unixepoch() * 1000 FROM groups
    WHERE referral_code = :code AND status = 'active' ON CONFLICT (email_hmac) DO NOTHING;
  INSERT OR IGNORE INTO group_associations (registrant_id, group_id, created_at)
    SELECT w.id, g.id, unixepoch() * 1000 FROM waitlist_registrants w, groups g
    WHERE w.email_hmac = :digest AND g.referral_code = :code AND g.status = 'active';
  UPDATE waitlist_referral_claims SET state = 'applied', outcome = 'accepted',
    applied_at = unixepoch() * 1000, updated_at = unixepoch() * 1000
    WHERE email_hmac = :digest AND group_id = (SELECT id FROM groups WHERE referral_code = :code)
    AND state <> 'applied';
  -- or close it without attribution
  UPDATE waitlist_referral_claims SET state = 'abandoned', updated_at = unixepoch() * 1000
    WHERE email_hmac = :digest AND group_id = (SELECT id FROM groups WHERE referral_code = :code);
  ```
- Self-reported links are not verified membership and grant nothing. HubSpot
  receives no referral attribution. Existing Here & Now submissions are not
  idempotent upstream: a member retrying after an ambiguous failure may submit
  to HubSpot twice (HubSpot de-duplicates contacts by email), but D1 is never
  duplicated. Migration `0003` must be applied to the target D1 database
  **before** groups are enabled there; until then referred registrations fail
  closed with `503` and ordinary ones are unaffected.

HubSpot synchronization is **at-most-once per attempt, never exactly-once**.
D1 is written first (organiser, group and ledger row in one batch). A
single-winner `UPDATE` then marks the attempt `submitting` *before* the CRM call,
and the outcome is recorded afterwards.

| `sync_state` | Meaning | Replay with the same `submissionId` |
| --- | --- | --- |
| `pending` | Stored, never attempted (for example the claim failed). | Attempts delivery. |
| `submitting` | Attempt claimed, outcome unknown (crash, or outcome write failed after HubSpot success). | No call; `202`. |
| `synced` | HubSpot returned 200. | No call; `200`. |
| `failed` | HubSpot definitely did not process it (401, 403, 404, 429). | Retries delivery. |
| `rejected` | HubSpot returned 400. | No call; operator action. |
| `uncertain` | Timeout, network error, 5xx or unrecognised status. | No call; operator reconciliation. |

D1 failure before the group is stored returns `503` without a HubSpot call.

##### Non-synced group registrations: observe, recover, and limits

A `202` means the group and its invitation link exist in D1 but delivery of the
organiser's details to HubSpot is **not confirmed**. It covers every non-synced
outcome, so the response cannot say which one occurred.

- **Observability.** Each real provider attempt that does not sync emits one
  JSON line to Workers Logs (`console.error`): `group_sync_rejected` (HubSpot
  `400`), `group_sync_failed` (`401`, `403`, `404`, `429`),
  `group_sync_uncertain` (timeout, network error, `5xx`, other),
  `group_sync_claim_failed` (the attempt could not be claimed; HubSpot was not
  called), `group_sync_outcome_not_recorded` (HubSpot answered but D1 could not
  record it; the row stays `submitting`), plus `group_storage_failed` and
  `group_registration_unexpected`. Fields are only `event`, `requestId`, the
  random `submissionId` (which locates the ledger row), `outcome` and a coarse
  `providerDetail` (`status_<code>`, `timeout`, `network_error`). Names,
  emails, codes, form values, provider bodies and secrets are never logged.
  Replays that find an existing non-synced row make no call and log nothing, so
  one failure is one event; a retryable row (`failed`) logs each further failed
  attempt. A misconfigured form therefore shows as a stream of
  `group_sync_rejected` or `group_sync_failed` events: alert on them.
- **What the organiser sees.** "Your invitation link is ready": the link works,
  delivery is not confirmed, and the organiser is asked to email the team with
  the group's name. There is no retry button and nothing replays
  automatically.
- **What can be replayed.**

  | `sync_state` | Meaning | Replay with the same `submissionId` and identical payload |
  | --- | --- | --- |
  | `pending` | Stored, never attempted (for example the claim failed). | Attempts delivery. |
  | `submitting` | Attempt claimed, outcome unknown (crash, or outcome write failed after HubSpot success). | No call; `202`. |
  | `synced` | HubSpot returned 200. | No call; `200`. |
  | `failed` | HubSpot definitely did not process it (401, 403, 404, 429). | Retries delivery. |
  | `rejected` | HubSpot returned 400 (usually form or field configuration). | No call; operator action. |
  | `uncertain` | Timeout, network error, 5xx or unrecognised status. | No call; operator reconciliation. |

  Only `pending` and `failed` can be replayed, and only by a client that still
  holds the original `submissionId` and draft. The shipped UI cannot: the
  payload exists only in the organiser's tab, a reload discards it, and no
  control replays it. **Setting a row to `failed` therefore does not cause the
  organiser's details to be delivered.**
- **Operator procedure.** Unresolved rows, oldest first (use `--env staging`
  for staging):

  ```sql
  SELECT r.submission_id, g.referral_code, g.submitted_name, r.sync_state,
         r.sync_attempts, r.last_attempt_at, r.created_at
    FROM group_registrations r JOIN groups g ON g.id = r.group_id
    WHERE r.sync_state <> 'synced' ORDER BY r.created_at;
  ```

  `submitting` rows older than a few minutes are stuck attempts (treat as
  uncertain). For `rejected`, first fix the cause (the Society form's field
  membership, required fields or GUID) and keep the form fixed before enabling
  more traffic. To correlate a row with HubSpot, search Contacts for `group_name`
  equal to `submitted_name`, then follow the history rule below; the code is
  not in HubSpot. D1 holds no organiser email, so the organiser's message is
  the source of the details. When the details never reached HubSpot, create or
  update the Contact by hand from the organiser's email, then close the row:

  ```sql
  UPDATE group_registrations SET sync_state = 'synced',
    synced_at = unixepoch() * 1000, updated_at = unixepoch() * 1000
    WHERE submission_id = ? AND sync_state <> 'synced';
  ```

- **Multiple groups and HubSpot Contacts.** One organiser may register several
  groups, and `group_name`, `type_of_group`, `school`, `city` and `jobtitle` are
  single-valued Contact properties. A later submission replaces the Contact's
  current values, so a Contact is **not a list of its groups** and may describe
  only the latest submission. Never decide that an older group is missing from
  HubSpot only because its name differs from the Contact's current value.
  Check the Contact's property history for `group_name` (HubSpot records each value with a timestamp and
  source; the Claude HubSpot connector's property-history tool was confirmed
  to return this for a single record, and the same history is in HubSpot's
  property-history view) and the form-submission entries in its activity
  timeline (not verified through the connector). D1 is the canonical record of
  every group and referral code. Multiple groups per organiser in the CRM
  (custom objects or associations) is not implemented and would need a
  product decision.
- **Retained and lost.** D1 retains the submitted group name, name screening
  and review state, the referral code, a keyed digest of the organiser email,
  and ledger state (`sync_state`, attempt count and timestamps). It does not
  retain the organiser's name, email address, role, city, school, group type,
  approximate members, intended uses or consent. After the organiser closes the
  tab, those details exist only in HubSpot (if delivered) or in the organiser's
  own email to the team: a non-delivered registration cannot be rebuilt from D1.
- **Activation gate.** Before `SOCIETY_SUBMISSIONS_ENABLED` is enabled for the
  public, an explicitly authorized operator must complete one successful
  end-to-end Society registration with a designated test contact through the
  real production Worker and form. It must return `201` with
  `synchronization: complete`, leave the D1 row `synced`, and show every
  forwarded property correctly on the Contact. This submission has not been
  performed, and the workflow does not enforce it mechanically.

Group-name moderation (`src/groups/moderation.ts`):

- Every new registration is screened server-side on a folded copy (compatibility
  forms, accents, `ß`, case and invisible characters removed; leetspeak,
  look-alike characters, repeated letters, `f-u-c-k` and `f u c k` handled). The
  submitted text is stored unchanged. Replays of an accepted `submissionId` are
  not re-screened.
- Verdicts: **reject** (slurs and strong profanity, English plus a small
  hand-picked fr/es/de/it/pt/nl set) returns `400 group_name_not_allowed` and
  stores nothing; **review** (milder or context-dependent words such as `sex`
  or `rape` in welfare societies, URLs/emails/phone numbers, names without
  letters) is stored with `name_screening = 'review'`; everything else is
  `clear`. Neither `review` nor `clear` publishes a name: public exposure always
  needs operator approval.
- Dependencies: `obscenity` 0.4.6 (MIT, no transitive dependencies; adds about
  100 KiB to the Worker bundle) provides matching and the English dataset (from
  `cuss`, MIT). The multilingual terms are a hand-picked subset, each present in
  the LDNOOBW lists (© 2012–2020 Shutterstock, Inc., CC BY 4.0,
  <https://github.com/LDNOOBW/List-of-Dirty-Naughty-Obscene-and-Otherwise-Bad-Words>);
  selection, accent folding and the reject/review split are our changes. No
  list was copied wholesale.
- Limitations: lexical only. It misses unlisted languages and scripts, coded or
  contextual abuse, and deliberate misspellings beyond the handled forms, and a
  few legitimate names may land in review. Review is the safety net; tune the
  lists in `moderation.ts` with tests.
- Operators review through the Cloudflare D1 console or `wrangler d1 execute`
  (use `--env staging` for staging). Replace each `?` with a quoted value.
  Each statement is guarded on
  `name_status = 'pending'` so a repeat cannot overwrite an earlier decision:

  ```sql
  -- Queue: flagged first, oldest first
  SELECT referral_code, submitted_name, name_screening, created_at FROM groups
    WHERE name_status = 'pending' ORDER BY name_screening DESC, created_at;
  -- Approve (display name may normalise capitalisation)
  UPDATE groups SET name_status = 'approved', public_display_name = ?,
    name_reviewed_at = unixepoch() * 1000, updated_at = unixepoch() * 1000
    WHERE referral_code = ? AND name_status = 'pending';
  -- Reject (the code keeps working; the name stays unpublished)
  UPDATE groups SET name_status = 'rejected',
    name_reviewed_at = unixepoch() * 1000, updated_at = unixepoch() * 1000
    WHERE referral_code = ? AND name_status = 'pending';
  -- Withdraw an approved name
  UPDATE groups SET name_status = 'rejected', public_display_name = NULL,
    name_reviewed_at = unixepoch() * 1000, updated_at = unixepoch() * 1000
    WHERE referral_code = ? AND name_status = 'approved';
  -- Disable a code entirely (suspended or archived)
  UPDATE groups SET status = 'suspended', updated_at = unixepoch() * 1000
    WHERE referral_code = ?;
  ```

- Future boundary: Azure AI Content Safety (or similar) is not integrated. If
  added, it replaces or supplements only `moderateGroupName`, behind the same
  `clear`/`review`/`reject` verdicts, run server-side before D1 is written; its
  failure must degrade to `review`, never to publication.

Activation and configuration:

- `SOCIETY_SUBMISSIONS_ENABLED` (production) must be exactly `true` to serve
  both routes; otherwise they return `503`. Loopback and staging use the shared
  mock enablement. `HUBSPOT_SOCIETY_FORM_GUID` must be valid and distinct from
  the other three forms; `GROUPS_HMAC_SECRET` needs at least 32 characters.
  Missing or invalid configuration fails closed with `500`.
- Both routes share `REGISTRATION_RATE_LIMITER` with one bucket per route and
  connecting IP (a per-code key would not slow code enumeration). Shared
  campus NATs could throttle legitimate lookups; add a dedicated lookup limiter
  if that is observed.
- Hosted staging serves both routes from the **staging** D1 database with a
  deterministic mock HubSpot adapter that performs no I/O. Local loopback runs
  use the six mock scenarios and a local D1 database.

| Environment | D1 database | Database ID | Binding |
| --- | --- | --- | --- |
| Staging (`funapp-registration-forms-staging`) | `funapp-groups-staging` | `b1921b68-20c9-4633-8765-c6469e6d6326` | `GROUPS_DB` |
| Production (`funapp-registration-forms`) | `funapp-groups-production` | `06c92014-8387-4111-8819-67ca88f399c7` | `GROUPS_DB` |

Wrangler environments do not inherit D1 bindings, so each is declared in
`wrangler.jsonc`. Production preflight pins the production ID; the staging
generated configuration pins the staging ID, declares it explicitly (never via
`keep_bindings`) and rejects the production ID. Neither pipeline runs
migrations. Apply pending migrations manually **before** deploying code that
needs them and before enabling the flag. On 2026-12-07, Cloudflare reported
the staging database in Western Europe (`WEUR`, no jurisdiction restriction)
in account `c50680194e3202b0ea168b83852020bd`. Migrations `0001` through
`0003` were applied and the staging schema was verified. On 2026-12-08 the
earlier production ID (`9a77ad14-…`) was found to be absent from that account
(Cloudflare `7404`; it had been found under a different account, which was not
touched). `funapp-groups-production` was created in the deployment account with
location hint `WEUR` and no jurisdiction restriction, matching staging, and
migrations `0001` through `0003` were applied to the empty database. The ledger,
all tables, indexes and both immutability triggers match staging's, and
`PRAGMA foreign_key_check` returned no rows. The pre-migration Time Travel
bookmark was `00000000-00000008-0000513b-1194f0e07fe2aacd28c9c525920fbbc1`.
For future staging
migrations, verify account and database ownership, inspect `d1_migrations`,
and capture a pre-migration D1 Time Travel bookmark. Remote Wrangler commands
act on whichever account your credentials and `CLOUDFLARE_ACCOUNT_ID` select, so
confirm the intended account first. Authenticate as yourself (for example
`npx wrangler login`, or a token kept outside the repository); never commit
credentials or account-specific shell configuration. Always pass `--env staging`
for staging: without it, the command resolves the production binding.

```bash
cd cloudflare/venue-interest-worker
npx wrangler d1 migrations apply GROUPS_DB --local              # local development

# Staging, remote. Select the staging account, then confirm it before any write.
export CLOUDFLARE_ACCOUNT_ID=c50680194e3202b0ea168b83852020bd
npx wrangler whoami                                             # the account above is listed
npx wrangler d1 info funapp-groups-staging                      # uuid is b1921b68-20c9-4633-8765-c6469e6d6326
npx wrangler d1 time-travel info GROUPS_DB --env staging
npx wrangler d1 migrations list GROUPS_DB --remote --env staging
npx wrangler d1 migrations apply GROUPS_DB --remote --env staging

# Production, remote (separate release gate; verify its account the same way).
npx wrangler d1 migrations apply GROUPS_DB --remote --env=""
```

Stop if the account or the database UUID differs from the table above.

D1 migrations are forward-only. For a staging code rollback, revert through a
PR to `dev` and keep the schema and data, including `waitlist_referral_claims`.
If the database itself needs recovery, review the effects on writes since the
verified bookmark before authorizing a
[D1 Time Travel restore](https://developers.cloudflare.com/d1/reference/time-travel/).
For a production code rollback, set `SOCIETY_SUBMISSIONS_ENABLED` to `false`
and run the coordinated release (the routes then return `503` and the data is
untouched), then revert code through a PR.

Manual and external requirements that this repository cannot satisfy:

- HubSpot Contact property `fun_app_here_and_now_referral_group_code` exists (verified read-only
  2026-12-06, replacing the earlier `funapp_*` names). Form membership is **not
  verified**: the connected tooling cannot read HubSpot Forms. Confirm that the
  Venue form includes `firstname`, `lastname`, `mobilephone` and `role`; and that
  the society form includes every forwarded field in the table above (with
  `jobtitle` and `numemployees`; not `fun_app_registration_code`), its
  consent configuration and its GUID. `fun_app_here_and_now_referral_group_code`
  is reserved and must not be populated until a mirroring contract is approved
  (see SPECIFICATIONS.md). No live HubSpot submission has been exercised.
- **Society form (portal `149114580`, form `Fun App Group Form`) — owner actions,
  from editor screenshots because no tooling can read the form definition (the
  public embed lookup answers `403 Not an Embed version 2 or 3 form`, and no
  authorized Forms API access exists):** the editor showed saved but
  **unpublished** changes, so publish them. The Worker follows the form: `city`
  is sent as the **Company** property and Approximate Members as Contact
  `numemployees` (internal values `1-5` … `1000+`, verified read-only against
  the portal's property definitions on 2026-12-08). HubSpot's handling of a
  Company `city` on a Contact submission (company created, updated or
  associated by email domain, and whether free-email domains drop it) is
  **unverified**; confirm it with one approved test submission and check that
  no unrelated Company record changes. Marketing consent is the
  `marketing_consent` Contact property; the Worker sends no `legalConsentOptions`
  (see SPECIFICATIONS.md). If the published form also enables HubSpot's legal
  consent or subscription-consent section, HubSpot may reject submissions
  without `legalConsentOptions` (shown as `rejected`); either keep the form
  without that section (matching the current contract) or take a product/legal
  decision to add consent options. Do not enable Society until the above are
  confirmed and, with separate approval, one synthetic submission is accepted.
- The production dashboard route `funapp.world/api/groups/*` targets the
  production registration Worker (added 2026-12-08, after confirming it overlaps
  no other route; the existing `/api/registrations/*` routes cover `society`).
  Until a release containing the Groups code deploys, the previously deployed
  Worker answers it. The staging Groups route is configured on the staging
  registration Worker under hostname-wide Access.
- Ensure the Workers deploy tokens may bind D1 databases.
- The GitHub `staging` environment has `STAGING_GROUPS_HMAC_SECRET`. Add the
  production secret `GROUPS_HMAC_SECRET` and production variables
  `SOCIETY_SUBMISSIONS_ENABLED` (`false`) and `HUBSPOT_SOCIETY_FORM_GUID`.
  `SOCIETY_SUBMISSIONS_ENABLED` is required on every production release, like
  the other flags; add it before the first release containing this change.

### Founding Friend payment Worker

`cloudflare/founding-friend-payment-worker/` has its own code, bindings, and
Cloudflare deployment. It owns two first-party JSON endpoints:

- `POST /api/founding-friend-payments/checkout-sessions` accepts exactly a
  validated `email` and UUID v4 `attemptId`. When creation is enabled, the
  Worker validates its configured tax-inclusive Stripe Price, creates one
  Stripe Checkout Session in `payment` mode for quantity 1 and a £249 GBP
  base price, explicitly applies the configured automatic-tax setting, and
  restricts the Session to `payment_method_types[0]=card` on the pinned
  `2026-08-26.dahlia` API. It supplies the email for the new Stripe Customer
  and returns only `checkoutUrl`, `sessionId`, and an opaque request ID.
- `POST /api/founding-friend-payments/checkout-sessions/verify` accepts exactly
  a Stripe Checkout `sessionId`. It retrieves that specific session and its
  line item, verifies environment, mode, configured Price, quantity, currency,
  amount, paid state, purchase reference, and the latest-charge refund/dispute
  signals available from Stripe. It returns only a provider-neutral status and
  exposes the purchase reference after confirmed payment.

Eligible Apple Pay and Google Pay remain possible through Stripe-hosted
Checkout, subject to browser, device, wallet, currency, and Stripe settings.
Klarna, bank debit, bank transfer, and other delayed methods are outside the
card allowlist. Adaptive Pricing remains account-configured. Check wallet
presentation and local currency together during controlled testing.
[Stripe Checkout version change](https://docs.stripe.com/changelog/endive/2026-09-30/remove-payment-method-types-checkout-sessions),
[Wallet testing](https://docs.stripe.com/testing/wallets).

The browser never supplies a Price, amount, currency, methods, or redirect URL. The
Worker generates `FF-...` purchase references with a server-only HMAC secret
and writes each reference to Stripe `client_reference_id`, Checkout metadata,
and PaymentIntent metadata. The explicit automatic-tax choice is also stored in
Checkout and PaymentIntent metadata so later verification checks the Session's
own creation contract rather than whichever tax setting is current then.
Payment-mode Checkout uses
`customer_creation=always`; a completed qualifying payment must contain the
resulting Stripe Customer ID, while a newly created or pending Session may not
have a Customer yet. Verification is read-only and remains available when new
Checkout creation is disabled. Responses contain no email, Customer ID,
billing or payment-method details, raw Stripe objects, provider errors,
Checkout URLs on verification, or secrets.

Checkout creation uses `founding-friend-checkout-v1-{attemptId}` as the Stripe
idempotency key. After registration Flutter records the email, attempt ID, and
creation start time in session storage before contacting Checkout. The validated
Session ID and hosted URL are saved together when returned. Reopening the
registration page with a pending attempt offers an explicit recovery action.
It blocks a new form submission while the record is unresolved.

Recovery verifies a known Session through the Worker. An expired-payment
return can retry only the stored Session matching its `session_id`. Cancellation
stays inert until retry. A verified open, unpaid Session can resume through its
saved URL if `canResumeCheckout` is true. Known Session recovery performs no
creation replay and has no timestamp cutoff. Only a verified unpaid expiry can
start a replacement attempt. Paid, pending, refunded, disputed, invalid, and
unverifiable outcomes cannot start a replacement. Stale completions preserve
newer tab state. A legacy known Session can still be verified. If it remains
open and the old record lacks a hosted URL, the UI directs the user to support.

For an unknown creation outcome, a user can explicitly replay the same attempt
only within one hour of the recorded start. Stripe API v1 can prune keys at 24
hours or later and can cache errors. Retrying preserves the original start and
does not generate a new key to bypass an error. Missing, unreadable, invalid,
future, or expired replay timestamps require support. An ordinary lost response
inside the window can be recovered and is verified before any redirect.
[Stripe idempotency](https://docs.stripe.com/api/idempotent_requests).

Storage is tab-scoped. A cleared or duplicated tab, another browser or device,
or a direct API caller can still produce independent payments. Stripe holds
the purchase record, and support must manually reconcile ambiguous or duplicate
purchases. Confirmation requires server verification and does not activate
membership.

Run the browser storage regression separately from the normal Flutter suite:

```bash
puro flutter test --platform chrome \
  test/data/founding_friend_payment/session_pending_founding_friend_payment_store_web_test.dart
```

Staging Checkout-creation HTTP 500 responses emit one JSON diagnostic containing
only the response's generated `requestId`, a fixed `stage`, and a fixed
`category`. Match `error.requestId` from the response to the Worker console
record. Categories are `configuration_invalid` and `runtime_unexpected`; no
exception messages, stacks, request/response bodies, headers, cookies, emails,
purchase references, attempt IDs, or secret values are logged. Only the staging
entrypoint supplies the logger; production emits no additional diagnostics,
including when reached through a staging hostname. A logging failure does not
change the response. Successes, verification, and existing 400/404/405/429/502/503
outcomes emit no additional diagnostics.

Allowlisted execution stages are:

| Stage | Operation |
| --- | --- |
| `staging_livemode`, `staging_origin`, `staging_stripe_key` | Staging environment guards |
| `mock_configuration`, `payment_availability`, `rate_limiter` | Configuration before request processing |
| `request_validation` | Read and validate the bounded request |
| `app_origin`, `automatic_tax`, `purchase_reference_secret` | Checkout configuration validation |
| `purchase_reference_hmac` | HMAC key import, signing, and reference preparation |
| `stripe_configuration` | Stripe key, Price ID, and expected-mode validation |
| `stripe_price_lookup` | Retrieve and validate the Stripe Price |
| `stripe_session_creation` | Prepare, create, and validate the Checkout Session |

Install and validate the payment Worker independently:

```bash
cd cloudflare/founding-friend-payment-worker
npm ci
npm run typecheck
npm test
npm run wrangler:validate
```

Ordinary local development needs no Stripe account or credential. Run
`npm run dev:mock` for the default confirmed-payment scenario, or copy the
tracked `.dev.vars.example` to ignored `.dev.vars` and select one deterministic
scenario: `created`, `paid`, `pending`, `cancelled`, `expired`,
`provider_validation_failure`, `payment_mismatch`, `network_failure`,
`provider_unavailable`, `timeout`, `duplicate_attempt`, `refunded`, or
`disputed`, then run `npm run dev`. Local mode requires the exact loopback
Flutter origin and never calls Stripe. Point Flutter at it with
**Fun App Landing + Mock Registration and Payment** or:

```bash
puro flutter run -d chrome -t lib/main_dev.dart --web-port=7357 \
  --dart-define-from-file=.env \
  --dart-define=FUN_APP_REGISTRATION_TRANSPORT=local_worker \
  --dart-define=FUN_APP_PAYMENT_TRANSPORT=local_worker
```

`duplicate_attempt` models Stripe's idempotent replay: identical email and
attempt-ID requests return the same mock Session and Checkout URL, while a new
attempt ID creates a different mock Session. It does not claim durable
exactly-once behavior.

The Worker accepts JSON bodies up to 4 KiB, exact schemas only, a strict public
application origin, abortable 10-second Stripe requests, exact
`checkout.stripe.com` redirects, and a required Cloudflare rate-limit binding.
Flutter gives Checkout creation 25 seconds for the sequential Price lookup and
Session creation, including 5 seconds of transport/processing allowance beyond
the two independent Stripe deadlines. Verification keeps a separate 15-second
deadline for one lookup. Deadlines include response-body reads. Browser aborts
can leave creation ambiguous. An explicit retry may use the original attempt
inside the one-hour window.
It performs no operational logging of emails, names, request bodies, Checkout
URLs, payment details, credentials, or provider responses. Local mock settings
are rejected outside loopback execution. `PAYMENT_CREATION_ENABLED` must be
exactly `true` before creation is possible and defaults to false; invalid or
incomplete Price, live/test-mode, origin, key, secret, or binding configuration
fails closed without creating a session. For creation,
`STRIPE_AUTOMATIC_TAX_ENABLED` is a required exact `true` or `false`; the
Worker always sends it to Stripe and
never inherits an account-level Checkout tax default. The configured Price
must be tax-inclusive so the base total remains £249 GBP whether the
separately approved automatic-tax setting is enabled or disabled. Adaptive
Pricing remains enabled in Stripe; Stripe calculates any localized equivalent.
Creation response checks remain GBP/24900. Verification accepts either GBP
Session/payment totals with optional presentment details, or reconciled
localized Session, line-item, PaymentIntent and captured-charge totals tied to
that exact original GBP Price. It requires successful payment/capture, matching
references and environment, and consistent supplied presentment details; it
never computes an exchange rate. See the [payment
contract in SPECIFICATIONS.md](SPECIFICATIONS.md) for details and the documented
API-version evidence limit: the read-only sandbox showed localized totals, but
the connector cannot make a GET pinned to the Worker's Dahlia version.

The [production release](#production-release) installs the payment bindings
on `funapp-founding-friend-payment`. Preflight verifies the source-declared
`PAYMENT_RATE_LIMITER` in namespace `1002`, validates binding values, and uses
the restricted live key for a read-only lookup of the configured Price under
the same pinned Stripe API version as the Worker. Wrangler uploads both
payment secrets and the code in the same version. The production entrypoint
pins Stripe-backed requests to `https://funapp.world`. Staging uses the sandbox
and the local mock stays on loopback.

Provision the restricted key for Price read (`GET /v1/prices/{id}`), Checkout
Sessions Write (`POST /v1/checkout/sessions`), which includes permission to
retrieve Checkout Sessions (`GET /v1/checkout/sessions/{id}`). Verification
expands the Price, PaymentIntent, and latest charge. Confirm the least-privilege grants
for those operations and expansions in the Stripe Dashboard and controlled
tests. The key prefix establishes the key type and mode, while the permissions
are assigned in Stripe. [Restricted API keys](https://docs.stripe.com/keys/restricted-api-keys),
[Price retrieval](https://docs.stripe.com/api/prices/retrieve),
[Checkout creation](https://docs.stripe.com/api/checkout/sessions/create),
[Checkout retrieval](https://docs.stripe.com/api/checkout/sessions/retrieve).

Preserve the dashboard-managed route `funapp.world/api/founding-friend-payments/*`.
The coordinated release applies the configured `PAYMENT_CREATION_ENABLED`
value. A controlled live Checkout test requires authorization to perform
the test payment.
To pause sales, set `PAYMENT_CREATION_ENABLED=false` and redeploy while
retaining verification routing, the live key's read access, and the applicable
Price and secret bindings.
Already-issued Stripe Checkout Sessions continue their existing lifecycle.

This release requires `STRIPE_AUTOMATIC_TAX_ENABLED=false`. Any later automatic
tax activation requires an approved tax configuration and a release-policy
change. Approve the refund/cancellation policy,
dispute/support handling, and applicable terms before launch.

Enable **Successful payments** under Stripe's **Customer emails** in the live
account and verify delivery during controlled live testing. Checkout supplies
`customer_email` with `customer_creation=always`, so Stripe can use the paid
Customer's email for automatic receipts. This MVP uses Stripe receipts and
manual reconciliation. It has no custom email delivery, paid invoice creation,
webhooks, or automatic HubSpot payment synchronization. Review the emailed
order confirmation described in Purchase Terms clause 4.6 alongside the
receipt-only implementation. Purchasing secures future benefits. Account creation
and membership activation remain separate from payment confirmation.
[Stripe automatic receipts](https://docs.stripe.com/receipts#automatic).

## Repository structure

```text
lib/                         Active Flutter application source
lib/main_dev.dart            Development/fake Flutter entrypoint
lib/main_staging.dart        Hosted staging Worker composition entrypoint
lib/main_prod.dart           Production first-party Flutter entrypoint
lib/application/venue/       Venue-lead form state and submission orchestration
lib/application/user_registration/ Independent Here & Now and Founding Friend BLoCs
lib/application/founding_friend_payment/ Checkout and verification BLoCs
lib/core/config/              Typed application-environment selection
lib/core/injection/           GetIt/Injectable composition root
lib/domain/core/             Pure-Dart failures, validators, and value objects
lib/domain/venue/            Provider-neutral prospective-venue domain model
lib/domain/user_registration/ Provider-neutral registration models and contracts
lib/domain/founding_friend_payment/ Provider-neutral payment contracts and status
lib/data/venue/               Venue repository, DTO, and selectable data sources
lib/data/user_registration/  Direct/Worker transports and fail-closed fallback
lib/data/founding_friend_payment/ Payment Worker transport and tab-scoped retry state
lib/l10n/                    Localization ARB source files
lib/presentation/core/routing/ Typed auto_route configuration and dependencies
lib/presentation/core/widgets/ Shared viewport/footer page shell
lib/presentation/landing/pages/ Landing-page composition and navigation owner
lib/presentation/landing/sections/ Section-owned landing presentation widgets
lib/presentation/landing/shared/widgets/ Cross-section landing widgets
lib/presentation/landing/content/ Landing presentation content definitions
lib/presentation/landing/theme/ Shared landing typography and motion values
assets/branding/             Shared Fun App logos and decorative brand shapes
assets/landing/              Figma assets consumed by active landing sections
assets/fonts/                Bundled Google Fonts files and OFL license assets
assets/legal/                Inactive, unbundled refund/cookie reference drafts
test/                        Flutter widget tests for active behavior
web/                         Flutter Web shell and web-root static inputs
cloudflare/venue-interest-worker/ Existing first-party forms Worker
cloudflare/founding-friend-payment-worker/ Separate Stripe payment Worker
cloudflare/staging-site-worker/ Staging-only Workers Static Assets site host
l10n.yaml                    Flutter localization generation configuration
archive/astro_site/          Deprecated pre-Flutter historical reference
.github/workflows/deploy.yml Coordinated production Workers and GitHub Pages release
SPECIFICATIONS.md            Authoritative project decisions
AGENTS.md                    Coding-agent working rules
```

Each landing section owns a directory under `sections/`, with one Widget class
per Dart file and no private Widget component classes. Section-specific widgets
stay with their section; widgets genuinely used by multiple sections stay under
`shared/widgets/`. A StatefulWidget's associated private State class remains in
the same file as its public widget.

## Architecture direction

Application behavior uses a layer-first direction with `presentation`,
`application`, `domain`, and `data` responsibilities when active code requires
them. `domain` owns validation and the provider-neutral Venue, Here & Now,
Founding Friend registration, Checkout, and payment-status contracts; separate
application BLoCs coordinate registration, Checkout creation, and reloadable
payment verification.
The Venue data repository maps validated leads into a provider-neutral DTO and
delegates to an environment-selected data source. Prospective-user repositories
use direct HubSpot only in the explicit direct-development profile, or
provider-neutral requests to a local mocked Worker in the explicit Worker
profile. Unconfigured development remains deferred. Both production
registrations use the same-origin Worker transport. Payment uses its own
first-party Worker. Flutter has no Stripe SDK or secret. The explicit development and production
entrypoints pass a typed
environment into `core`, which configures GetIt through Injectable before the
app starts.
The production data boundary maps the DTO to the Fun App-owned JSON contract
and posts to same-origin `/api/venue-interest` with an abortable 15-second
request deadline. The Worker keeps HubSpot mapping outside Flutter layers.

See [`SPECIFICATIONS.md`](SPECIFICATIONS.md) for the complete direction and
dependency boundaries.

## Deployment

Pull requests targeting `dev` or `main` run all three Worker projects'
typechecking, tests, and Wrangler dry runs, both production Worker preflight
suites, plus Flutter formatting, generation,
analysis, full-suite coverage, Chrome session-storage and country-ordering tests,
legal-link and Venue booking browser navigation, and production/staging builds
through the credential-free `PR Checks` workflow. Pushes to `dev` reuse these
checks before the [staging release sequence](#staging-validation-and-deployment).

### Production release

Merge the feature into `dev`, verify the [staging release](#staging-validation-and-deployment)
at the reviewed revision, then open a separate `dev` → `main` PR. Protect `main`
with the required PR checks and review. Settle any in-flight legacy production
Worker workflow runs before the first coordinated release.

**Deploy Production** runs on a push to `main` or a manual dispatch on `main`.
It calls credential-free PR checks, builds and validates `lib/main_prod.dart`
using Flutter 3.47.2, rejects bundled local legal assets, and uploads the
Pages artifact for that run. The Worker job uses the `production` Environment
to preflight both existing Workers and uploads both versions before switching
traffic to either. The Pages job uses the `github-pages` Environment to publish
the artifact from the same run only after both Worker deployments succeed.
The workflow serializes releases and checks current `main` HEAD before each
Worker change and before Pages. The production custom domain remains configured
in GitHub Pages, with `web/CNAME` copied into the Flutter artifact.

Keep GitHub `production` restricted to `main`, `staging` restricted to `dev`,
and the Pages source set to GitHub Actions with its deployment environment
configured for releases from `main`.
Use environment reviewers or equivalent repository approval controls and
limit dispatch rights to authorized operators.

| GitHub `production` setting | Value or requirement |
| --- | --- |
| Variable `CLOUDFLARE_ACCOUNT_ID` | Account owning both existing production Workers. |
| Secret `CLOUDFLARE_API_TOKEN` | Existing production token with metadata reads, version upload, and deployment for both production Workers. Keep the name. |
| Variables `HUBSPOT_PORTAL_ID`, `HUBSPOT_VENUE_FORM_GUID` | Numeric portal ID and approved Venue form GUID. Add the canonical variable using the current Venue form. |
| Variable `HUBSPOT_FORM_GUID` | Optional legacy GitHub value during migration. If present it must match the canonical value. Retain the deployed legacy binding. |
| Variables `HUBSPOT_HERE_AND_NOW_FORM_GUID`, `HUBSPOT_FOUNDING_FRIEND_FORM_GUID` | Approved form GUID required and installed when its corresponding registration is enabled. Founding Friend uses a distinct form. |
| Variables `HERE_AND_NOW_SUBMISSIONS_ENABLED`, `FOUNDING_FRIEND_SUBMISSIONS_ENABLED`, `PAYMENT_CREATION_ENABLED` | Each is required and must be exactly `true` or `false`. Automatic releases apply these values. Manual dispatch requires the matching authorization for each `true` flag. |
| Variables `SOCIETY_SUBMISSIONS_ENABLED`, `HUBSPOT_SOCIETY_FORM_GUID` | The flag is required and exactly `true` or `false` (keep `false` until the migrations, HubSpot form and routes exist); manual dispatch needs `authorize_society_submissions` when `true`. The form GUID is required when enabled and must differ from the other three forms. |
| Secret `GROUPS_HMAC_SECRET` | Required only when society registration is enabled; uploaded with the version. Independent, at least 32 characters, no CR/LF, and **never rotated** once groups exist. |
| Variables `STRIPE_PRICE_ID`, `STRIPE_EXPECTED_LIVEMODE`, `STRIPE_AUTOMATIC_TAX_ENABLED`, `PUBLIC_APP_ORIGIN` | Active live one-time tax-inclusive £249 GBP Price ID, exactly `true`, exactly `false`, and exactly `https://funapp.world`, respectively. |
| Secret `STRIPE_SECRET_KEY` | Restricted live Stripe key with the permissions described above. |
| Secret `PURCHASE_REFERENCE_SECRET` | Independent production-only secret. Use at least 32 high-entropy characters, without surrounding whitespace, CR/LF, or NUL. Keep stable to preserve purchase recovery. |
| Variable `FUN_APP_VENUE_BOOKING_URL` | Optional public production booking URL, the only environment setting injected into the web build. |

`tool/check_production_readiness.mjs` is a read-only production-readiness check
(tests: `test/tool/production_readiness.test.mjs`, run by the required PR checks
with injected providers; a unit test is not a live check). It evaluates a
candidate, read as data only, as the push to `main` would release it: the whole
release preflight (activation flags, form GUIDs, HMAC secret, Worker identities,
bindings, live Price) plus the pinned deployment account, the pinned production
D1 database, every migration in the ledger (trusted and candidate migrations are
unioned, so a candidate can add requirements but never drop one), every table,
index and trigger the migrations create (including the immutable
original-referral trigger), zero foreign-key violations, and the production
Worker routes (`/api/groups/*` only when Society is enabled). It reports all
blockers by name, never values, and separates insufficient token permission from
a missing resource. It does **not** verify HubSpot form fields, option values or
consent, or any write permission.

**Pre-merge workflow.** `.github/workflows/production_readiness.yml` runs on
`workflow_run` after the unprivileged `PR Checks` workflow completes, so it
always executes from `main` and satisfies the `production` Environment's
main-only rule; it does not use `pull_request_target`. It checks out only the
trusted `main` revision. For an open same-repository PR into `main` it reads the
candidate's two `wrangler.jsonc` files and migrations over the GitHub API as
inert text (fixed paths, strictly validated migration names, size limits), runs
the check above with production variables and secrets, and posts the commit
status **`Production readiness`** on the PR head, because `workflow_run` check
runs attach to `main`, not to the PR. Any failure to evaluate is a `failure`
status; if the job cannot report at all, the required status stays absent and
the PR stays blocked. Fork PRs and PRs into other branches get nothing.

The job uses a separate **read-only** secret `CLOUDFLARE_READINESS_API_TOKEN`
(production Environment) and never references the write-capable
`CLOUDFLARE_API_TOKEN`. Create it with: Account → Workers Scripts: Read;
Account → D1 (see below); and, on the `funapp.world` zone, Zone: Read and
Workers Routes: Read. As I understand Cloudflare's API reference (unverified; confirm when
creating the token), the D1 query endpoint needs a write-class D1 permission, so a
token able to run the schema checks could in principle write to D1; the gate issues only fixed `SELECT`/`PRAGMA` statements and
runs only code from `main`. If you refuse that permission the gate fails closed
with an "Insufficient Cloudflare token permission" blocker; it never skips the
check. Because it receives no deployment token, the check that
`GROUPS_HMAC_SECRET` differs from the deployment token is made only against the
readiness token here; the deploy workflow still enforces it.

**Status, honestly.** Implemented and locally tested; **not yet executed on
GitHub and not yet required.** A `workflow_run` workflow runs only from the
default branch, so it cannot run for this PR or for the first `dev` → `main`
promotion that introduces it; that promotion is protected only by the deploy
workflow's own fail-closed preflight. Whether the `production` Environment
accepts a `workflow_run` job on `main` is unverified until it runs. Bootstrap:
(1) add the `CLOUDFLARE_READINESS_API_TOKEN` secret; (2) promote to `main`;
(3) open the next PR into `main`, confirm the `Production readiness` status
appears and is `success`; (4) only then add the ruleset below. The existing
`deployment-branches-pr-only` ruleset covers `dev` and `main` and requires
neither this nor any Validation check; do not add the status to it, because it
would also block `dev` PRs, for which it is never posted. Create a separate
ruleset (administrator action, not performed):

```bash
gh api -X POST repos/FunApp25/FunApp.LandingPage/rulesets --input - <<'JSON'
{
  "name": "main-production-readiness",
  "target": "branch",
  "enforcement": "active",
  "bypass_actors": [],
  "conditions": { "ref_name": { "include": ["refs/heads/main"], "exclude": [] } },
  "rules": [{
    "type": "required_status_checks",
    "parameters": {
      "strict_required_status_checks_policy": false,
      "required_status_checks": [
        { "context": "Production readiness" },
        { "context": "Worker checks" },
        { "context": "Payment Worker checks" },
        { "context": "Flutter and staging site checks" }
      ]
    }
  }]
}
JSON
```

Run `node tool/check_production_readiness.mjs [candidate-root]` locally only to
inspect a checkout; it needs the production variables and a Cloudflare token in
the environment.

The release checks both Worker identities and disabled public previews,
binding types, the retained legacy Venue form, and the live Price before
upload. Registration and payment rate limiters use namespaces `1001` and
`1002`, respectively. Routes, Custom Domains and DNS are managed in Cloudflare.
The version uploads use a protected temporary secrets file, which is cleaned
up with the Wrangler logs and receipts. The workflow prints only sanitized
failure context and version IDs.

The approved merge authorizes deployment with the configured activation flags
on the resulting current `main` push. For a manual release on current `main`,
select the matching checkbox for every flag set to `true`, including any enabled
by a previous release. Missing or malformed flags and missing manual
authorization fail preflight before any Worker upload. Venue and payment
verification operate independently of the flags. Keep the verification route,
Price, live key and purchase-reference secret available when stopping new
Checkout creation.

Worker traffic switches and Pages publication are sequential. A failure after
one switch may leave a mixed Worker release while Pages stays at its previous
artifact. Compare the workflow's version IDs and current deployments before
retrying. Dispatch the full workflow on current `main` to recover a valid
release, or revert the offending changes through a reviewed PR to `main`.
To pause a feature, set its flag to `false` and run the coordinated release on
current `main`. For a manual dispatch, authorize any features that remain enabled.

If the release path itself is unavailable, disable **Deploy Production**,
clear pending runs and let active publication settle. With incident approval,
restore known-good Cloudflare versions on the affected Workers. Check their
activation and secret bindings first. Restore only a payment version that
can verify any Sessions already issued. If Pages has already
published, restore the matching known-good site through a reviewed revert and
the coordinated release. Reconcile all component versions before
re-enabling normal publication. Preserve the earlier workflows' retirement
when reverting application code.

## Contributing

Keep commits small and focused, preserve the documented decision status, and
run verification appropriate to the files changed before requesting review.
For release automation changes, install each Worker's locked dependencies and
the pinned Wrangler wrapper, then prepare the staging artifact. Run from the
repository root:

```bash
npm ci --prefix tool/staging-wrangler
node --test test/tool/production_worker_preflight.test.mjs \
  test/tool/staging_wrangler.test.mjs test/tool/staging_deployment.test.mjs
```

The suites use synthetic metadata, the actual CLI against a loopback API, and
Wrangler dry runs. PRs to either long-lived branch validate only. A merge into
`dev` starts automatic staging deployment and a merge into `main` starts the
coordinated production release.
