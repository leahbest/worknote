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
-- 항목별 색 (달력에서 색 막대로 표시). '' = 색 없음
alter table public.todos add column if not exists color text not null default '';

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
-- 체크리스트 순서 (꾹 눌러 끌어서 바꾸기)
alter table public.checklists add column if not exists position integer not null default 0;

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

-- ---------- 고정업무 (반복 업무) ----------
create table if not exists public.recurring (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  text        text not null,
  emoji       text not null default '',
  rule        text not null default 'weekly',        -- daily(매일) | weekdays(평일) | weekly(매주) | monthly(매월)
  weekdays    integer[] not null default '{}',       -- 매주: 0(일)~6(토)
  month_day   integer not null default 1,            -- 매월: 1~31, 0 = 말일
  holiday     text not null default 'skip',          -- 주말·공휴일이면: keep(그대로) | skip(건너뜀) | before(앞 근무일) | after(다음 근무일)
  start_date  date not null default current_date,
  active      boolean not null default true,
  position    integer not null default 0,
  created_at  timestamptz not null default now()
);
create index if not exists recurring_user_idx on public.recurring (user_id);
-- 매월 기간 반복 (예: 매월 1일~5일). 비우면(null) 하루짜리, 0 = 말일
alter table public.recurring add column if not exists month_day_end integer;
alter table public.recurring add column if not exists color text not null default '';

-- ---------- 고정업무 날짜별 완료 기록 ----------
create table if not exists public.recurring_logs (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null default auth.uid() references auth.users (id) on delete cascade,
  recurring_id  uuid not null references public.recurring (id) on delete cascade,
  date          date not null,
  created_at    timestamptz not null default now(),
  unique (recurring_id, date)
);
create index if not exists recurring_logs_user_date_idx on public.recurring_logs (user_id, date);

-- ---------- 내 섹션의 메모 페이지 (블록 편집기 내용 = JSON) ----------
create table if not exists public.pages (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  section_id  uuid not null references public.sections (id) on delete cascade,
  title       text not null default '',
  content     jsonb not null default '{}'::jsonb,
  position    integer not null default 0,
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create index if not exists pages_user_section_idx on public.pages (user_id, section_id);

-- ---------- 일정 (달력에 색깔 막대 / 칸 강조로 표시) ----------
create table if not exists public.events (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  title       text not null,
  start_date  date not null,
  end_date    date not null,
  time        text not null default '',              -- 예: '14:00' (비우면 종일)
  color       text not null default 'blue',          -- red | orange | yellow | green | blue | purple | gray
  highlight   boolean not null default false,        -- 칸 전체 강조
  memo        text not null default '',
  created_at  timestamptz not null default now(),
  check (end_date >= start_date)
);
create index if not exists events_user_range_idx on public.events (user_id, start_date, end_date);

-- ---------- 날짜 칸 색상 (달력에서 날짜마다 원하는 색) ----------
create table if not exists public.day_colors (
  id          uuid primary key default gen_random_uuid(),
  user_id     uuid not null default auth.uid() references auth.users (id) on delete cascade,
  date        date not null,
  color       text not null,                          -- red | orange | yellow | green | blue | purple | gray
  created_at  timestamptz not null default now(),
  unique (user_id, date)
);

-- ---------- 보안: 로그인한 본인 데이터만 읽고 쓸 수 있음 (RLS) ----------
alter table public.todos        enable row level security;
alter table public.checklists   enable row level security;
alter table public.sections     enable row level security;
alter table public.routines     enable row level security;
alter table public.routine_logs enable row level security;
alter table public.recurring      enable row level security;
alter table public.recurring_logs enable row level security;
alter table public.pages          enable row level security;
alter table public.events         enable row level security;
alter table public.day_colors     enable row level security;

drop policy if exists "own todos"        on public.todos;
drop policy if exists "own checklists"   on public.checklists;
drop policy if exists "own sections"     on public.sections;
drop policy if exists "own routines"     on public.routines;
drop policy if exists "own routine_logs" on public.routine_logs;
drop policy if exists "own recurring"      on public.recurring;
drop policy if exists "own recurring_logs" on public.recurring_logs;
drop policy if exists "own pages"          on public.pages;
drop policy if exists "own events"         on public.events;
drop policy if exists "own day_colors"     on public.day_colors;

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
create policy "own recurring" on public.recurring for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "own recurring_logs" on public.recurring_logs for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "own pages" on public.pages for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "own events" on public.events for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));
create policy "own day_colors" on public.day_colors for all to authenticated
  using (user_id = (select auth.uid())) with check (user_id = (select auth.uid()));

-- 로그인 사용자만 API 로 접근 (비로그인 anon 은 접근 불가)
revoke all on public.todos, public.checklists, public.sections, public.routines, public.routine_logs,
  public.recurring, public.recurring_logs, public.pages, public.events, public.day_colors from anon;
grant select, insert, update, delete
  on public.todos, public.checklists, public.sections, public.routines, public.routine_logs,
     public.recurring, public.recurring_logs, public.pages, public.events, public.day_colors
  to authenticated;

-- =========================================================
-- 메모에 넣는 이미지·파일 저장소 (비공개, 50MB까지)
-- 파일은 "내 사용자 ID/파일" 경로에 저장되고, 본인만 읽고 쓸 수 있습니다.
-- =========================================================
insert into storage.buckets (id, name, public, file_size_limit)
values ('attachments', 'attachments', false, 52428800)
on conflict (id) do nothing;

drop policy if exists "worknote own files read"   on storage.objects;
drop policy if exists "worknote own files write"  on storage.objects;
drop policy if exists "worknote own files update" on storage.objects;
drop policy if exists "worknote own files delete" on storage.objects;

create policy "worknote own files read" on storage.objects for select to authenticated
  using (bucket_id = 'attachments' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "worknote own files write" on storage.objects for insert to authenticated
  with check (bucket_id = 'attachments' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "worknote own files update" on storage.objects for update to authenticated
  using (bucket_id = 'attachments' and (storage.foldername(name))[1] = (select auth.uid())::text);
create policy "worknote own files delete" on storage.objects for delete to authenticated
  using (bucket_id = 'attachments' and (storage.foldername(name))[1] = (select auth.uid())::text);
