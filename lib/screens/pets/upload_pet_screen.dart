import 'package:flutter/foundation.dart' show compute, kIsWeb;
import 'dart:typed_data';
import 'package:stray_pets_mu/utils/image_upload.dart';
import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import 'dart:convert';
import 'package:stray_pets_mu/theme/app_theme.dart';
import 'package:provider/provider.dart';
import 'package:stray_pets_mu/providers/language_provider.dart';
import 'package:stray_pets_mu/utils/districts.dart';
import 'package:stray_pets_mu/widgets/district_field.dart';
import 'package:stray_pets_mu/lang/app_strings.dart';
import 'package:stray_pets_mu/repositories/pet_submission_repository.dart';
import 'package:stray_pets_mu/screens/pets/crop_photo_screen.dart';
import 'package:stray_pets_mu/utils/offline_write.dart';
import 'package:stray_pets_mu/utils/share_inbox.dart';
import 'package:stray_pets_mu/utils/shared_post.dart';

class UploadPetScreen extends StatefulWidget {
  /// A post shared from another app: the form opens filled in from it.
  final SharedContent? shared;
  const UploadPetScreen({super.key, this.shared});
  @override
  State<UploadPetScreen> createState() => _UploadPetScreenState();
}
class _UploadPetScreenState extends State<UploadPetScreen> {
  final _nameController = TextEditingController();
  final _locationController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _ageController = TextEditingController();
  final _contactController = TextEditingController();
  String _type = 'dogs';
  String _gender = 'Male';
  bool _vaccinated = false;
  bool _sterilized = false;
  bool _dewormed = false;
  String? _district;
bool _isLoading = false;
  bool _submitted = false;
  Uint8List? _previewBytes;
  final _picker = ImagePicker();
  final _types = ['dogs', 'cats', 'others'];
  final _genders = ['Male', 'Female'];

  // --- Listing made from a shared post ---
  bool get _fromShare => widget.shared != null;
  String? _sourceUrl;
  bool _reading = false;
  bool _linkOnly = false;
  /// The owner's agreement. Without it an admin checks the listing first.
  bool _ownerAgreed = false;
  /// The full picture behind [_previewBytes], so it can be cropped again.
  Uint8List? _original;
  Rect _crop = const Rect.fromLTRB(0, 0, 1, 1);

  @override
  void initState() {
    super.initState();
    final shared = widget.shared;
    if (shared == null) return;
    final post = parseSharedPost(shared.text);
    _fill(post);
    _linkOnly = post.isLinkOnly && shared.image == null;
    if (shared.image != null) _useScreenshot(shared.image!);
  }

  @override
  void dispose() {
    for (final c in [_nameController, _locationController, _descriptionController, _ageController, _contactController]) {
      c.dispose();
    }
    super.dispose();
  }

  String _s(String key) => AppStrings.get(key, Provider.of<LanguageProvider>(context, listen: false).lang);

  /// Puts what was read from the post in the fields that are still empty.
  void _fill(SharedPost post) {
    void set(TextEditingController c, String? value) {
      if (c.text.trim().isEmpty && value != null) c.text = value;
    }
    set(_nameController, post.name);
    set(_ageController, post.age);
    set(_locationController, post.location);
    set(_descriptionController, post.description);
    set(_contactController, post.contact);
    _sourceUrl ??= post.sourceUrl;
    _district ??= post.district;
    _type = post.type ?? _type;
    _gender = post.gender ?? _gender;
    _vaccinated |= post.vaccinated;
    _sterilized |= post.sterilized;
    _dewormed |= post.dewormed;
  }

