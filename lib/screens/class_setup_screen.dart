// lib/screens/class_setup_screen.dart

import 'package:flutter/material.dart';
import '../models/models.dart';
import '../services/supabase_service.dart';

class ClassSetupScreen extends StatefulWidget {
  final bool isAdmin;
  final Function(ClassRoom) onClassReady;
  const ClassSetupScreen(
      {super.key, required this.isAdmin, required this.onClassReady});

  @override
  State<ClassSetupScreen> createState() => _ClassSetupScreenState();
}

class _ClassSetupScreenState extends State<ClassSetupScreen> {
  final _ctrl = TextEditingController();
  bool _loading = false;

  Future<void> _submit() async {
    if (_ctrl.text.trim().isEmpty) return;
    setState(() => _loading = true);
    try {
      ClassRoom c;
      if (widget.isAdmin) {
        c = await SupabaseService.createClass(_ctrl.text.trim());
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text('Class created! Share this code with students: ${c.code}'),
            duration: const Duration(seconds: 8),
          ));
        }
      } else {
        c = await SupabaseService.joinClass(_ctrl.text.trim());
        if (mounted) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text('Joined ${c.name}!')));
        }
      }
      widget.onClassReady(c);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(e.toString())));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(28),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            widget.isAdmin ? Icons.add_circle_outline : Icons.group_add_outlined,
            size: 64,
            color: Theme.of(context).colorScheme.primary,
          ),
          const SizedBox(height: 20),
          Text(
            widget.isAdmin ? 'Create your first class' : 'Join a class',
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 8),
          Text(
            widget.isAdmin
                ? 'Give your class a name and a code will be generated automatically.'
                : 'Ask your teacher for the class code and enter it below.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey.shade600),
          ),
          const SizedBox(height: 28),
          TextField(
            controller: _ctrl,
            textCapitalization: widget.isAdmin
                ? TextCapitalization.words
                : TextCapitalization.characters,
            decoration: InputDecoration(
              labelText: widget.isAdmin ? 'Class name' : 'Class code',
              hintText: widget.isAdmin ? 'e.g. AI & ML Sem 4' : 'e.g. XK9P2M',
              border: const OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _loading ? null : _submit,
              child: _loading
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : Text(widget.isAdmin ? 'Create class' : 'Join class'),
            ),
          ),
        ],
      ),
    );
  }
}
