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
  }
};

export default config;
