-- Queries owned by the member plugin. Tenant-scoped queries always take an
-- explicit tenant_id so event handlers using PlatformDB (BYPASSRLS) can never
-- guess a tenant, and request handlers double-gate with RLS.
-- Global member_user / member_* queries are only used for exact lookups, after
-- a tenant relationship has been resolved, or from Platform-gated account
-- routes (the platform console's member management). Tenant-facing lists
-- always go through member_tenant_member with an explicit tenant_id.
--
-- Cross-core-table access (sys_social_user / sys_social_provider / sys_tenant)
-- is deliberately NOT part of this file: those queries live in the host's
-- public persistence helpers (store.SocialIdentity*, store.TenantBriefs) so
-- this package only ever generates models for member_* tables.

-- name: GetMemberUserByID :one
SELECT * FROM member_user WHERE id = $1 AND deleted_at IS NULL;

-- name: GetMemberUserByMobile :one
-- mobile <> '' lets the planner use the partial unique index
-- uk_member_user_mobile (mobile WHERE mobile <> '' AND deleted_at IS NULL).
SELECT * FROM member_user WHERE mobile = $1 AND mobile <> '' AND deleted_at IS NULL;

-- name: GetMemberUserByEmail :one
-- Case-insensitive lookup backing the partial unique index uk_member_user_email
-- (lower(email) WHERE email <> '' AND deleted_at IS NULL).
SELECT * FROM member_user
WHERE lower(email) = lower($1) AND email <> '' AND deleted_at IS NULL;

-- name: CreateMemberUser :one
INSERT INTO member_user (mobile, nickname, avatar_file_id)
VALUES ($1, $2, $3)
RETURNING id;

-- name: UpdateMemberUserMobile :execrows
UPDATE member_user SET mobile = $1, updated_at = NOW(), updated_by = $2
WHERE id = $3 AND deleted_at IS NULL;

-- name: UpdateMemberUserGlobal :execrows
UPDATE member_user SET enabled = $1, nickname = $2, avatar_file_id = $3,
  updated_at = NOW(), updated_by = $4
WHERE id = $5 AND deleted_at IS NULL;

-- name: UpdateMemberUserLastLogin :exec
UPDATE member_user SET last_login_at = NOW() WHERE id = $1;

-- name: SoftDeleteMemberUser :execrows
UPDATE member_user SET deleted_at = NOW(), enabled = FALSE, updated_at = NOW(), updated_by = $2
WHERE id = $1 AND deleted_at IS NULL;

-- name: GetMemberTenantLink :one
SELECT * FROM member_tenant_member
WHERE tenant_id = $1 AND member_user_id = $2;

-- name: GetMemberTenantLinkForUpdate :one
SELECT * FROM member_tenant_member
WHERE tenant_id = $1 AND member_user_id = $2 AND deleted_at IS NULL
FOR UPDATE;

-- name: InsertMemberTenantLink :execrows
-- ON CONFLICT keeps a concurrent join race from aborting the request
-- transaction; 0 rows means the pair already exists (ErrDuplicate).
INSERT INTO member_tenant_member
  (tenant_id, member_user_id, level_id, source, joined_at, remark, created_by, updated_by)
VALUES ($1, $2, $3, $4, NOW(), $5, $6, $6)
ON CONFLICT (tenant_id, member_user_id) DO NOTHING;

-- name: ReviveMemberTenantLink :execrows
UPDATE member_tenant_member SET deleted_at = NULL, enabled = TRUE, level_id = $3,
  source = $4, joined_at = NOW(), updated_at = NOW(), updated_by = $5
WHERE tenant_id = $1 AND member_user_id = $2 AND deleted_at IS NOT NULL;

-- name: UpdateMemberTenantLink :execrows
UPDATE member_tenant_member SET level_id = $3, remark = $4,
  updated_at = NOW(), updated_by = $5
WHERE tenant_id = $1 AND member_user_id = $2 AND deleted_at IS NULL;

-- name: SetMemberTenantEnabled :execrows
UPDATE member_tenant_member SET enabled = $3, updated_at = NOW(), updated_by = $4
WHERE tenant_id = $1 AND member_user_id = $2 AND deleted_at IS NULL;

-- name: SoftDeleteMemberTenantLink :execrows
UPDATE member_tenant_member SET deleted_at = NOW(), updated_at = NOW(), updated_by = $3
WHERE tenant_id = $1 AND member_user_id = $2 AND deleted_at IS NULL;

-- name: UpdateMemberBalances :exec
UPDATE member_tenant_member SET points = $3, growth = $4, level_id = $5,
  last_active_at = NOW(), updated_at = NOW()
WHERE tenant_id = $1 AND member_user_id = $2;

-- name: ListMemberTenantLinks :many
SELECT m.tenant_id, m.member_user_id, m.level_id, m.growth, m.points, m.source,
  m.enabled, m.joined_at, m.last_active_at, m.remark, m.created_at,
  u.nickname, u.mobile, u.email, u.avatar_file_id, u.enabled AS user_enabled, u.registered_at,
  COALESCE(l.name, '') AS level_name, COALESCE(l.code, '') AS level_code,
  COALESCE(l.discount_rate, '100.00') AS discount_rate,
  COALESCE(l.points_rate, '1.00') AS points_rate,
  m.source_channel
FROM member_tenant_member m
JOIN member_user u ON u.id = m.member_user_id AND u.deleted_at IS NULL
LEFT JOIN member_level l ON l.id = m.level_id AND l.tenant_id = m.tenant_id
WHERE m.tenant_id = $1 AND m.deleted_at IS NULL
  AND (sqlc.narg('keyword_pattern')::text IS NULL
       OR u.nickname LIKE sqlc.narg('keyword_pattern')
       OR u.mobile LIKE sqlc.narg('keyword_pattern')
       OR (sqlc.narg('member_id')::bigint IS NOT NULL AND m.member_user_id = sqlc.narg('member_id')))
  AND (sqlc.narg('level_id')::bigint IS NULL OR m.level_id = sqlc.narg('level_id'))
  AND (sqlc.narg('enabled')::boolean IS NULL OR m.enabled = sqlc.narg('enabled'))
  AND (sqlc.narg('source')::text IS NULL OR m.source = sqlc.narg('source'))
  AND (sqlc.narg('source_channel')::text IS NULL OR m.source_channel = sqlc.narg('source_channel'))
  AND (sqlc.narg('unbound_mobile')::boolean IS NULL
       OR (u.mobile = '') = sqlc.narg('unbound_mobile'))
  AND (sqlc.narg('joined_from')::timestamptz IS NULL OR m.joined_at >= sqlc.narg('joined_from'))
  AND (sqlc.narg('joined_to')::timestamptz IS NULL OR m.joined_at <= sqlc.narg('joined_to'))
ORDER BY m.joined_at DESC, m.member_user_id DESC
LIMIT $2 OFFSET $3;

-- name: CountMemberTenantLinks :one
SELECT COUNT(*) FROM member_tenant_member m
JOIN member_user u ON u.id = m.member_user_id AND u.deleted_at IS NULL
WHERE m.tenant_id = $1 AND m.deleted_at IS NULL
  AND (sqlc.narg('keyword_pattern')::text IS NULL
       OR u.nickname LIKE sqlc.narg('keyword_pattern')
       OR u.mobile LIKE sqlc.narg('keyword_pattern')
       OR (sqlc.narg('member_id')::bigint IS NOT NULL AND m.member_user_id = sqlc.narg('member_id')))
  AND (sqlc.narg('level_id')::bigint IS NULL OR m.level_id = sqlc.narg('level_id'))
  AND (sqlc.narg('enabled')::boolean IS NULL OR m.enabled = sqlc.narg('enabled'))
  AND (sqlc.narg('source')::text IS NULL OR m.source = sqlc.narg('source'))
  AND (sqlc.narg('source_channel')::text IS NULL OR m.source_channel = sqlc.narg('source_channel'))
  AND (sqlc.narg('unbound_mobile')::boolean IS NULL
       OR (u.mobile = '') = sqlc.narg('unbound_mobile'))
  AND (sqlc.narg('joined_from')::timestamptz IS NULL OR m.joined_at >= sqlc.narg('joined_from'))
  AND (sqlc.narg('joined_to')::timestamptz IS NULL OR m.joined_at <= sqlc.narg('joined_to'));

-- name: GetMemberDetail :one
SELECT m.tenant_id, m.member_user_id, m.level_id, m.growth, m.points, m.source,
  m.enabled, m.joined_at, m.last_active_at, m.remark, m.created_at,
  u.nickname, u.mobile, u.email, u.avatar_file_id, u.enabled AS user_enabled, u.registered_at,
  COALESCE(l.name, '') AS level_name, COALESCE(l.code, '') AS level_code,
  COALESCE(l.discount_rate, '100.00') AS discount_rate,
  COALESCE(l.points_rate, '1.00') AS points_rate,
  m.source_channel
FROM member_tenant_member m
JOIN member_user u ON u.id = m.member_user_id AND u.deleted_at IS NULL
LEFT JOIN member_level l ON l.id = m.level_id AND l.tenant_id = m.tenant_id
WHERE m.tenant_id = $1 AND m.member_user_id = $2 AND m.deleted_at IS NULL;

-- name: ListMemberLevels :many
SELECT * FROM member_level WHERE tenant_id = $1 AND deleted_at IS NULL
ORDER BY min_growth, id;

-- name: GetMemberLevelByID :one
SELECT * FROM member_level WHERE tenant_id = $1 AND id = $2 AND deleted_at IS NULL;

-- name: GetMemberLevelByCode :one
SELECT * FROM member_level WHERE tenant_id = $1 AND code = $2 AND deleted_at IS NULL;

-- name: GetMemberLevelByGrowth :one
SELECT * FROM member_level WHERE tenant_id = $1 AND min_growth = $2 AND deleted_at IS NULL;

-- name: GetDefaultMemberLevel :one
SELECT * FROM member_level
WHERE tenant_id = $1 AND is_default = TRUE AND enabled = TRUE AND deleted_at IS NULL
LIMIT 1;

-- name: GetHighestQualifiedMemberLevel :one
SELECT id FROM member_level
WHERE tenant_id = $1 AND enabled = TRUE AND deleted_at IS NULL AND min_growth <= $2
ORDER BY min_growth DESC, id DESC
LIMIT 1;

-- name: CreateMemberLevel :one
INSERT INTO member_level
  (tenant_id, code, name, min_growth, discount_rate, points_rate, benefits,
   is_default, enabled, remark, created_by, updated_by)
VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11, $11)
RETURNING id;

