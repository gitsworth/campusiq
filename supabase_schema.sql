-- ============================================================
-- CampusIQ — Full Database Schema
-- Paste this entire file into Supabase SQL Editor and click RUN
-- ============================================================

-- PROFILES (stores role: admin or student)
CREATE TABLE IF NOT EXISTS profiles (
  id         UUID PRIMARY KEY REFERENCES auth.users(id) ON DELETE CASCADE,
  full_name  TEXT,
  role       TEXT NOT NULL CHECK (role IN ('admin','student')),
  created_at TIMESTAMPTZ DEFAULT NOW()
);

-- CLASSES (created by admin)
CREATE TABLE IF NOT EXISTS classes (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name        TEXT NOT NULL,
  code        TEXT NOT NULL UNIQUE,   -- 6-char join code e.g. XK9P2M
  admin_id    UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  created_at  TIMESTAMPTZ DEFAULT NOW()
);

-- CLASS MEMBERS (students who joined a class)
CREATE TABLE IF NOT EXISTS class_members (
  id         UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  class_id   UUID NOT NULL REFERENCES classes(id) ON DELETE CASCADE,
  student_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  joined_at  TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(class_id, student_id)
);

-- TIME SLOTS (columns in the weekly timetable)
CREATE TABLE IF NOT EXISTS time_slots (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  class_id    UUID NOT NULL REFERENCES classes(id) ON DELETE CASCADE,
  start_time  TIME NOT NULL,
  end_time    TIME NOT NULL,
  label       TEXT,            -- e.g. "Snacks", "Lunch"
  is_break    BOOLEAN DEFAULT FALSE,
  slot_order  INTEGER NOT NULL,
  created_at  TIMESTAMPTZ DEFAULT NOW()
);

-- TIMETABLE ENTRIES (one cell in the weekly grid)
CREATE TABLE IF NOT EXISTS timetable_entries (
  id            UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  class_id      UUID NOT NULL REFERENCES classes(id) ON DELETE CASCADE,
  day_of_week   TEXT NOT NULL CHECK (day_of_week IN (
                  'Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday')),
  time_slot_id  UUID NOT NULL REFERENCES time_slots(id) ON DELETE CASCADE,
  subject_code  TEXT NOT NULL,
  subject_name  TEXT NOT NULL,
  faculty_name  TEXT,
  room          TEXT,
  color_hex     TEXT DEFAULT '#C8E6FA',
  created_at    TIMESTAMPTZ DEFAULT NOW(),
  UNIQUE(class_id, day_of_week, time_slot_id)
);

-- CALENDAR EVENTS (holidays, deadlines, events on yearly calendar)
CREATE TABLE IF NOT EXISTS calendar_events (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  class_id    UUID NOT NULL REFERENCES classes(id) ON DELETE CASCADE,
  title       TEXT NOT NULL,
  description TEXT,
  event_date  DATE NOT NULL,
  event_type  TEXT NOT NULL CHECK (event_type IN ('holiday','deadline','event')),
  created_by  UUID REFERENCES auth.users(id),
  created_at  TIMESTAMPTZ DEFAULT NOW()
);

-- ANNOUNCEMENTS (admin posts + auto-generated)
CREATE TABLE IF NOT EXISTS announcements (
  id          UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  class_id    UUID NOT NULL REFERENCES classes(id) ON DELETE CASCADE,
  title       TEXT NOT NULL,
  body        TEXT,
  created_by  UUID REFERENCES auth.users(id),
  created_at  TIMESTAMPTZ DEFAULT NOW()
);

-- NOTES (files uploaded by admin)
CREATE TABLE IF NOT EXISTS notes (
  id           UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  class_id     UUID NOT NULL REFERENCES classes(id) ON DELETE CASCADE,
  title        TEXT NOT NULL,
  file_path    TEXT NOT NULL,   -- path in Supabase Storage
  file_size    BIGINT,          -- bytes
  uploaded_by  UUID REFERENCES auth.users(id),
  created_at   TIMESTAMPTZ DEFAULT NOW()
);

-- ── ROW LEVEL SECURITY ──────────────────────────────────────

ALTER TABLE profiles         ENABLE ROW LEVEL SECURITY;
ALTER TABLE classes          ENABLE ROW LEVEL SECURITY;
ALTER TABLE class_members    ENABLE ROW LEVEL SECURITY;
ALTER TABLE time_slots       ENABLE ROW LEVEL SECURITY;
ALTER TABLE timetable_entries ENABLE ROW LEVEL SECURITY;
ALTER TABLE calendar_events  ENABLE ROW LEVEL SECURITY;
ALTER TABLE announcements    ENABLE ROW LEVEL SECURITY;
ALTER TABLE notes            ENABLE ROW LEVEL SECURITY;

-- Profiles: users can read/write their own
CREATE POLICY "Users manage own profile"
  ON profiles FOR ALL USING (auth.uid() = id);

