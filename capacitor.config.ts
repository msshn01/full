import type { CapacitorConfig } from '@capacitor/cli';

const config: CapacitorConfig = {
  appId: 'com.bonanzasoft.sehirasistan',
  appName: 'ŞehirAsistan',
  webDir: 'dist',
  plugins: {
    SystemBars: {
      // Çentik, saat çubuğu ve alt gezinme çubuğu boşluklarını CSS değişkeni olarak verir:
      // --safe-area-inset-top / -bottom / -left / -right  (src/index.css'te kullanılıyor)
      insetsHandling: 'css',
      // index.html'de viewport-fit=cover var; başlangıçta zıplamayı önler
      initialViewportFitValueHint: 'cover',
    },
  },
};

export default config;
