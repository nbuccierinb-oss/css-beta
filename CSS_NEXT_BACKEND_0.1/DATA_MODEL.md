# CSS NEXT — Data Model 0.1

**Project:** CSS NEXT
**Environment:** Development only
**Database:** Supabase PostgreSQL
**Branch:** css-next
**Data classification:** Fictional demonstration data only

## 1. Purpose

This document defines the proposed database structure for the first CSS NEXT backend milestone.

The initial goal is to support one secure workflow:

1. An assigned officer creates an appointment.
2. The client views the appointment.
3. The client acknowledges the appointment.
4. The officer sees the acknowledgment and timestamp.
5. The system records the activity in an audit history.

This document describes the intended structure. It does not mean these tables have been created.

## 2. Core Tables

### profiles

Stores application profile information linked to Supabase authentication.

Proposed fields:
- id — references Supabase auth.users
- display_name
- account_type
- is_active
- created_at
- updated_at

Supabase Auth manages login credentials. Passwords must not be stored in this table.

### staff_role_assignments

Stores authorized staff roles.

Proposed fields:
- id
- user_id
- role
- division_id
- is_active
- created_at

Initial roles:
- officer
- supervisor
- resource_coordinator
- agency_admin

Role assignments must be controlled by trusted administrative processes.

### clients

Stores the client profile used by CSS.

Proposed fields:
- id
- display_name
- demo_reference
- is_active
- created_at
- updated_at

Only fictional records are permitted in this development environment.

### client_user_links

Connects an authenticated client account to its client profile.

Proposed fields:
- id
- client_id
- user_id
- is_active
- created_at

A client account must only be linked to its own client record.

### staff_client_assignments

Defines which staff members are assigned to which clients.

Proposed fields:
- id
- staff_user_id
- client_id
- assignment_type
- assigned_at
- ended_at
- is_active

An officer must only access clients within their authorized assignment.

### appointments

Stores appointments created by authorized staff.

Proposed fields:
- id
- client_id
- created_by
- appointment_type
- starts_at
- ends_at
- location_label
- instructions
- status
- created_at
- updated_at

Initial appointment types:
- office_visit
- drug_test
- court_date
- home_contact
- other

Initial statuses:
- scheduled
- acknowledged
- change_requested
- cancelled
- completed

Appointment times must be stored consistently using timezone-aware timestamps.

### appointment_acknowledgments

Records a client's acknowledgment of an appointment.

Proposed fields:
- id
- appointment_id
- client_user_id
- acknowledged_at

A client may acknowledge only an appointment belonging to their linked client profile.

### appointment_events

Maintains an append-only history of appointment activity.

Proposed fields:
- id
- appointment_id
- actor_user_id
- event_type
- event_payload
- created_at

Initial event types:
- appointment_created
- appointment_acknowledged
- change_requested
- appointment_cancelled
- appointment_completed

Application users must not be able to alter or delete historical audit events.

## 3. Relationships

- One authenticated user has one application profile.
- One client may have one or more historical staff assignments.
- One staff member may be assigned to multiple clients.
- One client may have multiple appointments.
- One appointment may have acknowledgment records.
- One appointment may have multiple historical events.
- Client authentication is connected through client_user_links.
- Staff role assignments are maintained separately from client-editable profile information.

## 4. Security Requirements

Row Level Security (RLS) must be enabled on every exposed application table.

Clients:
- May view only their linked client profile.
- May view only their own appointments.
- May acknowledge only their own appointments.
- May not create, edit, reschedule, or cancel appointments.

Officers:
- May view and manage appointments for actively assigned clients.
- May not access unassigned client records.

Supervisors, resource coordinators, and agency administrators:
- Expanded permissions require separately designed and tested policies.
- No broad access is assumed in this initial milestone.

Additional requirements:
- Staff roles and assignments cannot be self-selected by clients.
- Audit history must be protected against unauthorized modification.
- Database permissions must enforce security independently of application screens.
- Secret and service-role keys must never be exposed in browser code.

## 5. Development Boundaries

This milestone uses fictional demonstration accounts and records only.

Not included:
- Real probation or court records.
- County production authentication.
- County system integrations.
- Email, SMS, or push notifications.
- GPS or SAFEZONE functionality.
- Production retention or legal-hold configuration.

Any future use of actual agency information requires formal agency approval, security review, and approved hosting.

## 6. Milestone 0.1 Completion Criteria

The data model is ready for implementation when:

- Relationships are documented.
- Database tables and constraints are designed.
- RLS policies are implemented and tested.
- Assigned and unassigned staff access is verified.
- Client access is isolated to the correct account.
- Appointment creation and acknowledgment work end to end.
- Audit events record the required activity.

**Status:** Proposed — not yet implemented.