-- Classes: admins manage their own; members can read
CREATE POLICY "Admin manages own classes"
  ON classes FOR ALL USING (auth.uid() = admin_id);
CREATE POLICY "Members can read classes"
  ON classes FOR SELECT USING (
    EXISTS (SELECT 1 FROM class_members WHERE class_id = classes.id AND student_id = auth.uid())
  );

-- Class members: admin of class can read/delete; student manages own row
CREATE POLICY "Admin reads class members"
  ON class_members FOR SELECT USING (
    EXISTS (SELECT 1 FROM classes WHERE id = class_members.class_id AND admin_id = auth.uid())
  );
CREATE POLICY "Student joins class"
  ON class_members FOR INSERT WITH CHECK (auth.uid() = student_id);
CREATE POLICY "Student reads own memberships"
  ON class_members FOR SELECT USING (auth.uid() = student_id);
CREATE POLICY "Admin removes members"
  ON class_members FOR DELETE USING (
    EXISTS (SELECT 1 FROM classes WHERE id = class_members.class_id AND admin_id = auth.uid())
  );
CREATE POLICY "Student leaves class"
  ON class_members FOR DELETE USING (auth.uid() = student_id);

-- Time slots, timetable, calendar, announcements, notes:
-- admin of class writes; members read
CREATE POLICY "Class access time_slots"
  ON time_slots FOR SELECT USING (
    EXISTS (SELECT 1 FROM classes WHERE id = time_slots.class_id AND admin_id = auth.uid())
    OR EXISTS (SELECT 1 FROM class_members WHERE class_id = time_slots.class_id AND student_id = auth.uid())
  );
CREATE POLICY "Admin writes time_slots"
  ON time_slots FOR ALL USING (
    EXISTS (SELECT 1 FROM classes WHERE id = time_slots.class_id AND admin_id = auth.uid())
  );

CREATE POLICY "Class access timetable"
  ON timetable_entries FOR SELECT USING (
    EXISTS (SELECT 1 FROM classes WHERE id = timetable_entries.class_id AND admin_id = auth.uid())
    OR EXISTS (SELECT 1 FROM class_members WHERE class_id = timetable_entries.class_id AND student_id = auth.uid())
  );
CREATE POLICY "Admin writes timetable"
  ON timetable_entries FOR ALL USING (
    EXISTS (SELECT 1 FROM classes WHERE id = timetable_entries.class_id AND admin_id = auth.uid())
  );

CREATE POLICY "Class access calendar"
  ON calendar_events FOR SELECT USING (
    EXISTS (SELECT 1 FROM classes WHERE id = calendar_events.class_id AND admin_id = auth.uid())
    OR EXISTS (SELECT 1 FROM class_members WHERE class_id = calendar_events.class_id AND student_id = auth.uid())
  );
CREATE POLICY "Admin writes calendar"
  ON calendar_events FOR ALL USING (
    EXISTS (SELECT 1 FROM classes WHERE id = calendar_events.class_id AND admin_id = auth.uid())
  );

CREATE POLICY "Class access announcements"
  ON announcements FOR SELECT USING (
    EXISTS (SELECT 1 FROM classes WHERE id = announcements.class_id AND admin_id = auth.uid())
    OR EXISTS (SELECT 1 FROM class_members WHERE class_id = announcements.class_id AND student_id = auth.uid())
  );
CREATE POLICY "Admin writes announcements"
  ON announcements FOR ALL USING (
    EXISTS (SELECT 1 FROM classes WHERE id = announcements.class_id AND admin_id = auth.uid())
  );

CREATE POLICY "Class access notes"
  ON notes FOR SELECT USING (
    EXISTS (SELECT 1 FROM classes WHERE id = notes.class_id AND admin_id = auth.uid())
    OR EXISTS (SELECT 1 FROM class_members WHERE class_id = notes.class_id AND student_id = auth.uid())
  );
CREATE POLICY "Admin writes notes"
  ON notes FOR ALL USING (
    EXISTS (SELECT 1 FROM classes WHERE id = notes.class_id AND admin_id = auth.uid())
  );

-- ── STORAGE BUCKET ──────────────────────────────────────────
-- Run this separately in Supabase Storage section,
-- OR paste below if your plan supports it via SQL:

INSERT INTO storage.buckets (id, name, public)
VALUES ('notes', 'notes', false)
ON CONFLICT DO NOTHING;

CREATE POLICY "Authenticated users can upload notes"
  ON storage.objects FOR INSERT
  WITH CHECK (bucket_id = 'notes' AND auth.role() = 'authenticated');

CREATE POLICY "Authenticated users can read notes"
  ON storage.objects FOR SELECT
  USING (bucket_id = 'notes' AND auth.role() = 'authenticated');

CREATE POLICY "Authenticated users can delete notes"
  ON storage.objects FOR DELETE
  USING (bucket_id = 'notes' AND auth.role() = 'authenticated');
