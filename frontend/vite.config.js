import react from '@vitejs/plugin-react'
import { defineConfig } from 'vite'

// https://vite.dev/config/
export default defineConfig({
  plugins: [react()],
  server: {
    proxy: {
      '/api': 'http://localhost:3000',
      // avatar images (Active Storage serves them under /rails/active_storage/...)
      '/rails': 'http://localhost:3000',
    },
  },
})
