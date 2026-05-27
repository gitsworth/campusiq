// lib/screens/schedule_screen.dart

import 'package:flutter/material.dart';
import 'package:table_calendar/table_calendar.dart';
import 'package:intl/intl.dart';
import '../models/models.dart';
import '../services/supabase_service.dart';

class ScheduleScreen extends StatelessWidget {
  final ClassRoom activeClass;
  final bool isAdmin;
  const ScheduleScreen(
      {super.key, required this.activeClass, required this.isAdmin});

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          const TabBar(
            tabs: [
              Tab(text: 'Timetable'),
              Tab(text: 'Calendar'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _TimetableTab(activeClass: activeClass, isAdmin: isAdmin),
                _CalendarTab(activeClass: activeClass, isAdmin: isAdmin),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TimetableTab extends StatefulWidget {
  final ClassRoom activeClass;
  final bool isAdmin;
  const _TimetableTab({required this.activeClass, required this.isAdmin});

  @override
  State<_TimetableTab> createState() => _TimetableTabState();
}

class _TimetableTabState extends State<_TimetableTab> {
  List<TimeSlot> _slots = [];
  List<TimetableEntry> _entries = [];
  bool _loading = true;

  static const _days = [
    'Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'
  ];

  @override
  void initState() { super.initState(); _load(); }

  @override
  void didUpdateWidget(_TimetableTab old) {
    super.didUpdateWidget(old);
    if (old.activeClass.id != widget.activeClass.id) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final slots = await SupabaseService.getTimeSlots(widget.activeClass.id);
      final entries = await SupabaseService.getTimetableEntries(widget.activeClass.id);
      if (mounted) setState(() { _slots = slots; _entries = entries; _loading = false; });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  TimetableEntry? _entryFor(String day, String slotId) {
    try {
      return _entries.firstWhere((e) => e.dayOfWeek == day && e.timeSlotId == slotId);
    } catch (_) { return null; }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_slots.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.table_chart_outlined, size: 56, color: Colors.grey),
            const SizedBox(height: 12),
            const Text('No time slots yet', style: TextStyle(fontSize: 16, color: Colors.grey)),
            if (widget.isAdmin) ...[
              const SizedBox(height: 8),
              FilledButton.icon(onPressed: _showAddSlotDialog, icon: const Icon(Icons.add), label: const Text('Add first time slot')),
            ],
          ],
        ),
      );
    }

    return Column(
      children: [
        Expanded(
          child: SingleChildScrollView(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: _buildGrid(),
            ),
          ),
        ),
        if (widget.isAdmin)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(child: OutlinedButton.icon(onPressed: _showAddSlotDialog, icon: const Icon(Icons.more_time, size: 18), label: const Text('Add time slot'))),
                const SizedBox(width: 10),
                Expanded(child: OutlinedButton.icon(onPressed: _showManageSlots, icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Manage slots'))),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildGrid() {
    return Table(
      border: TableBorder.all(color: Colors.grey.shade200),
      defaultColumnWidth: const FixedColumnWidth(110),
      columnWidths: const {0: FixedColumnWidth(72)},
      children: [_headerRow(), ..._days.map(_dayRow)],
    );
  }

  TableRow _headerRow() {
    return TableRow(
      decoration: BoxDecoration(color: Colors.grey.shade100),
      children: [_cell('', isHeader: true), ..._slots.map((s) => _slotHeader(s))],
    );
  }

  TableRow _dayRow(String day) {
    return TableRow(children: [
      _cell(day.substring(0, 3), isHeader: true),
      ..._slots.map((slot) => _buildCell(day, slot)),
    ]);
  }

  Widget _cell(String text, {bool isHeader = false}) {
    return Container(
      height: 56, alignment: Alignment.center, padding: const EdgeInsets.all(4),
      child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500, color: isHeader ? Colors.grey.shade700 : Colors.black87)),
    );
  }

  Widget _slotHeader(TimeSlot slot) {
    return Container(
      height: 56, padding: const EdgeInsets.all(4),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(slot.timeRange, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w500), textAlign: TextAlign.center),
          if (slot.label != null)
            Text(slot.label!, style: TextStyle(fontSize: 9, color: slot.isBreak ? Colors.orange.shade700 : Colors.blue.shade700, fontStyle: FontStyle.italic), textAlign: TextAlign.center),
        ],
      ),
    );
  }

  Widget _buildCell(String day, TimeSlot slot) {
    if (slot.isBreak) {
      return Container(height: 56, color: Colors.grey.shade50, alignment: Alignment.center,
        child: Text(slot.label ?? '—', style: TextStyle(fontSize: 10, color: Colors.grey.shade400, fontStyle: FontStyle.italic)));
    }
    final entry = _entryFor(day, slot.id);
    if (entry == null) {
      return GestureDetector(
        onTap: widget.isAdmin ? () => _showAddEntryDialog(day, slot) : null,
        child: Container(height: 56, alignment: Alignment.center,
          child: widget.isAdmin ? Icon(Icons.add, size: 16, color: Colors.grey.shade300) : null),
      );
    }
    return GestureDetector(
      onTap: () => _showEntryDetails(entry, slot),
      onLongPress: widget.isAdmin ? () => _confirmDelete(entry) : null,
      child: Container(
        height: 56, padding: const EdgeInsets.all(4),
        color: entry.color.withOpacity(0.7),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(entry.subjectCode, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
            Text(entry.subjectName, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 9)),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddSlotDialog() async {
    TimeOfDay start = const TimeOfDay(hour: 9, minute: 0);
    TimeOfDay end = const TimeOfDay(hour: 10, minute: 0);
    final labelCtrl = TextEditingController();
    bool isBreak = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Add time slot'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(contentPadding: EdgeInsets.zero, title: const Text('Start time'),
                  trailing: TextButton(onPressed: () async { final t = await showTimePicker(context: ctx, initialTime: start); if (t != null) setS(() => start = t); }, child: Text(_fmt(start)))),
                ListTile(contentPadding: EdgeInsets.zero, title: const Text('End time'),
                  trailing: TextButton(onPressed: () async { final t = await showTimePicker(context: ctx, initialTime: end); if (t != null) setS(() => end = t); }, child: Text(_fmt(end)))),
                TextField(controller: labelCtrl, decoration: const InputDecoration(labelText: 'Label (optional)', hintText: 'e.g. Snacks, Lunch, Break', border: OutlineInputBorder())),
                const SizedBox(height: 8),
                SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('This is a break slot'), value: isBreak, onChanged: (v) => setS(() => isBreak = v)),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                Navigator.pop(ctx);
                await SupabaseService.addTimeSlot(
                  classId: widget.activeClass.id, start: start, end: end,
                  label: labelCtrl.text.trim().isEmpty ? null : labelCtrl.text.trim(),
                  isBreak: isBreak,
                  order: _slots.isEmpty ? 1 : _slots.map((s) => s.slotOrder).reduce((a, b) => a > b ? a : b) + 1,
                );
                _load();
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAddEntryDialog(String day, TimeSlot slot) async {
    final codeCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final facCtrl = TextEditingController();
    final roomCtrl = TextEditingController();
    Color picked = const Color(0xFFC8E6FA);
    final colors = [const Color(0xFFC8E6FA), const Color(0xFFD7D7FD), const Color(0xFFD0EEC8), const Color(0xFFFDE8C2), const Color(0xFFFDD0C4), const Color(0xFFC2EBE0), const Color(0xFFFDD7E8), const Color(0xFFFDC8C8)];

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text('Add class — ${day.substring(0, 3)} ${slot.timeRange}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: codeCtrl, textCapitalization: TextCapitalization.characters, decoration: const InputDecoration(labelText: 'Subject code *', hintText: 'e.g. ADA', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Subject name *', hintText: 'e.g. Artificial Intelligence', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: facCtrl, decoration: const InputDecoration(labelText: 'Faculty name', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: roomCtrl, decoration: const InputDecoration(labelText: 'Room', border: OutlineInputBorder())),
                const SizedBox(height: 12),
                Align(alignment: Alignment.centerLeft, child: Text('Colour', style: TextStyle(fontSize: 13, color: Colors.grey.shade600))),
                const SizedBox(height: 8),
                Wrap(spacing: 8, children: colors.map((c) => GestureDetector(
                  onTap: () => setS(() => picked = c),
                  child: Container(width: 30, height: 30, decoration: BoxDecoration(color: c, shape: BoxShape.circle, border: Border.all(color: picked == c ? Colors.black87 : Colors.grey.shade300, width: picked == c ? 2.5 : 1))),
                )).toList()),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                if (codeCtrl.text.isEmpty || nameCtrl.text.isEmpty) return;
                Navigator.pop(ctx);
                await SupabaseService.addTimetableEntry(
                  classId: widget.activeClass.id, day: day, slotId: slot.id,
                  code: codeCtrl.text.trim().toUpperCase(), name: nameCtrl.text.trim(),
                  faculty: facCtrl.text.trim(), room: roomCtrl.text.trim(), color: picked,
                );
                _load();
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
  }

  void _showEntryDetails(TimetableEntry entry, TimeSlot slot) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      builder: (_) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(entry.subjectCode, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            Text(entry.subjectName, style: const TextStyle(fontSize: 15)),
            const Divider(height: 20),
            if (entry.facultyName != null) _detail(Icons.person_outline, entry.facultyName!),
            if (entry.room != null) _detail(Icons.room_outlined, entry.room!),
            _detail(Icons.access_time, slot.timeRange),
            if (widget.isAdmin) ...[
              const SizedBox(height: 8),
              SizedBox(width: double.infinity, child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                onPressed: () { Navigator.pop(context); _confirmDelete(entry); },
                icon: const Icon(Icons.delete_outline), label: const Text('Remove'),
              )),
            ],
          ],
        ),
      ),
    );
  }

  Widget _detail(IconData icon, String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Row(children: [Icon(icon, size: 18, color: Colors.grey), const SizedBox(width: 10), Text(text)]),
  );

  Future<void> _confirmDelete(TimetableEntry entry) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Remove class?'),
        content: Text('Remove ${entry.subjectCode} from ${entry.dayOfWeek}?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red), onPressed: () => Navigator.pop(context, true), child: const Text('Remove')),
        ],
      ),
    );
    if (ok == true) {
      await SupabaseService.deleteTimetableEntry(entryId: entry.id, classId: widget.activeClass.id, subjectName: entry.subjectName, day: entry.dayOfWeek);
      _load();
    }
  }

  Future<void> _showManageSlots() async {
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Manage time slots'),
        content: SizedBox(
          width: 300,
          child: ListView.builder(
            shrinkWrap: true,
            itemCount: _slots.length,
            itemBuilder: (_, i) {
              final s = _slots[i];
              return ListTile(
                dense: true,
                leading: Icon(s.isBreak ? Icons.coffee_outlined : Icons.schedule, size: 18),
                title: Text(s.timeRange, style: const TextStyle(fontSize: 13)),
                subtitle: s.label != null ? Text(s.label!) : null,
                trailing: IconButton(
                  icon: const Icon(Icons.close, color: Colors.red, size: 18),
                  onPressed: () async { Navigator.pop(ctx); await SupabaseService.deleteTimeSlot(s.id); _load(); },
                ),
              );
            },
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done'))],
      ),
    );
  }

  String _fmt(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
}

