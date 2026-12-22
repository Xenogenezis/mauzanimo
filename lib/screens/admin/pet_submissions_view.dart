import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../admin_web/audit.dart';
import '../../repositories/pet_submission_repository.dart';
import '../../utils/shared_post.dart';
import '../../widgets/app_image.dart';

/// "Shared listings" in the in-app admin.
class PetSubmissionsScreen extends StatelessWidget {
  const PetSubmissionsScreen({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Shared listings')),
        body: const PetSubmissionsView(),
      );
}

/// Pets listed from someone else's post, to approve or reject. Used by both
/// the in-app and the web admin.
class PetSubmissionsView extends StatefulWidget {
  const PetSubmissionsView({super.key});

  @override
  State<PetSubmissionsView> createState() => _PetSubmissionsViewState();
}

class _PetSubmissionsViewState extends State<PetSubmissionsView> {
  final _repository = PetSubmissionRepository();
  late final _stream = _repository.waiting.snapshots();
  final _busy = <String>{};

  Future<void> _decide(String id, Map<String, dynamic> data, {required bool approve}) async {
    final name = data['name'] as String? ?? 'this pet';
    final sure = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(approve ? 'Publish $name?' : 'Reject $name?'),
        content: Text(approve
            ? 'Only publish it if the owner agreed. The contact number will be visible to everyone.'
            : 'The submission and its contact details will be permanently deleted.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(approve ? 'Owner agreed, publish' : 'Reject'),
          ),
        ],
      ),
    );
    final admin = FirebaseAuth.instance.currentUser?.uid;
    if (sure != true || admin == null || !mounted) return;
    setState(() => _busy.add(id));
    final messenger = ScaffoldMessenger.of(context);
    try {
      if (approve) {
        await _repository.approve(id, data, admin);
      } else {
        await _repository.reject(id);
      }
      unawaited(logAdminAction(
        action: approve ? 'approve' : 'reject',
        collection: PetSubmissionRepository.collection,
        docId: id,
        summary: approve ? 'Shared listing published: $name' : 'Shared listing rejected',
      ));
      messenger.showSnackBar(SnackBar(content: Text(approve ? '$name is now listed' : 'Submission deleted')));
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text('That did not work. Please try again.')));
    } finally {
      if (mounted) setState(() => _busy.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _stream,
      builder: (context, snap) {
        if (snap.hasError) return const Center(child: Text('Could not load the shared listings.'));
        if (!snap.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snap.data!.docs;
        if (docs.isEmpty) return const Center(child: Text('No shared listings are waiting.'));
        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: docs.length + 1,
          itemBuilder: (context, i) {
            if (i == 0) {
              return const Padding(
                padding: EdgeInsets.only(bottom: 12),
                child: Text('Someone shared these from another person\'s post. '
                    'Contact the owner and publish only if they agree.'),
              );
            }
            final doc = docs[i - 1];
            return Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: PetSubmissionCard(
                  data: doc.data(),
                  busy: _busy.contains(doc.id),
                  onApprove: () => _decide(doc.id, doc.data(), approve: true),
                  onReject: () => _decide(doc.id, doc.data(), approve: false),
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class PetSubmissionCard extends StatelessWidget {
  final Map<String, dynamic> data;
  final bool busy;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  const PetSubmissionCard({
    super.key,
    required this.data,
    this.busy = false,
    required this.onApprove,
    required this.onReject,
  });

  String _s(String key) => (data[key] as String? ?? '').trim();

  @override
  Widget build(BuildContext context) {
    final source = cleanSourceUrl(_s('sourceUrl'));
    final facts = [_s('type'), _s('gender'), _s('age')].where((v) => v.isNotEmpty).join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: AppImage(_s('imageUrl'), width: 96, height: 96, decodeWidth: 96),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(_s('name'), style: Theme.of(context).textTheme.titleMedium),
                Text(facts),
                Text(_s('location')),
                SelectableText('Contact: ${_s('contact')}'),
              ]),
            ),
          ]),
          if (_s('description').isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(_s('description'), maxLines: 8, overflow: TextOverflow.ellipsis),
          ],
          const SizedBox(height: 8),
          Wrap(spacing: 8, runSpacing: 8, children: [
            if (source != null)
              TextButton.icon(
                icon: const Icon(Icons.open_in_new, size: 18),
                label: const Text('Original post'),
                onPressed: () => launchUrl(Uri.parse(source), mode: LaunchMode.externalApplication),
              ),
            FilledButton(onPressed: busy ? null : onApprove, child: const Text('Publish')),
            OutlinedButton(onPressed: busy ? null : onReject, child: const Text('Reject')),
          ]),
        ]),
      ),
    );
  }
}