-- name: UpdateMemberLevel :execrows
UPDATE member_level SET name = $3, min_growth = $4, discount_rate = $5,
  points_rate = $6, benefits = $7, enabled = $8, remark = $9, updated_by = $10
WHERE tenant_id = $1 AND id = $2 AND deleted_at IS NULL;

-- name: SetMemberLevelEnabled :execrows
UPDATE member_level SET enabled = $3, updated_at = NOW(), updated_by = $4
WHERE tenant_id = $1 AND id = $2 AND deleted_at IS NULL;

-- name: ClearDefaultMemberLevels :exec
UPDATE member_level SET is_default = FALSE, updated_at = NOW()
WHERE tenant_id = $1 AND deleted_at IS NULL;

-- name: SetMemberLevelDefault :execrows
UPDATE member_level SET is_default = TRUE, enabled = TRUE, updated_at = NOW(), updated_by = $3
WHERE tenant_id = $1 AND id = $2 AND deleted_at IS NULL;

-- name: SoftDeleteMemberLevel :execrows
UPDATE member_level SET deleted_at = NOW(), is_default = FALSE, enabled = FALSE, updated_by = $3
WHERE tenant_id = $1 AND id = $2 AND deleted_at IS NULL;

-- name: CountMembersOnLevel :one
SELECT COUNT(*) FROM member_tenant_member
WHERE tenant_id = $1 AND level_id = $2 AND deleted_at IS NULL;

