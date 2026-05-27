// lib/services/supabase_service.dart

import 'dart:math';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/models.dart';

class SupabaseService {
  static final _sb = Supabase.instance.client;

  static String get currentUserId => _sb.auth.currentUser!.id;

  static Future<void> signUp({
    required String email,
    required String password,
    required String fullName,
    required String role,
  }) async {
    await _sb.auth.signUp(
      email: email,
      password: password,
      data: {
        'full_name': fullName,
        'role': role,
      },
    );
  }

  static Future<void> signIn(String email, String password) async {
    await _sb.auth.signInWithPassword(email: email, password: password);
  }

  static Future<void> signOut() async {
    await _sb.auth.signOut();
  }

  static Future<UserProfile?> getProfile() async {
    final uid = _sb.auth.currentUser?.id;
    if (uid == null) return null;
    try {
      final res = await _sb.from('profiles').select().eq('id', uid).maybeSingle();
      if (res == null) return null;
      return UserProfile.fromMap(res);
    } catch (e) {
      return null;
    }
  }

  static String _generateCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rng = Random.secure();
    return List.generate(6, (_) => chars[rng.nextInt(chars.length)]).join();
  }

  static Future<ClassRoom> createClass(String name) async {
    final existing = await _sb.from('classes').select('id').eq('admin_id', currentUserId);
    if ((existing as List).length >= 3) throw Exception('You can create at most 3 classes.');
    String code;
    while (true) {
      code = _generateCode();
      final check = await _sb.from('classes').select('id').eq('code', code).maybeSingle();
      if (check == null) break;
    }
    final res = await _sb.from('classes').insert({'name': name, 'code': code, 'admin_id': currentUserId}).select().single();
    return ClassRoom.fromMap(res);
  }

  static Future<List<ClassRoom>> getMyClasses(bool isAdmin) async {
    try {
      if (isAdmin) {
        final res = await _sb.from('classes').select().eq('admin_id', currentUserId).order('created_at');
        return (res as List).map((e) => ClassRoom.fromMap(e)).toList();
      } else {
        final res = await _sb.from('class_members').select('classes(*)').eq('student_id', currentUserId);
        return (res as List).map((e) => ClassRoom.fromMap(e['classes'])).toList();
      }
    } catch (e) {
      return [];
    }
  }

  static Future<ClassRoom> joinClass(String code) async {
    final existing = await _sb.from('class_members').select('id').eq('student_id', currentUserId);
    if ((existing as List).length >= 3) throw Exception('You can join at most 3 classes.');
    final classRes = await _sb.from('classes').select().eq('code', code.toUpperCase()).maybeSingle();
    if (classRes == null) throw Exception('Class code not found.');
    final classRoom = ClassRoom.fromMap(classRes);
    final memberCount = await _sb.from('class_members').select('id').eq('class_id', classRoom.id);
    if ((memberCount as List).length >= 100) throw Exception('This class is full (100 students max).');
    final alreadyMember = await _sb.from('class_members').select('id').eq('class_id', classRoom.id).eq('student_id', currentUserId).maybeSingle();
    if (alreadyMember != null) throw Exception('You already joined this class.');
    await _sb.from('class_members').insert({'class_id': classRoom.id, 'student_id': currentUserId});
    return classRoom;
  }

  static Future<List<Announcement>> getAnnouncements(String classId) async {
    try {
      final res = await _sb.from('announcements').select().eq('class_id', classId).order('created_at', ascending: false);
      return (res as List).map((e) => Announcement.fromMap(e)).toList();
    } catch (e) { return []; }
  }

  static Future<void> postAnnouncement({required String classId, required String title, String? body}) async {
    try {
      await _sb.from('announcements').insert({'class_id': classId, 'title': title, 'body': body, 'created_by': currentUserId});
    } catch (e) {}
  }

  static Future<void> deleteAnnouncement(String id) async {
    await _sb.from('announcements').delete().eq('id', id);
  }

  static Future<List<TimeSlot>> getTimeSlots(String classId) async {
    try {
      final res = await _sb.from('time_slots').select().eq('class_id', classId).order('slot_order');
      return (res as List).map((e) => TimeSlot.fromMap(e)).toList();
    } catch (e) { return []; }
  }

  static Future<void> addTimeSlot({required String classId, required TimeOfDay start, required TimeOfDay end, String? label, required bool isBreak, required int order}) async {
    String f(TimeOfDay t) => '${t.hour.toString().padLeft(2,'0')}:${t.minute.toString().padLeft(2,'0')}:00';
    await _sb.from('time_slots').insert({'class_id': classId, 'start_time': f(start), 'end_time': f(end), 'label': label?.isEmpty == true ? null : label, 'is_break': isBreak, 'slot_order': order});
  }

  static Future<void> deleteTimeSlot(String id) async {
    await _sb.from('time_slots').delete().eq('id', id);
  }

  static Future<List<TimetableEntry>> getTimetableEntries(String classId) async {
    try {
      final res = await _sb.from('timetable_entries').select().eq('class_id', classId);
      return (res as List).map((e) => TimetableEntry.fromMap(e)).toList();
    } catch (e) { return []; }
  }

  static Future<void> addTimetableEntry({required String classId, required String day, required String slotId, required String code, required String name, String? faculty, String? room, required Color color}) async {
    final hex = '#${color.value.toRadixString(16).substring(2).toUpperCase()}';
    await _sb.from('timetable_entries').insert({'class_id': classId, 'day_of_week': day, 'time_slot_id': slotId, 'subject_code': code, 'subject_name': name, 'faculty_name': faculty?.isEmpty == true ? null : faculty, 'room': room?.isEmpty == true ? null : room, 'color_hex': hex});
    await postAnnouncement(classId: classId, title: 'Timetable updated', body: '$name added on $day');
  }

  static Future<void> deleteTimetableEntry({required String entryId, required String classId, required String subjectName, required String day}) async {
    await _sb.from('timetable_entries').delete().eq('id', entryId);
    await postAnnouncement(classId: classId, title: 'Timetable updated', body: '$subjectName removed from $day');
  }

  static Future<List<CalendarEvent>> getCalendarEvents(String classId) async {
    try {
      final res = await _sb.from('calendar_events').select().eq('class_id', classId).order('event_date');
      return (res as List).map((e) => CalendarEvent.fromMap(e)).toList();
    } catch (e) { return []; }
  }

  static Future<void> addCalendarEvent({required String classId, required String title, String? description, required DateTime date, required String type}) async {
    await _sb.from('calendar_events').insert({'class_id': classId, 'title': title, 'description': description?.isEmpty == true ? null : description, 'event_date': date.toIso8601String().split('T')[0], 'event_type': type, 'created_by': currentUserId});
    await postAnnouncement(classId: classId, title: '${_capitalize(type)}: $title', body: 'On ${date.day}/${date.month}/${date.year}${description != null && description.isNotEmpty ? ' — $description' : ''}');
  }

  static Future<void> deleteCalendarEvent({required String eventId, required String classId, required String title}) async {
    await _sb.from('calendar_events').delete().eq('id', eventId);
    await postAnnouncement(classId: classId, title: 'Event removed: $title');
  }

  static String _capitalize(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  static Future<List<Note>> getNotes(String classId) async {
    try {
      final res = await _sb.from('notes').select().eq('class_id', classId).order('created_at', ascending: false);
      return (res as List).map((e) => Note.fromMap(e)).toList();
    } catch (e) { return []; }
  }

  static Future<void> uploadNote({required String classId, required String title, required String filePath, required List<int> fileBytes, required int fileSize}) async {
    final existing = await _sb.from('notes').select('id').eq('class_id', classId);
    if ((existing as List).length >= 10) throw Exception('Maximum 10 notes per class.');
    final storagePath = '$classId/${DateTime.now().millisecondsSinceEpoch}_$filePath';
    await _sb.storage.from('notes').uploadBinary(storagePath, Uint8List.fromList(fileBytes));
    await _sb.from('notes').insert({'class_id': classId, 'title': title, 'file_path': storagePath, 'file_size': fileSize, 'uploaded_by': currentUserId});
    await postAnnouncement(classId: classId, title: 'New note uploaded: $title');
  }

  static Future<String> getNoteDownloadUrl(String filePath) async {
    return await _sb.storage.from('notes').createSignedUrl(filePath, 3600);
  }

  static Future<void> deleteNote({required String noteId, required String classId, required String filePath, required String title}) async {
    await _sb.storage.from('notes').remove([filePath]);
    await _sb.from('notes').delete().eq('id', noteId);
    await postAnnouncement(classId: classId, title: 'Note removed: $title');
  }

  static Future<List<Student>> getStudents(String classId) async {
    try {
      final res = await _sb.from('class_members').select('id, student_id, joined_at, profiles(full_name)').eq('class_id', classId).order('joined_at');
      return (res as List).map((e) => Student(memberId: e['id'], studentId: e['student_id'], fullName: e['profiles']?['full_name'] ?? 'Unknown', joinedAt: DateTime.parse(e['joined_at']))).toList();
    } catch (e) { return []; }
  }

  static Future<void> removeStudent(String memberId) async {
    await _sb.from('class_members').delete().eq('id', memberId);
  }

  static Future<String> buildChatContext(String classId) async {
    try {
      final slots = await getTimeSlots(classId);
      final entries = await getTimetableEntries(classId);
      final events = await getCalendarEvents(classId);
      final announcements = await getAnnouncements(classId);
      final buffer = StringBuffer();
      buffer.writeln('=== WEEKLY TIMETABLE ===');
      const days = ['Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'];
      for (final day in days) {
        final dayEntries = entries.where((e) => e.dayOfWeek == day).toList();
        if (dayEntries.isEmpty) continue;
        buffer.writeln('$day:');
        for (final entry in dayEntries) {
          final slot = slots.firstWhere((s) => s.id == entry.timeSlotId, orElse: () => slots.first);
          buffer.writeln('  ${slot.timeRange} — ${entry.subjectCode} (${entry.subjectName})${entry.facultyName != null ? ', Faculty: ${entry.facultyName}' : ''}${entry.room != null ? ', Room: ${entry.room}' : ''}');
        }
      }
      buffer.writeln('\n=== CALENDAR EVENTS ===');
      for (final event in events) {
        buffer.writeln('${event.eventDate.day}/${event.eventDate.month}/${event.eventDate.year} [${event.typeLabel}] ${event.title}${event.description != null ? ': ${event.description}' : ''}');
      }
      buffer.writeln('\n=== RECENT ANNOUNCEMENTS ===');
      for (final a in announcements.take(10)) {
        buffer.writeln('• ${a.title}${a.body != null ? ': ${a.body}' : ''}');
      }
      return buffer.toString();
    } catch (e) {
      return 'No class data available yet.';
    }
  }
}