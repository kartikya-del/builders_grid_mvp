-- sql/migrations.sql
-- Run this in Supabase SQL editor to create tables

-- tasks table
CREATE TABLE IF NOT EXISTS tasks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  title text NOT NULL,
  description text,
  due_date date,
  created_by uuid,
  created_at timestamptz DEFAULT now()
);

-- logs table
CREATE TABLE IF NOT EXISTS logs (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  user_id uuid,
  task_id uuid REFERENCES tasks(id) ON DELETE CASCADE,
  date timestamptz DEFAULT now(),
  image_url text,
  status text -- 'completed' or 'skipped'
);

-- Optional index for performance
CREATE INDEX IF NOT EXISTS idx_logs_date ON logs (date);
