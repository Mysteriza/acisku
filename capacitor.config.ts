import type { CapacitorConfig } from '@capacitor/cli';

const config: CapacitorConfig = {
  appId: 'com.acisku.app',
  appName: 'Acisku',
  webDir: 'dist',
  android: {
    allowMixedContent: false,
    backgroundColor: '#065F46'
  },
  server: {
    androidScheme: 'https'
  },
  plugins: {
    SystemBars: {
      insetsHandling: 'css',
      initialViewportFitValueHint: 'cover',
      style: 'LIGHT',
      hidden: false
    }
  }
};

export default config;
