class Environment {
  static const String app = 'elvendb';
  static const String projectName = 'ElvenDB';
  static const String endpoint = 'https://finaxt.com/v1';

  static const ocr = 'ocr';
  static const core = 'core';
  static const apps = 'apps';
  static const builds = 'builds';
  static const clients = 'clients';
  static const linkedWorkspaces = 'linkedWorkspaces';
  static const sendSMS = 'sendSMS';
  static const accounts = 'accounts';
  static const files = 'schema_files';
  static const changePsswd = 'changePsswd';
  static const uixViews = 'schema_uixviews';
  static const uixTemplates = 'schema_templates';
  static const manageAccounts = 'manageAccounts';
  static const buckets = 'schema_buckets';
  static const batchImport = 'batchImport';
  static const appInstalls = 'appInstalls';
  static const apiEvents = 'apiUsageEvents';
  static const subscriptions = 'subscriptions';
  static const finaxtTransact = 'finaxtTransact';

  /// Top-ups with PayPal and Alipay (Appwrite function).
  static const payments = 'payments';

  /// App licences: what an install costs, and installing (Appwrite function).
  static const appLicenses = 'appLicenses';

  /// Human Resources: works out, approves and pays a payroll run.
  static const hrPayroll = 'hrPayroll';
  static const graphAnalytics = 'graph-analytics';
  static const computePeaks = 'computeAudioPeaks';
  static const contactSupport = 'support@elvendb.com';
  static const customizations = 'schema_customizations';
  static const apiEventSummary = 'monthlyUsageSummary';
  static const configsTable = 'schema_configs';
  static const winGUID = '0d4a9d83-c8b7-48bc-840e-c9f0b49d0612';

  static const conversations = 'conversations';
  static const messages = 'messages';

  static const mcpEndpoint = 'https://mcp.elvendb.com';
  static const ocrEngine = "https://ocr.elvendb.com/extract";

  /// Appwrite function that runs OCR field extraction with DeepSeek; the
  /// API key lives in its environment variables, not in the app.
  static const deepseekExtract = 'deepseekExtract';

  static const roles = 'schema_roles';
  static const userRoles = 'schema_userRoles';
  static const permissions = 'schema_permissions';
  static const rolePermissions = 'schema_rolePermissions';

  // ----- RELEASE INFO -----
  static const brand = 'Atoms for Peace';
  static const version = '5.0.0';

  /// The phone app's own version, counted apart from the desktop
  /// release above (which stays, as the engine the installed apps are
  /// checked against). Keep in step with pubspec.yaml.
  static const mobileVersion = '1.0.0';

  /// The phone app's version as shown: without a zero patch number.
  static String get mobile => releaseLabel('', mobileVersion).trim();

  /// The release as shown under the logo: its name, then its version
  /// without a zero patch number, e.g. "Andromeda 4.1".
  static String get release => releaseLabel(brand, version);

  static String releaseLabel(String brand, String version) {
    final parts = version.split('.');
    final short = parts.length == 3 && parts[2] == '0'
        ? '${parts[0]}.${parts[1]}'
        : version;
    return '$brand $short';
  }

  static const build = 16;

  static String buildUri(String fuid) =>
      '$endpoint/storage/buckets/core/files/$fuid/download?project=$app';

  static String toUri(String bucket, String fuid, {String mode = 'view'}) =>
      '$endpoint/storage/buckets/$bucket/files/$fuid/$mode?project=$app';
}
