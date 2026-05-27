// lib/screens/announcements_screen.dart

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../services/supabase_service.dart';

class AnnouncementsScreen extends StatefulWidget {
  final ClassRoom activeClass;
  final bool isAdmin;
  const AnnouncementsScreen(
      {super.key, required this.activeClass, required this.isAdmin});

  @override
  State<AnnouncementsScreen> createState() => _AnnouncementsScreenState();
}

class _AnnouncementsScreenState extends State<AnnouncementsScreen> {
  List<Announcement> _items = [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(AnnouncementsScreen old) {
    super.didUpdateWidget(old);
    if (old.activeClass.id != widget.activeClass.id) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final items =
        await SupabaseService.getAnnouncements(widget.activeClass.id);
    if (mounted) setState(() { _items = items; _loading = false; });
  }

  Future<void> _postDialog() async {
    final titleCtrl = TextEditingController();
    final bodyCtrl  = TextEditingController();
    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Post announcement'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(
                  labelText: 'Title *', border: OutlineInputBorder()),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: bodyCtrl,
              maxLines: 3,
              decoration: const InputDecoration(
                  labelText: 'Message (optional)',
                  border: OutlineInputBorder()),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty) return;
              Navigator.pop(context);
              await SupabaseService.postAnnouncement(
                classId: widget.activeClass.id,
                title: titleCtrl.text.trim(),
                body: bodyCtrl.text.trim().isEmpty
                    ? null
                    : bodyCtrl.text.trim(),
              );
              _load();
            },
            child: const Text('Post'),
          ),
        ],
      ),
    );
  }

  Future<void> _delete(Announcement a) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete announcement?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await SupabaseService.deleteAnnouncement(a.id);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? const Center(
                  child: Text('No announcements yet.',
                      style: TextStyle(color: Colors.grey)))
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: _items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) {
                      final a = _items[i];
                      return Card(
                        margin: EdgeInsets.zero,
                        child: ListTile(
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 8),
                          leading: CircleAvatar(
                            backgroundColor: Theme.of(context)
                                .colorScheme
                                .primaryContainer,
                            child: const Icon(Icons.campaign, size: 20),
                          ),
                          title: Text(a.title,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w500)),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (a.body != null) ...[
                                const SizedBox(height: 4),
                                Text(a.body!),
                              ],
                              const SizedBox(height: 4),
                              Text(
                                DateFormat('d MMM yyyy, h:mm a')
                                    .format(a.createdAt.toLocal()),
                                style: TextStyle(
                                    fontSize: 11,
                                    color: Colors.grey.shade500),
                              ),
                            ],
                          ),
                          trailing: widget.isAdmin
                              ? IconButton(
                                  icon: const Icon(Icons.delete_outline,
                                      color: Colors.red, size: 20),
                                  onPressed: () => _delete(a),
                                )
                              : null,
                        ),
                      );
                    },
                  ),
                ),
      floatingActionButton: widget.isAdmin
          ? FloatingActionButton(
              onPressed: _postDialog,
              child: const Icon(Icons.add),
            )
          : null,
    );
  }
}
