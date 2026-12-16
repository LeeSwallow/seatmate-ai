import './server/env.ts';
import { defineConfig } from 'vite';
import { createApi } from './server/api.ts';

export default defineConfig({
  worker: { format: 'es' },
  build: { chunkSizeWarningLimit: 900 }, // three.js가 대부분이다
  server: {
    watch: { ignored: ['**/data/**', '**/logs/**', '**/models/**'] }, // 저장할 때마다 화면이 새로고침되지 않게 한다
    fs: { deny: ['.env', '.env.*', '**/data/**', '**/logs/**'] },
  },
  plugins: [
    {
      name: 'companion-api',
      configureServer(server) {
        const api = createApi();
        server.middlewares.use((req, res, next) => (req.url?.startsWith('/api/') ? void api(req, res) : next()));
      },
    },
  ],
});
