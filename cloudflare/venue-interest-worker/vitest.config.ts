import { cloudflareTest, readD1Migrations } from '@cloudflare/vitest-plugin';
import { defineConfig } from 'vitest/config';

export default defineConfig(async () => ({
  plugins: [
    cloudflareTest({
      wrangler: {
        configPath: './wrangler.jsonc',
      },
      miniflare: {
        // Local in-memory D1 only; no remote database is contacted.
        bindings: { TEST_MIGRATIONS: await readD1Migrations('./migrations') },
      },
    }),
  ],
  test: {
    // obscenity ships a CommonJS build behind an ESM wrapper that the Workers
    // test runner cannot load unbundled.
    deps: { optimizer: { ssr: { enabled: true, include: ['obscenity'] } } },
  },
}));