  /// Reads a screenshot (or photo) of the post: its text fills the form and
  /// the part with the pet becomes the photo.
  Future<void> _useScreenshot(Uint8List bytes) async {
    if (mounted) setState(() => _reading = true);
    final lines = await ShareInbox.instance.readText(bytes);
    final area = suggestPhotoArea(lines) ?? const Rect.fromLTRB(0, 0, 1, 1);
    final photo = await compute(cropToUpload, CropJob(bytes, area));
    if (!mounted) return;
    setState(() {
      _reading = false;
      _fill(parseSharedPost(postTextFromScreenshot(lines)));
      if (photo != null) {
        _linkOnly = false;
        _original = bytes;
        _crop = area;
        _previewBytes = photo;
      }
    });
    if (photo == null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_s('share_unreadable'))));
    }
  }

  Future<void> _pickScreenshot() async {
    // Full size: small text is unreadable once the picker has shrunk it.
    final picked = await _picker.pickImage(source: ImageSource.gallery);
    if (picked != null) await _useScreenshot(await picked.readAsBytes());
  }

  Future<void> _cropPhoto() async {
    final original = _original;
    if (original == null) return;
    final area = await Navigator.push<Rect>(
      context, MaterialPageRoute(builder: (_) => CropPhotoScreen(image: original, initial: _crop)));
    if (area == null || !mounted) return;
    final photo = await compute(cropToUpload, CropJob(original, area));
    if (photo == null || !mounted) return;
    setState(() {
      _crop = area;
      _previewBytes = photo;
    });
  }

  Future<bool> _requestCameraPermission() async {
    if (kIsWeb) return true;
    final status = await Permission.camera.request();
    if (status.isDenied || status.isPermanentlyDenied) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_t(context, 'Camera permission is required to take photos.', 'Permission camera requise pour prendre des photos.')),
            action: const SnackBarAction(label: 'Settings', onPressed: openAppSettings),
          ),
        );
      }
      return false;
    }
    return true;
  }

  Future<bool> _requestGalleryPermission() async {
    // The browser's own file picker handles access on web.
    if (kIsWeb) return true;
    final status = await Permission.photos.request();
    if (status.isDenied || status.isPermanentlyDenied) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(_t(context, 'Gallery permission is required to choose photos.', 'Permission galerie requise pour choisir des photos.')),
            action: const SnackBarAction(label: 'Settings', onPressed: openAppSettings),
          ),
        );
      }
      return false;
    }
    return true;
  }

  Future<void> _pickFromCamera() async {
    final granted = await _requestCameraPermission();
    if (!granted) return;
    await _pick(ImageSource.camera);
  }

  /// Photos are resized and compressed automatically (see image_upload.dart),
  /// and GPS/EXIF metadata is stripped because pet listings are public.
  Future<void> _pick(ImageSource source) async {
    final bytes = await pickUploadImage(_picker, source);
    if (bytes == null || !mounted) return;
    if (bytes.length > kMaxUploadImageBytes) {
      // Only reachable for a file that could not be decoded and re-compressed.
      _showSizeError(context);
      return;
    }
    setState(() {
      _previewBytes = bytes;
      _original = null;
    });
  }

  Future<void> _pickFromGallery() async {
    final granted = await _requestGalleryPermission();
    if (!granted) return;
    await _pick(ImageSource.gallery);
  }

  String _t(BuildContext context, String en, String fr) {
    final lang = Provider.of<LanguageProvider>(context, listen: false).lang;
    return lang == 'fr' ? fr : en;
  }

  void _showSizeError(BuildContext context) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_t(
          context,
          'This photo could not be processed. Please choose another one.',
          'Cette photo n\'a pas pu etre traitee. Veuillez en choisir une autre.',
        )),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: _t(context, 'Dismiss', 'Fermer'),
          textColor: Colors.white,
          onPressed: () {
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
          },
        ),
      ),
    );
  }

  void _showImageOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_t(context, 'Add Photo', 'Ajouter une photo'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: AppTheme.textDark)),
          const SizedBox(height: 20),
          ListTile(
            leading: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: AppTheme.primary.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.camera_alt_outlined, color: AppTheme.primary)),
            title: Text(_t(context, 'Take a Photo', 'Prendre une photo')),
            subtitle: Text(_t(context, 'Use your camera', 'Utiliser votre appareil photo')),
            onTap: () { Navigator.pop(context); _pickFromCamera(); },
          ),
          ListTile(
            leading: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(color: Colors.purple.withOpacity(0.1), borderRadius: BorderRadius.circular(10)),
              child: const Icon(Icons.photo_library_outlined, color: Colors.purple)),
            title: Text(_t(context, 'Choose from Gallery', 'Choisir depuis la galerie')),
            subtitle: Text(_t(context, 'Pick an existing photo', 'Selectionner une photo existante')),
            onTap: () { Navigator.pop(context); _pickFromGallery(); },
          ),
          const SizedBox(height: 8),
        ]),
      ),
    );
  }

  Future<void> _submit() async {
    if (_nameController.text.isEmpty || _locationController.text.isEmpty || _contactController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_s('share_required'))));
      return;
    }
    setState(() => _isLoading = true);
    try {
      String imageBase64 = '';
      if (_previewBytes != null) {
        // Already resized, compressed and stripped of metadata when picked.
        imageBase64 = 'data:image/jpeg;base64,${base64Encode(_previewBytes!)}';
      }
      final user = FirebaseAuth.instance.currentUser;
      final district = _district ?? districtFromText(_locationController.text);
      final listing = <String, dynamic>{
        if (_sourceUrl != null) 'sourceUrl': _sourceUrl,
        if (district != null) 'district': district,
        'name': _nameController.text.trim(),
        'type': _type,
        'location': _locationController.text.trim(),
        'description': _descriptionController.text.trim(),
        'imageUrl': imageBase64,
        'age': _ageController.text.trim(),
        'gender': _gender,
        'vaccinated': _vaccinated,
        'sterilized': _sterilized,
        'dewormed': _dewormed,
        'contact': _contactController.text.trim(),
      };
      // Someone else's pet goes to the private review queue, not the app.
      await writeOfflineFirst(_needsReview
          ? PetSubmissionRepository().submit(listing, user!.uid)
          : FirebaseFirestore.instance.collection('pets').add({
              ...listing,
              'status': 'available',
              'uploadedBy': user?.uid,
              'isUserUpload': true,
              'createdAt': FieldValue.serverTimestamp(),
            }));
      if (mounted) setState(() => _submitted = true);
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_s('share_failed'))));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_t(context, 'List Your Pet', 'Publier votre animal'))),
      body: _submitted ? _success() : _form(),
    );
  }

  bool get _needsReview => _fromShare && !_ownerAgreed;

  Widget _shareBanner() => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: AppTheme.accent.withOpacity(0.2), borderRadius: BorderRadius.circular(12)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        if (_reading)
          const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: AppTheme.primary))
        else
          const Icon(Icons.ios_share, color: AppTheme.primary),
        const SizedBox(width: 12),
        Expanded(child: Text(
          _s(_reading ? 'share_reading' : _linkOnly ? 'share_banner_link' : 'share_banner'),
          style: const TextStyle(fontSize: 13))),
      ]),
      if (!_reading && _original == null) TextButton.icon(
        onPressed: _pickScreenshot,
        icon: const Icon(Icons.screenshot_outlined, size: 18),
        label: Text(_s('share_add_screenshot')),
      ),
    ]),
  );

  Widget _success() => Center(child: Padding(padding: const EdgeInsets.all(32), child: Column(
    mainAxisAlignment: MainAxisAlignment.center,
    children: [
      const Icon(Icons.check_circle_outline, size: 100, color: AppTheme.primary),
      const SizedBox(height: 24),
      Text(_needsReview ? _s('share_sent_title') : _t(context, 'Pet Listed!', 'Animal publie!'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold, color: AppTheme.textDark)),
      const SizedBox(height: 12),
      Text(_needsReview ? _s('share_sent_body') : _t(context, 'Your pet has been listed for adoption. We hope they find a loving home soon!', 'Votre animal a ete mis en adoption. Nous esperons qu\'il trouvera un foyer aimant bientot!'),
        textAlign: TextAlign.center, style: const TextStyle(fontSize: 14, color: Colors.grey, height: 1.6)),
      const SizedBox(height: 32),
      ElevatedButton(
        onPressed: () => Navigator.popUntil(context, (r) => r.isFirst),
        child: Text(_t(context, 'Back to Home', 'Retour accueil'))),
    ])));

  Widget _form() => SingleChildScrollView(padding: const EdgeInsets.all(24), child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (_fromShare) _shareBanner() else Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(color: AppTheme.primary.withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          const Icon(Icons.info_outline, color: AppTheme.primary),
          const SizedBox(width: 12),
          Expanded(child: Text(_t(context, 'List your pet for adoption and help them find a loving home.', 'Publiez votre animal pour l\'adoption et aidez-le a trouver un foyer aimant.'),
            style: const TextStyle(fontSize: 13, color: AppTheme.textDark))),
        ]),
      ),
      const SizedBox(height: 24),
      Text(_t(context, 'Pet Photo', 'Photo de l\'animal'), style: const TextStyle(fontWeight: FontWeight.w500, color: AppTheme.textDark)),
      const SizedBox(height: 8),
      InkWell(
        onTap: _showImageOptions,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: double.infinity,
          height: 200,
          decoration: BoxDecoration(
            color: AppTheme.lightGrey,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppTheme.primary.withOpacity(0.3), width: 2),
          ),
          child: _previewBytes != null
            ? ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: Image.memory(_previewBytes!, fit: BoxFit.cover, width: double.infinity))
            : Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(Icons.add_a_photo_outlined, size: 48, color: AppTheme.primary.withOpacity(0.6)),
                const SizedBox(height: 12),
                Text(_t(context, 'Tap to add a photo', 'Appuyez pour ajouter une photo'), style: TextStyle(color: AppTheme.primary.withOpacity(0.8), fontWeight: FontWeight.w500)),
                const SizedBox(height: 4),
                Text(_t(context, 'Camera or Gallery', 'Appareil photo ou galerie'), style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
              ]),
        ),
      ),
      if (_previewBytes != null) ...[
        const SizedBox(height: 8),
        Center(child: Wrap(children: [
          TextButton.icon(
            onPressed: _showImageOptions,
            icon: const Icon(Icons.edit, size: 16),
            label: Text(_t(context, 'Change Photo', 'Changer la photo')),
          ),
          if (_original != null) TextButton.icon(
            onPressed: _cropPhoto,
            icon: const Icon(Icons.crop, size: 16),
            label: Text(_s('share_crop')),
          ),
        ])),
      ],
      const SizedBox(height: 16),
      _f(_nameController, 'Pet Name', Icons.pets),
      const SizedBox(height: 16),
      _f(_ageController, 'Age (e.g. 2 years)', Icons.cake_outlined),
      const SizedBox(height: 16),
      _f(_locationController, 'Location', Icons.location_on_outlined),
      const SizedBox(height: 16),
      DistrictField(
        value: _district,
        lang: Provider.of<LanguageProvider>(context).lang,
        onChanged: (d) => setState(() => _district = d),
      ),
      const SizedBox(height: 16),
      _f(_descriptionController, 'Tell us about your pet', Icons.description_outlined, maxLines: 4),
      const SizedBox(height: 16),
      _f(_contactController, 'Your Contact Number', Icons.phone_outlined, keyboardType: TextInputType.phone),
      const SizedBox(height: 16),
      Text(_t(context, 'Type', 'Type'), style: const TextStyle(fontWeight: FontWeight.w500, color: AppTheme.textDark)),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: _types.map((t) => ChoiceChip(
          label: Text(t[0].toUpperCase() + t.substring(1)),
          selected: _type == t,
          onSelected: (selected) {
            if (selected) setState(() => _type = t);
          },
          selectedColor: AppTheme.primary,
          labelStyle: TextStyle(
            color: _type == t ? Colors.white : AppTheme.textDark,
            fontWeight: FontWeight.w500,
          ),
          backgroundColor: AppTheme.lightGrey,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        )).toList(),
      ),
      const SizedBox(height: 16),
      Text(_t(context, 'Gender', 'Sexe'), style: const TextStyle(fontWeight: FontWeight.w500, color: AppTheme.textDark)),
      const SizedBox(height: 8),
      Wrap(
        spacing: 8,
        children: _genders.map((g) => ChoiceChip(
          label: Text(g),
          selected: _gender == g,
          onSelected: (selected) {
            if (selected) setState(() => _gender = g);
          },
          selectedColor: AppTheme.primary,
          labelStyle: TextStyle(
            color: _gender == g ? Colors.white : AppTheme.textDark,
            fontWeight: FontWeight.w500,
          ),
          backgroundColor: AppTheme.lightGrey,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        )).toList(),
      ),
      SwitchListTile(
        title: Text(_t(context, 'Vaccinated', 'Vaccine')), value: _vaccinated,
        activeThumbColor: AppTheme.primary, onChanged: (v) => setState(() => _vaccinated = v)),
      SwitchListTile(
        title: Text(_t(context, 'Sterilized', 'Sterilise')), value: _sterilized,
        activeThumbColor: AppTheme.primary, onChanged: (v) => setState(() => _sterilized = v)),
      SwitchListTile(title: Text(_t(context, 'Dewormed', 'Vermifuge')), value: _dewormed,
        activeThumbColor: AppTheme.primary, onChanged: (v) => setState(() => _dewormed = v)),
      if (_fromShare) CheckboxListTile(
        key: const Key('owner-agreed'),
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        activeColor: AppTheme.primary,
        value: _ownerAgreed,
        onChanged: (v) => setState(() => _ownerAgreed = v ?? false),
        title: Text(_s('share_consent')),
        subtitle: Text(_s(_ownerAgreed ? 'share_consent_on' : 'share_consent_off')),
      ),
      const SizedBox(height: 32),
      SizedBox(width: double.infinity, child: ElevatedButton(
        onPressed: _isLoading || _reading ? null : _submit,
        child: _isLoading
          ? const CircularProgressIndicator(color: Colors.white)
          : Text(_needsReview ? _s('share_send_review') : _t(context, 'List My Pet', 'Publier mon animal'), style: const TextStyle(fontSize: 16)))),
      const SizedBox(height: 20),
    ]));

  Widget _f(TextEditingController c, String label, IconData icon,
    {TextInputType keyboardType = TextInputType.text, int maxLines = 1}) =>
    TextField(controller: c, keyboardType: keyboardType, maxLines: maxLines,
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppTheme.primary, width: 2))));
}
