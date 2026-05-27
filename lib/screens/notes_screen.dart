// lib/screens/notes_screen.dart

import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';
import 'dart:io';
import '../models/models.dart';
import '../services/supabase_service.dart';

class NotesScreen extends StatefulWidget {
  final ClassRoom activeClass;
  final bool isAdmin;
  const NotesScreen(
      {super.key, required this.activeClass, required this.isAdmin});

  @override
  State<NotesScreen> createState() => _NotesScreenState();
}

class _NotesScreenState extends State<NotesScreen> {
  List<Note> _notes = [];
  bool _loading = true;
  bool _uploading = false;

  @override
  void initState() { super.initState(); _load(); }

  @override
  void didUpdateWidget(NotesScreen old) {
    super.didUpdateWidget(old);
    if (old.activeClass.id != widget.activeClass.id) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final notes = await SupabaseService.getNotes(widget.activeClass.id);
    if (mounted) setState(() { _notes = notes; _loading = false; });
  }

  Future<void> _upload() async {
    if (_notes.length >= 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Maximum 10 notes per class reached.')),
      );
      return;
    }

    final result = await FilePicker.platform.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['pdf', 'doc', 'docx', 'ppt', 'pptx', 'txt', 'png', 'jpg'],
      withData: true,
    );
    if (result == null || result.files.isEmpty) return;

    final file = result.files.first;
    if (file.bytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not read file.')));
      return;
    }

    // 20MB limit
    if (file.size > 20 * 1024 * 1024) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('File exceeds 20 MB limit.')));
      return;
    }

    // Ask for a title
    final titleCtrl = TextEditingController(text: file.name);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Upload note'),
        content: TextField(
          controller: titleCtrl,
          decoration: const InputDecoration(
            labelText: 'Title',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Upload')),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _uploading = true);
    try {
      await SupabaseService.uploadNote(
        classId: widget.activeClass.id,
        title: titleCtrl.text.trim().isEmpty ? file.name : titleCtrl.text.trim(),
        filePath: file.name,
        fileBytes: file.bytes!,
        fileSize: file.size,
      );
      _load();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _openNote(Note note) async {
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Preparing file...')));
    try {
      final url = await SupabaseService.getNoteDownloadUrl(note.filePath);
      final res = await http.get(Uri.parse(url));
      final dir = await getTemporaryDirectory();
      final fileName = note.filePath.split('/').last;
      final file = File('${dir.path}/$fileName');
      await file.writeAsBytes(res.bodyBytes);
      await OpenFilex.open(file.path);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Could not open file: $e')));
      }
    }
  }

  Future<void> _delete(Note note) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete note?'),
        content: Text('Delete "${note.title}"?'),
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
    if (ok == true) {
      await SupabaseService.deleteNote(
        noteId: note.id,
        classId: widget.activeClass.id,
        filePath: note.filePath,
        title: note.title,
      );
      _load();
    }
  }

  IconData _iconFor(String path) {
    final ext = path.split('.').last.toLowerCase();
    switch (ext) {
      case 'pdf':  return Icons.picture_as_pdf_outlined;
      case 'doc':
      case 'docx': return Icons.description_outlined;
      case 'ppt':
      case 'pptx': return Icons.slideshow_outlined;
      case 'png':
      case 'jpg':  return Icons.image_outlined;
      default:     return Icons.insert_drive_file_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                // File count indicator
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Row(
                    children: [
                      Text('${_notes.length}/10 notes',
                          style: TextStyle(
                              fontSize: 13, color: Colors.grey.shade600)),
                      const Spacer(),
                      if (_notes.length >= 10)
                        Text('Limit reached',
                            style: TextStyle(
                                fontSize: 12, color: Colors.red.shade400)),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                if (_uploading)
                  const LinearProgressIndicator(),
                Expanded(
                  child: _notes.isEmpty
                      ? const Center(
                          child: Text('No notes uploaded yet.',
                              style: TextStyle(color: Colors.grey)))
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.separated(
                            padding: const EdgeInsets.all(12),
                            itemCount: _notes.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (_, i) {
                              final n = _notes[i];
                              return Card(
                                margin: EdgeInsets.zero,
                                child: ListTile(
                                  leading: Icon(_iconFor(n.filePath),
                                      color: Theme.of(context)
                                          .colorScheme
                                          .primary),
                                  title: Text(n.title),
                                  subtitle: Text(
                                    '${n.fileSizeDisplay}  •  ${DateFormat('d MMM yyyy').format(n.createdAt)}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  trailing: widget.isAdmin
                                      ? IconButton(
                                          icon: const Icon(
                                              Icons.delete_outline,
                                              color: Colors.red,
                                              size: 20),
                                          onPressed: () => _delete(n),
                                        )
                                      : const Icon(Icons.download_outlined,
                                          size: 20),
                                  onTap: () => _openNote(n),
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ],
            ),
      floatingActionButton: widget.isAdmin && _notes.length < 10
          ? FloatingActionButton(
              onPressed: _upload,
              child: const Icon(Icons.upload_file),
            )
          : null,
    );
  }
}
