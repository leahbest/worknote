-- =========================================================
-- 업무노트 — Supabase 스키마
-- Supabase 대시보드 > SQL Editor 에 전체를 붙여넣고 [Run] 하세요.
-- 여러 번 실행해도 안전합니다.
-- =========================================================

-- ---------- 달력 할 일 ----------
create table if not exists public.todos (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  date        date not null,
  text        text not null,
  done        boolean not null default false,
  emoji       text not null default '',          -- 중요도 이모지 (🔥 ⭐ 📌 ...)
  memo        text not null default '',          -- 4단계: 할 일 메모
  created_at  timestamptz not null default now()
);
create index if not exists todos_user_date_idx on public.todos (user_id, date);

-- ---------- 날짜별 체크리스트 (달력 하단) ----------
create table if not exists public.checklists (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  date        date not null,
  text        text not null,
  done        boolean not null default false,
  created_at  timestamptz not null default now()
);
create index if not exists checklists_user_date_idx on public.checklists (user_id, date);

-- ---------- 사용자 섹션 ----------
create table if not exists public.sections (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  name        text not null,
  emoji       text not null default '📁',
  position    integer not null default 0,
  created_at  timestamptz not null default now()
);
create index if not exists sections_user_idx on public.sections (user_id);

-- 체크리스트 완료 시각 (게시판의 '완료일' 표시용)
alter table public.checklists add column if not exists done_at timestamptz;

-- ---------- 아침 루틴 항목 ----------
create table if not exists public.routines (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  text        text not null,
  position    integer not null default 0,
  created_at  timestamptz not null default now()
);
create index if not exists routines_user_idx on public.routines (user_id);

-- ---------- 아침 루틴 날짜별 완료 기록 (매일 초기화, 기록은 남음) ----------
create table if not exists public.routine_logs (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  routine_id  uuid not null references public.routines (id) on delete cascade,
  date        date not null,
  created_at  timestamptz not null default now(),
  unique (routine_id, date)
);
create index if not exists routine_logs_user_date_idx on public.routine_logs (user_id, date);

-- ---------- 보안: 로그인한 본인 데이터만 읽고 쓸 수 있음 (RLS) ----------
alter table public.todos        enable row level security;
alter table public.checklists   enable row level security;
alter table public.sections     enable row level security;
alter table public.routines     enable row level security;
alter table public.routine_logs enable row level security;

drop policy if exists "own todos"        on public.todos;
drop policy if exists "own checklists"   on public.checklists;
drop policy if exists "own sections"     on public.sections;
drop policy if exists "own routines"     on public.routines;
drop policy if exists "own routine_logs" on public.routine_logs;

create policy "own todos" on public.todos for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "own checklists" on public.checklists for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "own sections" on public.sections for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "own routines" on public.routines for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "own routine_logs" on public.routine_logs for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- 로그인 사용자만 API 로 접근 (비로그인 anon 은 접근 불가)
revoke all on public.todos, public.checklists, public.sections, public.routines, public.routine_logs from anon;
grant select, insert, update, delete
  on public.todos, public.checklists, public.sections, public.routines, public.routine_logs
  to authenticated;