-- name: GetMemberLedgerByBiz :one
-- biz_no <> '' matches the partial unique index uk_member_ledger_biz so the
-- idempotency probe is an index lookup instead of a ledger seq scan.
SELECT id FROM member_ledger
WHERE tenant_id = $1 AND biz_type = $2 AND biz_no = $3 AND biz_no <> '';

-- name: InsertMemberLedger :exec
INSERT INTO member_ledger
  (tenant_id, member_user_id, biz_type, biz_no, points_delta, growth_delta,
   points_after, growth_after, level_id_after, remark, operator_id)
VALUES ($1, $2, $3, $4, $5, $6, $7, $8, $9, $10, $11);

-- name: ListMemberLedger :many
SELECT * FROM member_ledger
WHERE tenant_id = $1 AND member_user_id = $2
ORDER BY id DESC LIMIT $3 OFFSET $4;

-- name: CountMemberLedger :one
SELECT COUNT(*) FROM member_ledger WHERE tenant_id = $1 AND member_user_id = $2;

-- ---------------------------------------------------------------------------
-- Platform console: global member account management.
-- member_user has no tenant_id; queries that aggregate tenant relationships
-- (membership_count) are only called from Platform-gated routes, which run on
-- the platform handle with RLS bypass. Social binding filters receive an exact
-- user-id set from the host helper (store.SocialBoundUserIDs /
-- store.SocialProviderUserIDs): nil means "filter inactive", an empty slice
-- means "matches nothing".
-- ---------------------------------------------------------------------------

-- name: ListMemberAccounts :many
SELECT u.id, u.nickname, u.mobile, u.email, u.gender, u.avatar_file_id,
  u.enabled, u.registered_at, u.last_login_at, u.remark, u.created_at,
  (SELECT COUNT(*) FROM member_tenant_member tm
    WHERE tm.member_user_id = u.id AND tm.deleted_at IS NULL)::bigint AS membership_count
