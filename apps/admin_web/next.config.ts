import type { NextConfig } from 'next';

// Render free tier: this panel is exported as a static site (0 instance hours).
const nextConfig: NextConfig = {
  output: 'export',
  trailingSlash: true,
  images: { unoptimized: true },
};

export default nextConfig;
