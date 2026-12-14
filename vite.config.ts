import { fileURLToPath, URL } from 'node:url'
import tailwindcss from '@tailwindcss/vite'
import react from '@vitejs/plugin-react'
import { defineConfig } from 'vite'

// https://vite.dev/config/
export default defineConfig({
  plugins: [react(), tailwindcss()],
  // Telefondaki canlı yenileme (npm run android:live) bu sabit porta bağlanır
  server: { port: 5173, strictPort: true },
  resolve: {
    alias: {
      // "@/lib/data/weather" gibi kısa importlar için
      '@': fileURLToPath(new URL('./src', import.meta.url)),
    },
  },
})