class _CalendarTab extends StatefulWidget {
  final ClassRoom activeClass;
  final bool isAdmin;
  const _CalendarTab({required this.activeClass, required this.isAdmin});

  @override
  State<_CalendarTab> createState() => _CalendarTabState();
}

class _CalendarTabState extends State<_CalendarTab> {
  List<CalendarEvent> _events = [];
  DateTime _focused = DateTime.now();
  DateTime _selected = DateTime.now();
  bool _loading = true;
  String _view = 'month';

  @override
  void initState() { super.initState(); _load(); }

  @override
  void didUpdateWidget(_CalendarTab old) {
    super.didUpdateWidget(old);
    if (old.activeClass.id != widget.activeClass.id) _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final events = await SupabaseService.getCalendarEvents(widget.activeClass.id);
      if (mounted) setState(() { _events = events; _loading = false; });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  List<CalendarEvent> _eventsFor(DateTime day) =>
      _events.where((e) => isSameDay(e.eventDate, day)).toList();

  List<CalendarEvent> get _selectedEvents => _eventsFor(_selected);

  List<CalendarEvent> get _thisWeekEvents {
    final now = DateTime.now();
    final start = now.subtract(Duration(days: now.weekday - 1));
    final end = start.add(const Duration(days: 6));
    return _events.where((e) => !e.eventDate.isBefore(start) && !e.eventDate.isAfter(end)).toList()
      ..sort((a, b) => a.eventDate.compareTo(b.eventDate));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());

    return Scaffold(
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'month', label: Text('Month')),
                ButtonSegment(value: 'week', label: Text('This week')),
                ButtonSegment(value: 'day', label: Text('Today')),
              ],
              selected: {_view},
              onSelectionChanged: (s) => setState(() => _view = s.first),
            ),
          ),
          if (_view == 'month') ...[
            TableCalendar<CalendarEvent>(
              firstDay: DateTime(DateTime.now().year - 1),
              lastDay: DateTime(DateTime.now().year + 2),
              focusedDay: _focused,
              selectedDayPredicate: (d) => isSameDay(d, _selected),
              eventLoader: _eventsFor,
              calendarFormat: CalendarFormat.month,
              headerStyle: const HeaderStyle(formatButtonVisible: false),
              calendarBuilders: CalendarBuilders(
                markerBuilder: (ctx, day, events) {
                  if (events.isEmpty) return null;
                  return Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: events.take(3).map((e) => Container(
                      width: 6, height: 6,
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      decoration: BoxDecoration(color: (e as CalendarEvent).color, shape: BoxShape.circle),
                    )).toList(),
                  );
                },
              ),
              onDaySelected: (sel, foc) => setState(() { _selected = sel; _focused = foc; }),
            ),
            const Divider(height: 1),
            Expanded(child: _eventList(_selectedEvents, emptyMsg: 'No events on this day')),
          ],
          if (_view == 'week')
            Expanded(child: _eventList(_thisWeekEvents, emptyMsg: 'No events this week')),
          if (_view == 'day')
            Expanded(child: _eventList(_eventsFor(DateTime.now()), emptyMsg: 'No events today')),
        ],
      ),
      floatingActionButton: widget.isAdmin
          ? FloatingActionButton.extended(
              onPressed: _showAddEventDialog,
              icon: const Icon(Icons.add),
              label: const Text('Add event'),
            )
          : null,
    );
  }

  Widget _eventList(List<CalendarEvent> events, {required String emptyMsg}) {
    if (events.isEmpty) {
      return Center(child: Text(emptyMsg, style: const TextStyle(color: Colors.grey)));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: events.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (_, i) {
        final e = events[i];
        return Card(
          margin: EdgeInsets.zero,
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: e.color.withOpacity(0.2),
              child: Icon(_typeIcon(e.eventType), color: e.color, size: 20),
            ),
            title: Text(e.title),
            subtitle: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(DateFormat('d MMM yyyy').format(e.eventDate), style: const TextStyle(fontSize: 12)),
                if (e.description != null) Text(e.description!, style: const TextStyle(fontSize: 12)),
              ],
            ),
            trailing: widget.isAdmin
                ? IconButton(icon: const Icon(Icons.delete_outline, color: Colors.red, size: 20), onPressed: () => _deleteEvent(e))
                : Chip(label: Text(e.typeLabel, style: const TextStyle(fontSize: 11)), backgroundColor: e.color.withOpacity(0.2), side: BorderSide.none),
          ),
        );
      },
    );
  }

  IconData _typeIcon(String type) {
    switch (type) {
      case 'holiday': return Icons.beach_access;
      case 'deadline': return Icons.assignment_late_outlined;
      default: return Icons.event_outlined;
    }
  }

  Future<void> _deleteEvent(CalendarEvent e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete event?'),
        content: Text('Delete "${e.title}"?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(style: FilledButton.styleFrom(backgroundColor: Colors.red), onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) {
      await SupabaseService.deleteCalendarEvent(eventId: e.id, classId: widget.activeClass.id, title: e.title);
      _load();
    }
  }

  Future<void> _showAddEventDialog() async {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();
    DateTime date = _selected;
    String type = 'event';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: const Text('Add calendar event'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title *', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(controller: descCtrl, decoration: const InputDecoration(labelText: 'Description (optional)', border: OutlineInputBorder())),
                const SizedBox(height: 10),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Date'),
                  trailing: TextButton(
                    onPressed: () async {
                      final d = await showDatePicker(context: ctx, initialDate: date, firstDate: DateTime(DateTime.now().year - 1), lastDate: DateTime(DateTime.now().year + 2));
                      if (d != null) setS(() => date = d);
                    },
                    child: Text(DateFormat('d MMM yyyy').format(date)),
                  ),
                ),
                DropdownButtonFormField<String>(
                  value: type,
                  decoration: const InputDecoration(labelText: 'Type', border: OutlineInputBorder()),
                  items: const [
                    DropdownMenuItem(value: 'event', child: Text('Event')),
                    DropdownMenuItem(value: 'deadline', child: Text('Deadline')),
                    DropdownMenuItem(value: 'holiday', child: Text('Holiday')),
                  ],
                  onChanged: (v) => setS(() => type = v!),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () async {
                if (titleCtrl.text.trim().isEmpty) return;
                Navigator.pop(ctx);
                await SupabaseService.addCalendarEvent(
                  classId: widget.activeClass.id, title: titleCtrl.text.trim(),
                  description: descCtrl.text.trim().isEmpty ? null : descCtrl.text.trim(),
                  date: date, type: type,
                );
                _load();
              },
              child: const Text('Add'),
            ),
          ],
        ),
      ),
    );
  }
}
