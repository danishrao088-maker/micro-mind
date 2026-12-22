/// Text shown before sensitive features. The admin panel can change it without
/// an app update; these defaults are used until then and when offline.
class AppContent {
  const AppContent({
    this.medical = defaultMedical,
    this.photo = defaultPhoto,
    this.scanner = defaultScanner,
    this.privacyPolicy = defaultPrivacyPolicy,
    this.announcement = '',
  });

  static const defaultMedical =
      'This app is for informational purposes only. Not a substitute for '
      'professional medical advice.';
  static const defaultPhoto =
      'Your photo will NOT be saved. It will be processed and deleted '
      'immediately from our servers.';
  static const defaultScanner =
      'This scanner identifies only fruits and vegetables. For packaged foods, '
      'check the nutrition label on the packaging.';
  static const defaultPrivacyPolicy = '''
What we collect
Your name and email for your account, and the health profile you enter: age, height, weight, fitness goal, medical conditions and body type. Your 7-day plan, kitchen lists and water intake are saved too.

Body photos
Photos are analysed on your phone and are never uploaded. The app deletes its copy as soon as the analysis finishes. Only the body type you confirm is saved.

How it is stored
Your data is stored in Google Firebase, encrypted in transit and at rest, and only your own account can read it. Recipe ratings stay on your phone.

AI features
To create recipes and diet plans, the app sends your ingredients or your age, height, weight, goal, body type and medical conditions to the Groq AI service. Your name, email and photos are never sent.

Anonymous statistics
We count how often each recipe is opened and each fruit or vegetable is scanned. These counts are not linked to you.

Sharing
Your data is never sold to third parties.

Deleting your data
Use "Delete health data" on the Profile page to remove your health profile and plan at any time.''';

  final String medical;
  final String photo;
  final String scanner;
  final String privacyPolicy;
  final String announcement;

  factory AppContent.fromJson(Map<String, Object?> json) {
    String text(String key, String fallback) {
      final value = json[key];
      return value is String && value.trim().isNotEmpty
          ? value.trim()
          : fallback;
    }

    return AppContent(
      medical: text('medical', defaultMedical),
      photo: text('photo', defaultPhoto),
      scanner: text('scanner', defaultScanner),
      privacyPolicy: text('privacyPolicy', defaultPrivacyPolicy),
      announcement: text('announcement', ''),
    );
  }

  Map<String, Object?> toJson() => {
        'medical': medical,
        'photo': photo,
        'scanner': scanner,
        'privacyPolicy': privacyPolicy,
        'announcement': announcement,
      };
}
