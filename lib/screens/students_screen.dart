// lib/screens/students_screen.dart

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../services/supabase_service.dart';

class StudentsScreen extends StatefulWidget {
  final ClassRoom activeClass;
  const StudentsScreen({super.key, required this.activeClass});

  @override
  State<StudentsScreen> createState() => _StudentsScreenState();
}

class _StudentsScreenState extends State<StudentsScreen> {
  List<Student> _students = [];
  bool _loading = true;

  @override
  void initState() { super.initState(); _load(); }

  @override
  void didUpdateWidget(StudentsScreen old) {
    super.didUpdateWidget(old);
    if (old.activeClass.id != widget.activeClass.id) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final students =
        await SupabaseService.getStudents(widget.activeClass.id);
    if (mounted) setState(() { _students = students; _loading = false; });
  }

  Future<void> _remove(Student s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Remove student?'),
        content: Text('Remove ${s.fullName} from this class?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await SupabaseService.removeStudent(s.memberId);
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Row(
                    children: [
                      Text(
                        '${_students.length}/100 students',
                        style: TextStyle(
                            fontSize: 13, color: Colors.grey.shade600),
                      ),
                      const Spacer(),
                      // Show class code for sharing
                      GestureDetector(
                        onTap: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                  'Class code: ${widget.activeClass.code}'),
                              duration: const Duration(seconds: 4),
                            ),
                          );
                        },
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .primaryContainer,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.vpn_key_outlined, size: 14),
                              const SizedBox(width: 4),
                              Text(
                                widget.activeClass.code,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 13,
                                    letterSpacing: 1),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: _students.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.people_outline,
                                  size: 56, color: Colors.grey),
                              const SizedBox(height: 12),
                              const Text('No students yet',
                                  style: TextStyle(color: Colors.grey)),
                              const SizedBox(height: 8),
                              Text(
                                'Share code: ${widget.activeClass.code}',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .primary),
                              ),
                            ],
                          ),
                        )
                      : RefreshIndicator(
                          onRefresh: _load,
                          child: ListView.separated(
                            padding: const EdgeInsets.all(12),
                            itemCount: _students.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 6),
                            itemBuilder: (_, i) {
                              final s = _students[i];
                              return Card(
                                margin: EdgeInsets.zero,
                                child: ListTile(
                                  leading: CircleAvatar(
                                    child: Text(
                                      s.fullName.isNotEmpty
                                          ? s.fullName[0].toUpperCase()
                                          : '?',
                                    ),
                                  ),
                                  title: Text(s.fullName),
                                  subtitle: Text(
                                    'Joined ${DateFormat('d MMM yyyy').format(s.joinedAt)}',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  trailing: IconButton(
                                    icon: const Icon(
                                        Icons.person_remove_outlined,
                                        color: Colors.red,
                                        size: 20),
                                    onPressed: () => _remove(s),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                ),
              ],
            ),
    );
  }
}
