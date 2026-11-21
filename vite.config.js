import { defineConfig } from 'vite'
import elm from 'vite-plugin-elm-watch'
import { resolve } from 'path'

export default defineConfig({
  plugins: [
    elm(),
    // 1. Handle Dev Server (rewrites / to /vite.html)
    {
      name: 'rewrite-index-to-vite-html',
      configureServer(server) {
        server.middlewares.use((req, res, next) => {
          const url = req.url?.split('?')[0] || '';

          // Ignore Vite internals (/@vite, /@id, etc.), Elm source files, and assets with file extensions
          const isAssetOrInternal =
            url.startsWith('/@') ||
            url.startsWith('/node_modules') ||
            url.includes('.');

          if (!isAssetOrInternal && req.method === 'GET') {
            req.url = '/vite.html';
          }

          next();
        });
      },
      // Optional: ensures `vite preview` also handles SPA routes properly
      configurePreviewServer(server) {
        server.middlewares.use((req, res, next) => {
          const url = req.url?.split('?')[0] || '';
          if (!url.includes('.') && req.method === 'GET') {
            req.url = '/vite.html';
          }
          next();
        });
      },
    },
  ],
  // 2. Handle Production Build (uses vite.html as entry point)
  build: {
    rollupOptions: {
      input: {
        main: resolve(import.meta.dirname, 'vite.html'),
      },
    },
  },
})