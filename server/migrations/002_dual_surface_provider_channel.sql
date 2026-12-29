-- Dual-surface providers (user_type = 'both') can be bound to member accounts.
--
-- member_source_channel() originally required p.user_type = 'member', so a
-- member binding on a shared provider (GitHub, Google, WeChat, ...) was
-- ignored when deriving source_channel. Accept 'member' and 'both'; bindings
-- still pin i.user_type = 'member' so admin rows never leak in. The body is
-- otherwise identical to 001_init.sql.

CREATE OR REPLACE FUNCTION member_source_channel(p_member_user_id BIGINT, p_source TEXT)
RETURNS VARCHAR(32) AS $$
DECLARE
  v_provider TEXT;
  v_mobile TEXT;
  v_email TEXT;
BEGIN
  SELECT CASE
      WHEN bool_or(p.provider_type IN ('wechat', 'wecom')) THEN 'wechat'
      WHEN bool_or(p.provider_type = 'alipay') THEN 'alipay'
      WHEN bool_or(p.provider_type = 'douyin') THEN 'douyin'
      ELSE MIN(p.provider_type)
    END
    INTO v_provider
  FROM sys_social_user i
  JOIN sys_social_provider p ON p.id = i.provider_id
  WHERE i.user_id = p_member_user_id
    AND i.user_type = 'member'
    AND p.user_type IN ('member', 'both')
    AND p.deleted_at IS NULL;
  IF v_provider IS NOT NULL THEN
    RETURN left(v_provider, 32);
  END IF;
  SELECT mobile, email INTO v_mobile, v_email
  FROM member_user WHERE id = p_member_user_id;
  IF COALESCE(v_mobile, '') <> '' THEN
    RETURN 'mobile';
  END IF;
  IF COALESCE(v_email, '') <> '' THEN
    RETURN 'email';
  END IF;
  RETURN left(COALESCE(p_source, ''), 32);
END;
$$ LANGUAGE plpgsql STABLE;
