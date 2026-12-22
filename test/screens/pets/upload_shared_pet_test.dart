import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:stray_pets_mu/lang/strings_share.dart';
import 'package:stray_pets_mu/providers/language_provider.dart';
import 'package:stray_pets_mu/repositories/pet_submission_repository.dart';
import 'package:stray_pets_mu/screens/admin/pet_submissions_view.dart';
import 'package:stray_pets_mu/screens/pets/crop_photo_screen.dart';
import 'package:stray_pets_mu/screens/pets/upload_pet_screen.dart';
import 'package:stray_pets_mu/utils/share_inbox.dart';

const _channel = MethodChannel('mauzanimo/share');

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> open(WidgetTester tester, Widget screen) async {
    await tester.pumpWidget(ChangeNotifierProvider(
      create: (_) => LanguageProvider(),
      child: MaterialApp(home: screen),
    ));
    await tester.pump();
  }

  String field(WidgetTester tester, String label) =>
      tester.widget<TextField>(find.widgetWithText(TextField, label)).controller!.text;

  testWidgets('a shared post fills in the form', (tester) async {
    await open(
      tester,
      const UploadPetScreen(
        shared: SharedContent(text: 'Meet Bella, a 3 months old puppy in Moka. 5712 3456 https://fb.watch/x/'),
      ),
    );
    expect(field(tester, 'Pet Name'), 'Bella');
    expect(field(tester, 'Age (e.g. 2 years)'), '3 months');
    expect(field(tester, 'Location'), 'Moka');
    expect(field(tester, 'Your Contact Number'), '57123456');
    expect(find.text(shareStrings['en']!['share_banner']!), findsOneWidget);
  });

  testWidgets('it goes to review unless the owner agreed', (tester) async {
    await open(tester, const UploadPetScreen(shared: SharedContent(text: 'Dog')));
    expect(find.text('Send for review'), findsOneWidget);
    expect(find.text('List My Pet'), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('owner-agreed')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('owner-agreed')));
    await tester.pump();
    expect(find.text('Send for review'), findsNothing);
    expect(find.text('List My Pet'), findsOneWidget);
  });

  testWidgets('a bare link asks for a screenshot', (tester) async {
    // A small phone: the banner and buttons must fit.
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester, const UploadPetScreen(shared: SharedContent(text: 'https://www.facebook.com/share/p/1/')));
    expect(find.text(shareStrings['en']!['share_banner_link']!), findsOneWidget);
    expect(find.text('Add a screenshot of the post'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the ordinary form has none of this', (tester) async {
    await open(tester, const UploadPetScreen());
    expect(find.byKey(const Key('owner-agreed')), findsNothing);
    expect(find.text('List My Pet'), findsOneWidget);
  });

  testWidgets('a screenshot is read and cropped to the photo', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      Map<String, Object> line(String text, double top) =>
          {'text': text, 'l': 0.05, 't': top, 'r': 0.9, 'b': top + 0.02};
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (call) async => [
            line('Jane Example', 0.05),
            line('3h ·', 0.08),
            line('Male kitten in Curepipe, 5712 3456', 0.12),
            line('Like', 0.9),
          ]);
      final shot = img.encodePng(img.Image(width: 200, height: 400));
      await open(tester, UploadPetScreen(shared: SharedContent(image: shot)));
      expect(find.text('Reading the post…'), findsOneWidget);
      // The crop runs in an isolate, on real time.
      for (var i = 0; i < 40 && find.text('Reading the post…').evaluate().isNotEmpty; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
        await tester.pump();
      }
      expect(field(tester, 'Location'), 'Curepipe');
      expect(field(tester, 'Your Contact Number'), '57123456');
      expect(field(tester, 'Tell us about your pet'), isNot(contains('Jane')));
      expect(find.text('Crop photo'), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, null);
    }
  });

  testWidgets('crop screen: the corner of a full-size crop can be dragged', (tester) async {
    Rect? result;
    final photo = img.encodePng(img.Image(width: 100, height: 200));
    await open(
      tester,
      Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await Navigator.push<Rect>(
              context, MaterialPageRoute(builder: (_) => CropPhotoScreen(image: photo))),
          child: const Text('go'),
        ),
      ),
    );
    await tester.tap(find.text('go'));
    final corner = find.byKey(const ValueKey(Alignment.topLeft));
    for (var i = 0; i < 40 && corner.evaluate().isEmpty; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
      await tester.pump(const Duration(milliseconds: 100));
    }
    await tester.pump(const Duration(seconds: 1));
    await tester.drag(corner, const Offset(60, 80));
    await tester.pump();
    await tester.tap(find.text('Done'));
    await tester.pump(const Duration(seconds: 1));
    expect(result!.left, greaterThan(0.05));
    expect(result!.top, greaterThan(0.05));
    expect((result!.right, result!.bottom), (1.0, 1.0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('admin card hides links that are not Facebook or Instagram', (tester) async {
    Widget card(String url) => MaterialApp(
        home: Scaffold(
            body: PetSubmissionCard(
                data: {'name': 'Bella', 'contact': '57123456', 'sourceUrl': url}, onApprove: () {}, onReject: () {})));
    await tester.pumpWidget(card('https://evil.com/'));
    expect(find.text('Original post'), findsNothing);
    await tester.pumpWidget(card('https://fb.watch/x/'));
    expect(find.text('Original post'), findsOneWidget);
  });

  test('an approved submission becomes the sender\'s listing', () {
    final pet = petFromSubmission({
      'name': 'Bella', 'contact': '57123456', 'submittedBy': 'alice', 'createdAt': Timestamp.now(),
    }, 'admin1');
    expect(pet['uploadedBy'], 'alice');
    expect(pet['reviewedBy'], 'admin1');
    expect(pet['status'], 'available');
    expect(pet['name'], 'Bella');
    expect(pet.containsKey('submittedBy'), isFalse);
    expect(pet['createdAt'], isA<FieldValue>());
  });

  test('strings exist in all three languages', () {
    for (final lang in ['fr', 'mfe']) {
      expect(shareStrings[lang]!.keys.toSet(), shareStrings['en']!.keys.toSet(), reason: lang);
    }
  });
}
