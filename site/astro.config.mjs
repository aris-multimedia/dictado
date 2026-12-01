// @ts-check
import { defineConfig } from 'astro/config';

export default defineConfig({
  site: 'https://dictado-mac.vercel.app',
  trailingSlash: 'ignore',
  build: { format: 'directory' },
});