FROM member_user u
WHERE u.deleted_at IS NULL
  AND (sqlc.narg('keyword_pattern')::text IS NULL
       OR u.nickname LIKE sqlc.narg('keyword_pattern')
       OR u.mobile LIKE sqlc.narg('keyword_pattern')
       OR u.email LIKE sqlc.narg('keyword_pattern')
       OR (sqlc.narg('member_id')::bigint IS NOT NULL AND u.id = sqlc.narg('member_id')))
  AND (sqlc.narg('enabled')::boolean IS NULL OR u.enabled = sqlc.narg('enabled'))
  AND (sqlc.narg('social_bound')::boolean IS NULL
       OR (sqlc.narg('social_bound')::boolean = TRUE
           AND u.id = ANY(COALESCE(sqlc.narg('bound_ids')::bigint[], '{}'::bigint[])))
       OR (sqlc.narg('social_bound')::boolean = FALSE
           AND NOT (u.id = ANY(COALESCE(sqlc.narg('bound_ids')::bigint[], '{}'::bigint[])))))
  AND (sqlc.narg('provider_ids')::bigint[] IS NULL OR u.id = ANY(sqlc.narg('provider_ids')::bigint[]))
  AND (sqlc.narg('registered_from')::timestamptz IS NULL OR u.registered_at >= sqlc.narg('registered_from'))
  AND (sqlc.narg('registered_to')::timestamptz IS NULL OR u.registered_at <= sqlc.narg('registered_to'))
ORDER BY u.id DESC
LIMIT $1 OFFSET $2;

-- name: CountMemberAccounts :one
SELECT COUNT(*) FROM member_user u
WHERE u.deleted_at IS NULL
  AND (sqlc.narg('keyword_pattern')::text IS NULL
       OR u.nickname LIKE sqlc.narg('keyword_pattern')
       OR u.mobile LIKE sqlc.narg('keyword_pattern')
       OR u.email LIKE sqlc.narg('keyword_pattern')
       OR (sqlc.narg('member_id')::bigint IS NOT NULL AND u.id = sqlc.narg('member_id')))
  AND (sqlc.narg('enabled')::boolean IS NULL OR u.enabled = sqlc.narg('enabled'))
  AND (sqlc.narg('social_bound')::boolean IS NULL
       OR (sqlc.narg('social_bound')::boolean = TRUE
           AND u.id = ANY(COALESCE(sqlc.narg('bound_ids')::bigint[], '{}'::bigint[])))
       OR (sqlc.narg('social_bound')::boolean = FALSE
           AND NOT (u.id = ANY(COALESCE(sqlc.narg('bound_ids')::bigint[], '{}'::bigint[])))))
  AND (sqlc.narg('provider_ids')::bigint[] IS NULL OR u.id = ANY(sqlc.narg('provider_ids')::bigint[]))
  AND (sqlc.narg('registered_from')::timestamptz IS NULL OR u.registered_at >= sqlc.narg('registered_from'))
  AND (sqlc.narg('registered_to')::timestamptz IS NULL OR u.registered_at <= sqlc.narg('registered_to'));

-- name: ListMemberAccountMemberships :many
SELECT m.tenant_id, m.level_id,
  COALESCE(l.name, '') AS level_name,
  COALESCE(l.code, '') AS level_code,
  m.points, m.growth, m.source, m.enabled, m.joined_at, m.last_active_at, m.remark
FROM member_tenant_member m
LEFT JOIN member_level l ON l.id = m.level_id AND l.tenant_id = m.tenant_id
WHERE m.member_user_id = $1 AND m.deleted_at IS NULL
ORDER BY m.joined_at DESC, m.tenant_id DESC;

-- name: CountMemberAccountActiveLinks :one
SELECT COUNT(*) FROM member_tenant_member
WHERE member_user_id = $1 AND deleted_at IS NULL;

-- name: CreateMemberAccount :one
INSERT INTO member_user
  (mobile, nickname, email, gender, remark, enabled, created_by, updated_by)
VALUES ($1, $2, $3, $4, $5, $6, $7, $7)
RETURNING id;

-- name: UpdateMemberAccountProfile :execrows
UPDATE member_user SET nickname = $1, email = $2, gender = $3, remark = $4,
  updated_at = NOW(), updated_by = $5
WHERE id = $6 AND deleted_at IS NULL;

-- name: SetMemberUserEnabled :execrows
UPDATE member_user SET enabled = $1, updated_at = NOW(), updated_by = $2
WHERE id = $3 AND deleted_at IS NULL;

-- name: LockMemberUserForDelete :one
SELECT id, deleted_at FROM member_user WHERE id = $1 FOR UPDATE;
