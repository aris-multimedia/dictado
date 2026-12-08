// Latest release, read from GitHub when the site is built.
//
// The download button links straight to the .dmg of the latest release, and
// the version and size shown next to it come from the same place. If the
// GitHub API can't be reached (rate limit, no network), the values below are
// used instead, so the build never fails because of it.

export const REPO = 'aris-multimedia/dictado';
export const REPO_URL = `https://github.com/${REPO}`;

export interface Release {
  version: string; // "0.2.1"
  date: Date;
  dmgUrl: string;
  dmgSizeMB: number;
  sha256Url?: string;
  pageUrl: string;
}

const FALLBACK: Release = {
  version: '0.2.1',
  date: new Date('2026-12-08'),
  dmgUrl: `${REPO_URL}/releases/download/v0.2.1/Dictado-0.2.1.dmg`,
  dmgSizeMB: 16.1,
  sha256Url: `${REPO_URL}/releases/download/v0.2.1/Dictado-0.2.1.dmg.sha256`,
  pageUrl: `${REPO_URL}/releases/latest`,
};

interface GitHubAsset {
  name: string;
  size: number;
  browser_download_url: string;
}

let cached: Promise<Release> | undefined;

export function getRelease(): Promise<Release> {
  cached ??= load();
  return cached;
}

async function load(): Promise<Release> {
  try {
    const res = await fetch(`https://api.github.com/repos/${REPO}/releases/latest`, {
      headers: { Accept: 'application/vnd.github+json', 'User-Agent': 'dictado-site-build' },
      signal: AbortSignal.timeout(8000),
    });
    if (!res.ok) throw new Error(`GitHub API ${res.status}`);
    const data = (await res.json()) as {
      tag_name: string;
      published_at: string;
      html_url: string;
      assets: GitHubAsset[];
    };
    const dmg = data.assets.find((a) => a.name.endsWith('.dmg'));
    if (!dmg) throw new Error('No .dmg in the latest release');
    const sha = data.assets.find((a) => a.name.endsWith('.sha256'));
    return {
      version: data.tag_name.replace(/^v/, ''),
      date: new Date(data.published_at),
      dmgUrl: dmg.browser_download_url,
      dmgSizeMB: Math.round((dmg.size / 1_000_000) * 10) / 10,
      sha256Url: sha?.browser_download_url,
      pageUrl: data.html_url,
    };
  } catch (error) {
    console.warn(`[release] Using fallback release data: ${(error as Error).message}`);
    return FALLBACK;
  }
}

export function formatSize(mb: number): string {
  return `${mb.toLocaleString('es-ES', { maximumFractionDigits: 1 })} MB`;
}
