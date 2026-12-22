import 'package:cloud_firestore/cloud_firestore.dart';

/// Listings made from someone else's post, waiting for an admin to check with
/// the pet's owner.
///
/// They live in `pet_submissions`, not in `pets` with a hidden flag: pets can
/// be read by anyone, and these hold the name and phone number of a person
/// who has not agreed to be listed. Only the sender and admins can read them,
/// and they are deleted once decided.
class PetSubmissionRepository {
  final FirebaseFirestore _firestore;
  PetSubmissionRepository([FirebaseFirestore? firestore]) : _firestore = firestore ?? FirebaseFirestore.instance;

  static const collection = 'pet_submissions';

  Query<Map<String, dynamic>> get waiting =>
      _firestore.collection(collection).orderBy('createdAt', descending: true);

  Future<void> submit(Map<String, dynamic> listing, String uid) =>
      _firestore.collection(collection).add({
        ...listing,
        'submittedBy': uid,
        'createdAt': FieldValue.serverTimestamp(),
      });

  /// Publishes the listing (as the sender's) and removes the submission. The
  /// pet keeps the submission's id, so approving twice cannot list it twice.
  Future<void> approve(String id, Map<String, dynamic> submission, String adminUid) {
    final batch = _firestore.batch()
      ..set(_firestore.collection('pets').doc(id), petFromSubmission(submission, adminUid))
      ..delete(_firestore.collection(collection).doc(id));
    return batch.commit();
  }

  Future<void> reject(String id) => _firestore.collection(collection).doc(id).delete();
}

/// The `pets` document for an approved [submission].
Map<String, dynamic> petFromSubmission(Map<String, dynamic> submission, String adminUid) => {
      for (final e in submission.entries)
        if (e.key != 'submittedBy' && e.key != 'createdAt') e.key: e.value,
      'uploadedBy': submission['submittedBy'],
      'isUserUpload': true,
      'status': 'available',
      'reviewedBy': adminUid,
      'createdAt': FieldValue.serverTimestamp(),
    };
