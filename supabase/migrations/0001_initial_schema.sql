
-- ============================================================
-- CSS NEXT — Backend Foundation 0.1
-- Migration: 0001_initial_schema.sql
-- Environment: Fictional demonstration data only
-- ============================================================

begin;

-- ------------------------------------------------------------
-- 1. Updated timestamp helper
-- ------------------------------------------------------------

create or replace function public.set_updated_at()
returns trigger
language plpgsql
as $$
begin
  new.updated_at = now();
  return new;
end;
$$;

-- ------------------------------------------------------------
-- 2. Profiles
-- One application profile per authenticated Supabase user.
-- ------------------------------------------------------------

create table public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null,
  account_type text not null
    check (account_type in ('staff', 'client')),
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger profiles_set_updated_at
before update on public.profiles
for each row execute function public.set_updated_at();

-- ------------------------------------------------------------
-- 3. Staff role assignments
-- Roles are granted through trusted administrative processes.
-- ------------------------------------------------------------

create table public.staff_role_assignments (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references public.profiles(id) on delete restrict,
  role text not null check (
    role in (
      'officer',
      'supervisor',
      'resource_coordinator',
      'agency_admin'
    )
  ),
  division_id text,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (user_id, role, division_id)
);

create index staff_role_assignments_user_idx
on public.staff_role_assignments(user_id);

-- ------------------------------------------------------------
-- 4. Clients
-- Fictional client records only.
-- ------------------------------------------------------------

create table public.clients (
  id uuid primary key default gen_random_uuid(),
  display_name text not null,
  demo_reference text not null unique,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create trigger clients_set_updated_at
before update on public.clients
for each row execute function public.set_updated_at();

-- ------------------------------------------------------------
-- 5. Client account links
-- Connects an authenticated account to its client record.
-- ------------------------------------------------------------

create table public.client_user_links (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.clients(id) on delete restrict,
  user_id uuid not null references public.profiles(id) on delete restrict,
  is_active boolean not null default true,
  created_at timestamptz not null default now(),
  unique (client_id, user_id),
  unique (user_id)
);

create index client_user_links_client_idx
on public.client_user_links(client_id);

-- ------------------------------------------------------------
-- 6. Staff-to-client assignments
-- ------------------------------------------------------------

create table public.staff_client_assignments (
  id uuid primary key default gen_random_uuid(),
  staff_user_id uuid not null references public.profiles(id) on delete restrict,
  client_id uuid not null references public.clients(id) on delete restrict,
  assignment_type text not null default 'primary',
  assigned_at timestamptz not null default now(),
  ended_at timestamptz,
  is_active boolean not null default true,
  check (ended_at is null or ended_at >= assigned_at)
);

create index staff_client_assignments_staff_idx
on public.staff_client_assignments(staff_user_id);

create index staff_client_assignments_client_idx
on public.staff_client_assignments(client_id);

create index staff_client_assignments_active_idx
on public.staff_client_assignments(staff_user_id, client_id)
where is_active = true and ended_at is null;

-- ------------------------------------------------------------
-- 7. Appointments
-- ------------------------------------------------------------

create table public.appointments (
  id uuid primary key default gen_random_uuid(),
  client_id uuid not null references public.clients(id) on delete restrict,
  created_by uuid not null references public.profiles(id) on delete restrict,
  appointment_type text not null check (
    appointment_type in (
      'office_visit',
      'drug_test',
      'court_date',
      'home_contact',
      'other'
    )
  ),
  starts_at timestamptz not null,
  ends_at timestamptz,
  location_label text,
  instructions text,
  status text not null default 'scheduled' check (
    status in (
      'scheduled',
      'acknowledged',
      'change_requested',
      'cancelled',
      'completed'
    )
  ),
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  check (ends_at is null or ends_at >= starts_at)
);

create index appointments_client_start_idx
on public.appointments(client_id, starts_at);

create index appointments_created_by_idx
on public.appointments(created_by);

create index appointments_status_idx
on public.appointments(status);

create trigger appointments_set_updated_at
before update on public.appointments
for each row execute function public.set_updated_at();

-- ------------------------------------------------------------
-- 8. Appointment acknowledgments
-- ------------------------------------------------------------

create table public.appointment_acknowledgments (
  id uuid primary key default gen_random_uuid(),
  appointment_id uuid not null references public.appointments(id) on delete restrict,
  client_user_id uuid not null references public.profiles(id) on delete restrict,
  acknowledged_at timestamptz not null default now(),
  unique (appointment_id, client_user_id)
);

create index appointment_acknowledgments_client_idx
on public.appointment_acknowledgments(client_user_id);

-- ------------------------------------------------------------
-- 9. Appointment audit events
-- Application users must not edit or delete historical events.
-- Access controls will be defined in the next migration.
-- ------------------------------------------------------------

create table public.appointment_events (
  id uuid primary key default gen_random_uuid(),
  appointment_id uuid not null references public.appointments(id) on delete restrict,
  actor_user_id uuid references public.profiles(id) on delete set null,
  event_type text not null check (
    event_type in (
      'appointment_created',
      'appointment_acknowledged',
      'change_requested',
      'appointment_cancelled',
      'appointment_completed'
    )
  ),
  event_payload jsonb not null default '{}'::jsonb,
  created_at timestamptz not null default now()
);

create index appointment_events_appointment_idx
on public.appointment_events(appointment_id, created_at);

-- ------------------------------------------------------------
-- 10. Automatically record appointment creation
-- ------------------------------------------------------------

create or replace function public.record_appointment_created()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.appointment_events (
    appointment_id,
    actor_user_id,
    event_type,
    event_payload
  )
  values (
    new.id,
    new.created_by,
    'appointment_created',
    jsonb_build_object(
      'appointment_type', new.appointment_type,
      'starts_at', new.starts_at
    )
  );

  return new;
end;
$$;

create trigger appointments_record_created
after insert on public.appointments
for each row execute function public.record_appointment_created();

-- ------------------------------------------------------------
-- 11. Enable Row Level Security on every application table.
-- Detailed policies and grants are added in migration 0002.
-- ------------------------------------------------------------

alter table public.profiles enable row level security;
alter table public.staff_role_assignments enable row level security;
alter table public.clients enable row level security;
alter table public.client_user_links enable row level security;
alter table public.staff_client_assignments enable row level security;
alter table public.appointments enable row level security;
alter table public.appointment_acknowledgments enable row level security;
alter table public.appointment_events enable row level security;

commit;

-- ============================================================
-- END MIGRATION 0001
-- ============================================================
