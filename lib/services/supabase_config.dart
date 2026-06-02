class TapLoopSupabaseConfig {
  static const String url = 'https://lxkhroekbinahrmjdjys.supabase.co';

  static const String anonKey =
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6Imx4a2hyb2VrYmluYWhybWpkanlzIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzQ4OTg2MTQsImV4cCI6MjA5MDQ3NDYxNH0.vwy6XwsedgMU6f4jH-onNsHMhYHrix7q13VQr8TMRa0';

  static const String logoBucket = 'setup-logo';
  static const String profileBucket = 'setup-profile';

  static const int maxImageBytes = 5 * 1024 * 1024;

  static const List<String> allowedExtensions = [
    'png',
    'jpg',
    'jpeg',
    'webp',
    'svg',
  ];
}
