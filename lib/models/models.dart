// lib/models/models.dart

import 'package:flutter/material.dart';

// ── Profile ───────────────────────────────────────────────────
class UserProfile {
  final String id;
  final String fullName;
  final String role; // 'admin' or 'student'

  UserProfile({required this.id, required this.fullName, required this.role});

  factory UserProfile.fromMap(Map<String, dynamic> m) => UserProfile(
        id: m['id'],
        fullName: m['full_name'] ?? 'User',
        role: m['role'],
      );

  bool get isAdmin => role == 'admin';
}

// ── Class ─────────────────────────────────────────────────────
class ClassRoom {
  final String id;
  final String name;
  final String code;
  final String adminId;

  ClassRoom({
    required this.id,
    required this.name,
    required this.code,
    required this.adminId,
  });

  factory ClassRoom.fromMap(Map<String, dynamic> m) => ClassRoom(
        id: m['id'],
        name: m['name'],
        code: m['code'],
        adminId: m['admin_id'],
      );
}

// ── TimeSlot ──────────────────────────────────────────────────
class TimeSlot {
  final String id;
  final String classId;
  final TimeOfDay startTime;
  final TimeOfDay endTime;
  final String? label;
  final bool isBreak;
  final int slotOrder;

  TimeSlot({
    required this.id,
    required this.classId,
    required this.startTime,
    required this.endTime,
    this.label,
    required this.isBreak,
    required this.slotOrder,
  });

  factory TimeSlot.fromMap(Map<String, dynamic> m) {
    final s = (m['start_time'] as String).split(':');
    final e = (m['end_time'] as String).split(':');
    return TimeSlot(
      id: m['id'],
      classId: m['class_id'],
      startTime: TimeOfDay(hour: int.parse(s[0]), minute: int.parse(s[1])),
      endTime: TimeOfDay(hour: int.parse(e[0]), minute: int.parse(e[1])),
      label: m['label'],
      isBreak: m['is_break'] ?? false,
      slotOrder: m['slot_order'] ?? 0,
    );
  }

  String get timeRange {
    f(TimeOfDay t) => '${t.hour.toString().padLeft(2,'0')}:${t.minute.toString().padLeft(2,'0')}';
    return '${f(startTime)}–${f(endTime)}';
  }

  String get displayLabel => label != null ? '$timeRange\n$label' : timeRange;
}

// ── TimetableEntry ────────────────────────────────────────────
class TimetableEntry {
  final String id;
  final String classId;
  final String dayOfWeek;
  final String timeSlotId;
  final String subjectCode;
  final String subjectName;
  final String? facultyName;
  final String? room;
  final Color color;

  TimetableEntry({
    required this.id,
    required this.classId,
    required this.dayOfWeek,
    required this.timeSlotId,
    required this.subjectCode,
    required this.subjectName,
    this.facultyName,
    this.room,
    required this.color,
  });

  factory TimetableEntry.fromMap(Map<String, dynamic> m) {
    final hex = (m['color_hex'] as String? ?? '#C8E6FA').replaceFirst('#', '');
    return TimetableEntry(
      id: m['id'],
      classId: m['class_id'],
      dayOfWeek: m['day_of_week'],
      timeSlotId: m['time_slot_id'],
      subjectCode: m['subject_code'],
      subjectName: m['subject_name'],
      facultyName: m['faculty_name'],
      room: m['room'],
      color: Color(int.parse('FF$hex', radix: 16)),
    );
  }
}

// ── CalendarEvent ─────────────────────────────────────────────
class CalendarEvent {
  final String id;
  final String classId;
  final String title;
  final String? description;
  final DateTime eventDate;
  final String eventType; // 'holiday','deadline','event'

  CalendarEvent({
    required this.id,
    required this.classId,
    required this.title,
    this.description,
    required this.eventDate,
    required this.eventType,
  });

  factory CalendarEvent.fromMap(Map<String, dynamic> m) => CalendarEvent(
        id: m['id'],
        classId: m['class_id'],
        title: m['title'],
        description: m['description'],
        eventDate: DateTime.parse(m['event_date']),
        eventType: m['event_type'],
      );

  Color get color {
    switch (eventType) {
      case 'holiday':  return Colors.green.shade300;
      case 'deadline': return Colors.red.shade300;
      default:         return Colors.orange.shade300;
    }
  }

  String get typeLabel {
    switch (eventType) {
      case 'holiday':  return 'Holiday';
      case 'deadline': return 'Deadline';
      default:         return 'Event';
    }
  }
}

// ── Announcement ──────────────────────────────────────────────
class Announcement {
  final String id;
  final String classId;
  final String title;
  final String? body;
  final DateTime createdAt;

  Announcement({
    required this.id,
    required this.classId,
    required this.title,
    this.body,
    required this.createdAt,
  });

  factory Announcement.fromMap(Map<String, dynamic> m) => Announcement(
        id: m['id'],
        classId: m['class_id'],
        title: m['title'],
        body: m['body'],
        createdAt: DateTime.parse(m['created_at']),
      );
}

// ── Note ──────────────────────────────────────────────────────
class Note {
  final String id;
  final String classId;
  final String title;
  final String filePath;
  final int? fileSize;
  final DateTime createdAt;

  Note({
    required this.id,
    required this.classId,
    required this.title,
    required this.filePath,
    this.fileSize,
    required this.createdAt,
  });

  factory Note.fromMap(Map<String, dynamic> m) => Note(
        id: m['id'],
        classId: m['class_id'],
        title: m['title'],
        filePath: m['file_path'],
        fileSize: m['file_size'],
        createdAt: DateTime.parse(m['created_at']),
      );

  String get fileSizeDisplay {
    if (fileSize == null) return '';
    final mb = fileSize! / (1024 * 1024);
    return '${mb.toStringAsFixed(1)} MB';
  }
}

// ── Student (for admin students tab) ─────────────────────────
class Student {
  final String memberId;
  final String studentId;
  final String fullName;
  final DateTime joinedAt;

  Student({
    required this.memberId,
    required this.studentId,
    required this.fullName,
    required this.joinedAt,
  });
}
